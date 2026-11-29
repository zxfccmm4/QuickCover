import CoreGraphics
import CoreML
import Foundation

/// On-device PP-OCRv4 mobile engine powered by CoreML (`QuickCoverPPOCRDet` + `QuickCoverPPOCRRec`).
/// Runs 100% locally on Apple Neural Engine / GPU / CPU with zero network calls and emits
/// character/word-level `TextSegment`s for precise substring redaction.
final class PaddleOCRCoreMLEngine: @unchecked Sendable {

    static let shared = PaddleOCRCoreMLEngine()

    struct RecognizedRegion: Equatable, Sendable {
        let quad: [CGPoint]
        let text: String
        let confidence: Float
        let segments: [TextSegment]
    }

    private let detSize = 640
    private let recHeight = 48
    private let recWidth = 320

    private let lock = NSLock()
    private var detModel: MLModel?
    private var recModel: MLModel?
    private var dictionary: [String]?
    private var loadedSignature: String?

    init() {}

    /// Releases cached CoreML weights to free memory when leaving editor or under memory pressure.
    func releaseCachedModels() {
        lock.lock()
        detModel = nil
        recModel = nil
        dictionary = nil
        loadedSignature = nil
        lock.unlock()
    }

    /// Returns true when both `det` and `rec` CoreML models plus `ppocr_keys_v1.txt` are available on device.
    func isReady(bundle: Bundle = .main, offlineDirectory: URL? = nil) -> Bool {
        resolveArtifacts(bundle: bundle, offlineDirectory: offlineDirectory) != nil
    }

    func recognize(in image: CGImage, bundle: Bundle = .main, offlineDirectory: URL? = nil) async -> [RecognizedRegion] {
        guard let artifacts = resolveArtifacts(bundle: bundle, offlineDirectory: offlineDirectory),
              let (det, rec, dict) = loadModels(artifacts) else {
            return []
        }

        let imageSize = CGSize(width: image.width, height: image.height)
        guard imageSize.width >= 8, imageSize.height >= 8 else { return [] }

        // 1. DBNet text detection
        guard let (detArray, scale, padOrigin) = makeDetInput(from: image),
              let detInputName = det.modelDescription.inputDescriptionsByName.keys.first,
              let detProvider = try? MLDictionaryFeatureProvider(dictionary: [detInputName: detArray]),
              let detOutput = try? await det.prediction(from: detProvider),
              let detOutName = det.modelDescription.outputDescriptionsByName.keys.first,
              let probArray = detOutput.featureValue(for: detOutName)?.multiArrayValue else {
            return []
        }

        let probFloats = extractFloatValues(from: probArray)
        let boxes = Self.extractBoxes(
            fromProbMap: probFloats,
            width: detSize,
            height: detSize,
            imageSize: imageSize,
            scale: scale,
            padOrigin: padOrigin
        )
        guard !boxes.isEmpty else { return [] }

        // 2. CTC text recognition per detected box (capped at 80 boxes for snappy latency)
        guard let recInputName = rec.modelDescription.inputDescriptionsByName.keys.first,
              let recOutName = rec.modelDescription.outputDescriptionsByName.keys.first else {
            return []
        }

        var regions: [RecognizedRegion] = []
        for box in boxes.prefix(80) {
            let cropRect = box.intersection(CGRect(origin: .zero, size: imageSize)).integral
            guard cropRect.width >= 4, cropRect.height >= 4,
                  let crop = image.cropping(to: cropRect),
                  let (recArray, validRatio) = makeRecInput(from: crop),
                  let recProvider = try? MLDictionaryFeatureProvider(dictionary: [recInputName: recArray]),
                  let recOutput = try? await rec.prediction(from: recProvider),
                  let logitsArray = recOutput.featureValue(for: recOutName)?.multiArrayValue else {
                continue
            }

            let shape = logitsArray.shape.map(\.intValue)
            let seqLen: Int
            let numClasses: Int
            let batchFirst: Bool
            if shape.count == 3 && shape[0] == 1 {
                seqLen = shape[1]
                numClasses = shape[2]
                batchFirst = true
            } else if shape.count == 3 && shape[1] == 1 {
                seqLen = shape[0]
                numClasses = shape[2]
                batchFirst = false
            } else if shape.count == 2 {
                seqLen = shape[0]
                numClasses = shape[1]
                batchFirst = true
            } else {
                continue
            }

            let rawLogits = extractFloatValues(from: logitsArray)
            let quad = [
                CGPoint(x: cropRect.minX, y: cropRect.minY),
                CGPoint(x: cropRect.maxX, y: cropRect.minY),
                CGPoint(x: cropRect.maxX, y: cropRect.maxY),
                CGPoint(x: cropRect.minX, y: cropRect.maxY),
            ]
            let decoded = Self.ctcGreedyDecode(
                logits: rawLogits,
                seqLen: seqLen,
                numClasses: numClasses,
                batchFirst: batchFirst,
                dictionary: dict,
                quad: quad,
                validRatio: validRatio
            )
            let cleaned = decoded.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty, decoded.confidence >= 0.45 else { continue }
            regions.append(RecognizedRegion(quad: quad, text: cleaned, confidence: decoded.confidence, segments: decoded.segments))
        }

        return regions
    }

    // MARK: - Pure Static DBNet & CTC Decoders (Unit-Testable)

    /// Extracts merged, unclipped text bounding rects in upright image coordinates from a DBNet probability map.
    static func extractBoxes(
        fromProbMap probMap: [Float],
        width: Int,
        height: Int,
        imageSize: CGSize,
        scale: CGFloat,
        padOrigin: CGPoint,
        threshold: Float = 0.30,
        minMeanProb: Float = 0.50
    ) -> [CGRect] {
        guard probMap.count >= width * height, width > 0, height > 0, scale > 0 else { return [] }
        var visited = [Bool](repeating: false, count: width * height)
        var rawBoxes: [CGRect] = []
        var stack: [Int] = []
        stack.reserveCapacity(512)

        for y in 0..<height {
            for x in 0..<width {
                let startIdx = y * width + x
                guard !visited[startIdx], probMap[startIdx] >= threshold else { continue }
                visited[startIdx] = true
                stack.append(startIdx)

                var minX = x, maxX = x, minY = y, maxY = y
                var count = 0
                var probSum: Float = 0

                while let idx = stack.popLast() {
                    let cx = idx % width
                    let cy = idx / width
                    minX = min(minX, cx); maxX = max(maxX, cx)
                    minY = min(minY, cy); maxY = max(maxY, cy)
                    count += 1
                    probSum += probMap[idx]

                    // 8-connected neighbors
                    for dy in -1...1 {
                        let ny = cy + dy
                        guard ny >= 0, ny < height else { continue }
                        for dx in -1...1 {
                            if dx == 0 && dy == 0 { continue }
                            let nx = cx + dx
                            guard nx >= 0, nx < width else { continue }
                            let nIdx = ny * width + nx
                            if !visited[nIdx], probMap[nIdx] >= threshold {
                                visited[nIdx] = true
                                stack.append(nIdx)
                            }
                        }
                    }
                }

                let bw = maxX - minX + 1
                let bh = maxY - minY + 1
                guard count >= 12, bw >= 6, bh >= 3 else { continue }
                guard (probSum / Float(count)) >= minMeanProb else { continue }

                // DBNet unclip expansion (~1.5x along short side)
                let shortSide = CGFloat(min(bw, bh))
                let unclipPadX = max(3.0, shortSide * 0.45)
                let unclipPadY = max(2.0, shortSide * 0.35)
                let detRect = CGRect(
                    x: CGFloat(minX) - unclipPadX,
                    y: CGFloat(minY) - unclipPadY,
                    width: CGFloat(bw) + 2 * unclipPadX,
                    height: CGFloat(bh) + 2 * unclipPadY
                )

                // Map back to upright image pixels
                let imgRect = CGRect(
                    x: (detRect.minX - padOrigin.x) / scale,
                    y: (detRect.minY - padOrigin.y) / scale,
                    width: detRect.width / scale,
                    height: detRect.height / scale
                ).intersection(CGRect(origin: .zero, size: imageSize))

                if imgRect.width >= 8, imgRect.height >= 6 {
                    rawBoxes.append(imgRect)
                }
            }
        }

        // Sort top-to-bottom, left-to-right
        return rawBoxes.sorted {
            if abs($0.minY - $1.minY) > min($0.height, $1.height) * 0.5 { return $0.minY < $1.minY }
            return $0.minX < $1.minX
        }
    }

    /// Performs CTC greedy decoding (blank = 0, collapse repeats) and computes character-level `TextSegment`s.
    static func ctcGreedyDecode(
        logits: [Float],
        seqLen: Int,
        numClasses: Int,
        batchFirst: Bool = true,
        dictionary: [String],
        quad: [CGPoint],
        validRatio: CGFloat = 1.0
    ) -> (text: String, confidence: Float, segments: [TextSegment]) {
        guard seqLen > 0, numClasses > 1, logits.count >= seqLen * numClasses, quad.count == 4 else {
            return ("", 0, [])
        }
        let clampedRatio = min(max(validRatio, 0.05), 1.0)
        var text = ""
        var segments: [TextSegment] = []
        var lastClass = 0
        var probSum: Float = 0
        var charCount = 0
        var scalarIndex = 0

        for t in 0..<seqLen {
            let rowOffset = t * numClasses
            var bestClass = 0
            var bestVal = -Float.infinity
            for c in 0..<numClasses {
                let v = logits[rowOffset + c]
                if v > bestVal {
                    bestVal = v
                    bestClass = c
                }
            }

            if bestClass != 0 && bestClass != lastClass {
                let dictIdx = bestClass - 1
                if dictIdx >= 0, dictIdx < dictionary.count {
                    let token = dictionary[dictIdx]
                    // Compute softmax probability at winning class for calibrated confidence
                    let maxLogit = bestVal
                    var expSum: Float = 0
                    for c in 0..<numClasses {
                        expSum += expf(logits[rowOffset + c] - maxLogit)
                    }
                    let prob = expSum > 0 ? 1.0 / expSum : 0.5
                    probSum += prob
                    charCount += 1

                    let f0 = min(max((CGFloat(t) / CGFloat(seqLen)) / clampedRatio, 0), 1)
                    let f1 = min(max((CGFloat(t + 1) / CGFloat(seqLen)) / clampedRatio, f0 + 0.01), 1)
                    let segQuad = sliceQuad(quad, from: f0, to: f1)
                    let count = token.unicodeScalars.count
                    text += token
                    if count > 0 {
                        segments.append(TextSegment(start: scalarIndex, end: scalarIndex + count, quad: segQuad))
                        scalarIndex += count
                    }
                }
            }
            lastClass = bestClass
        }

        let avgConf = charCount > 0 ? probSum / Float(charCount) : 0
        return (text, avgConf, segments)
    }

    private static func sliceQuad(_ q: [CGPoint], from f0: CGFloat, to f1: CGFloat) -> [CGPoint] {
        func lerp(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
            CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
        }
        return [lerp(q[0], q[1], f0), lerp(q[0], q[1], f1), lerp(q[3], q[2], f1), lerp(q[3], q[2], f0)]
    }

    // MARK: - Model Loading & Tensor Preprocessing

    private struct Artifacts {
        let detURL: URL
        let recURL: URL
        let keysURL: URL
    }

    private func resolveArtifacts(bundle: Bundle, offlineDirectory: URL?) -> Artifacts? {
        // 1. Check user-imported offline directory first
        if let dir = offlineDirectory,
           let det = findModelURL(named: "QuickCoverPPOCRDet", in: dir),
           let rec = findModelURL(named: "QuickCoverPPOCRRec", in: dir),
           let keys = findFileURL(named: "ppocr_keys_v1", ext: "txt", in: dir) {
            return Artifacts(detURL: det, recURL: rec, keysURL: keys)
        }

        // 2. Fallback to bundled resources
        if let det = bundle.url(forResource: "QuickCoverPPOCRDet", withExtension: "mlmodelc") ?? bundle.url(forResource: "QuickCoverPPOCRDet", withExtension: "mlpackage"),
           let rec = bundle.url(forResource: "QuickCoverPPOCRRec", withExtension: "mlmodelc") ?? bundle.url(forResource: "QuickCoverPPOCRRec", withExtension: "mlpackage"),
           let keys = bundle.url(forResource: "ppocr_keys_v1", withExtension: "txt") {
            return Artifacts(detURL: det, recURL: rec, keysURL: keys)
        }
        return nil
    }

    private func findModelURL(named base: String, in directory: URL) -> URL? {
        for ext in ["mlmodelc", "mlpackage"] {
            let direct = directory.appending(path: "\(base).\(ext)")
            if FileManager.default.fileExists(atPath: direct.path) { return direct }
        }
        return nil
    }

    private func findFileURL(named base: String, ext: String, in directory: URL) -> URL? {
        let direct = directory.appending(path: "\(base).\(ext)")
        return FileManager.default.fileExists(atPath: direct.path) ? direct : nil
    }

    private func loadModels(_ artifacts: Artifacts) -> (MLModel, MLModel, [String])? {
        let signature = "\(artifacts.detURL.path)|\(artifacts.recURL.path)"
        lock.lock()
        defer { lock.unlock() }
        if loadedSignature == signature, let detModel, let recModel, let dictionary {
            return (detModel, recModel, dictionary)
        }
        let config = MLModelConfiguration()
        config.computeUnits = .all
        guard let det = try? MLModel(contentsOf: artifacts.detURL, configuration: config),
              let rec = try? MLModel(contentsOf: artifacts.recURL, configuration: config),
              let rawKeys = try? String(contentsOf: artifacts.keysURL, encoding: .utf8) else {
            return nil
        }
        // PP-OCR dict has one token per line + trailing space character convention.
        var dict = rawKeys.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        if dict.last == "" { dict.removeLast() }
        dict.append(" ")
        self.detModel = det
        self.recModel = rec
        self.dictionary = dict
        self.loadedSignature = signature
        return (det, rec, dict)
    }

    private func makeDetInput(from image: CGImage) -> (MLMultiArray, CGFloat, CGPoint)? {
        let w = CGFloat(image.width), h = CGFloat(image.height)
        let scale = min(CGFloat(detSize) / w, CGFloat(detSize) / h)
        let scaledW = max(1, Int((w * scale).rounded()))
        let scaledH = max(1, Int((h * scale).rounded()))
        guard let ctx = CGImage.rgbaContext(width: detSize, height: detSize) else { return nil }
        ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: detSize, height: detSize))
        // Draw into top-left of letterbox canvas (CGContext origin is bottom-left, so y = detSize - scaledH)
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: detSize - scaledH, width: scaledW, height: scaledH))
        guard let data = ctx.data,
              let array = try? MLMultiArray(shape: [1, 3, NSNumber(value: detSize), NSNumber(value: detSize)], dataType: .float32) else {
            return nil
        }

        let bytes = data.bindMemory(to: UInt8.self, capacity: ctx.bytesPerRow * detSize)
        let ptr = array.dataPointer.bindMemory(to: Float.self, capacity: 3 * detSize * detSize)
        let plane = detSize * detSize
        let mean: (Float, Float, Float) = (0.485, 0.456, 0.406)
        let std: (Float, Float, Float) = (0.229, 0.224, 0.225)
        let rowBytes = ctx.bytesPerRow

        for y in 0..<detSize {
            for x in 0..<detSize {
                let src = y * rowBytes + x * 4
                let dst = y * detSize + x
                let r = Float(bytes[src]) / 255.0
                let g = Float(bytes[src + 1]) / 255.0
                let b = Float(bytes[src + 2]) / 255.0
                ptr[dst] = (r - mean.0) / std.0
                ptr[plane + dst] = (g - mean.1) / std.1
                ptr[2 * plane + dst] = (b - mean.2) / std.2
            }
        }
        return (array, scale, .zero)
    }

    private func makeRecInput(from crop: CGImage) -> (MLMultiArray, CGFloat)? {
        let scale = CGFloat(recHeight) / max(CGFloat(crop.height), 1)
        let targetW = min(recWidth, max(1, Int((CGFloat(crop.width) * scale).rounded())))
        let validRatio = CGFloat(targetW) / CGFloat(recWidth)

        guard let ctx = CGImage.rgbaContext(width: recWidth, height: recHeight) else { return nil }
        ctx.setFillColor(CGColor(srgbRed: 0.5, green: 0.5, blue: 0.5, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: recWidth, height: recHeight))
        ctx.interpolationQuality = .high
        ctx.draw(crop, in: CGRect(x: 0, y: 0, width: targetW, height: recHeight))

        guard let data = ctx.data,
              let array = try? MLMultiArray(shape: [1, 3, NSNumber(value: recHeight), NSNumber(value: recWidth)], dataType: .float32) else {
            return nil
        }

        let bytes = data.bindMemory(to: UInt8.self, capacity: ctx.bytesPerRow * recHeight)
        let ptr = array.dataPointer.bindMemory(to: Float.self, capacity: 3 * recHeight * recWidth)
        let plane = recHeight * recWidth
        let rowBytes = ctx.bytesPerRow

        for y in 0..<recHeight {
            for x in 0..<recWidth {
                let src = y * rowBytes + x * 4
                let dst = y * recWidth + x
                ptr[dst] = (Float(bytes[src]) / 255.0 - 0.5) / 0.5
                ptr[plane + dst] = (Float(bytes[src + 1]) / 255.0 - 0.5) / 0.5
                ptr[2 * plane + dst] = (Float(bytes[src + 2]) / 255.0 - 0.5) / 0.5
            }
        }
        return (array, validRatio)
    }

    private func extractFloatValues(from array: MLMultiArray) -> [Float] {
        let count = array.count
        var result = [Float](repeating: 0, count: count)
        switch array.dataType {
        case .float32:
            let ptr = array.dataPointer.bindMemory(to: Float.self, capacity: count)
            for i in 0..<count { result[i] = ptr[i] }
        case .float16:
            let ptr = array.dataPointer.bindMemory(to: Float16.self, capacity: count)
            for i in 0..<count { result[i] = Float(ptr[i]) }
        default:
            for i in 0..<count { result[i] = array[i].floatValue }
        }
        return result
    }
}
