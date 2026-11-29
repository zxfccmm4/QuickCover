import Compression
import CoreGraphics
import CoreML
import CryptoKit
import Foundation
import Observation
import Vision

/// User-selectable on-device OCR execution strategy in Settings.
enum OCREngineMode: String, CaseIterable, Identifiable, Sendable, Codable {
    /// Apple Vision only (0 ms extra latency).
    case visionOnly
    /// Apple Vision primary + automatic PP-OCR Mobile fallback on low-confidence, compressed, or dense screenshots.
    case hybridSmart
    /// Always run both Apple Vision and on-device PP-OCR Mobile, merging bounding boxes for maximum recall.
    case hybridAlways

    var id: String { rawValue }
}

/// Offline CoreML model slots managed locally with zero background network activity.
enum LocalModelSlot: String, CaseIterable, Identifiable, Sendable {
    case paddleOCR
    case visualPrivacyDetector
    case chinesePIINER

    var id: String { rawValue }

    var fileName: String {
        switch self {
        case .paddleOCR: "QuickCoverPPOCRDet.mlmodelc"
        case .visualPrivacyDetector: "QuickCoverVisualPrivacy.mlmodelc"
        case .chinesePIINER: "QuickCoverChineseNER.mlmodelc"
        }
    }

    var packageName: String {
        switch self {
        case .paddleOCR: "QuickCoverPPOCRDet.mlpackage"
        case .visualPrivacyDetector: "QuickCoverVisualPrivacy.mlpackage"
        case .chinesePIINER: "QuickCoverChineseNER.mlpackage"
        }
    }

    var estimatedSizeMB: Int {
        switch self {
        case .paddleOCR: 8
        case .visualPrivacyDetector: 6
        case .chinesePIINER: 45
        }
    }
}

/// Availability & runtime status of a local offline model slot.
enum LocalModelState: Equatable, Sendable {
    case bundledReady
    case downloadedReady(bytes: Int64)
    case heuristicFallback
    case notDownloaded
}

enum LocalModelImportError: LocalizedError, Equatable {
    case accessDenied
    case sha256Mismatch
    case invalidPackageStructure
    case zipExtractionFailed

    var errorDescription: String? {
        switch self {
        case .accessDenied: "Cannot access the selected file."
        case .sha256Mismatch: "SHA-256 verification failed. Import aborted for safety."
        case .invalidPackageStructure: "Selected item does not contain valid CoreML model files."
        case .zipExtractionFailed: "Could not extract the offline model ZIP archive."
        }
    }
}

/// Pluggable protocol for on-device visual privacy detectors (license plates, chat avatars, stamps).
protocol VisualPrivacyDetectorProtocol: Sendable {
    func detect(in image: CGImage, layout: LayoutContext, existingFaces: [CGRect]) async -> [Finding]
}

/// Pluggable protocol for on-device CoreML PII NER models (e.g. quantized Chinese MacBERT/RoBERTa or GLiNER).
protocol OnDevicePIINERProtocol: Sendable {
    func detectEntities(in lines: [TextLine], layout: LayoutContext) async -> [AppleIntelligenceAdvisor.SemanticFinding]
}

/// Default heuristic visual detector: leverages `ChatAvatarDetector` from `LayoutAnalyzer`.
struct HeuristicVisualPrivacyDetector: VisualPrivacyDetectorProtocol {
    func detect(in image: CGImage, layout: LayoutContext, existingFaces: [CGRect]) async -> [Finding] {
        layout.avatarFindings
    }
}

/// CoreML-backed visual detector (~5.9 MB YOLOv8n license plate detector + geometric chat avatar fallback).
final class CoreMLVisualPrivacyDetector: VisualPrivacyDetectorProtocol, @unchecked Sendable {
    private let modelURL: URL
    private var cachedModel: VNCoreMLModel?
    private let lock = NSLock()

    init(modelURL: URL) {
        self.modelURL = modelURL
    }

    func releaseCachedModel() {
        lock.lock()
        cachedModel = nil
        lock.unlock()
    }

    private func loadModel() -> VNCoreMLModel? {
        lock.lock()
        defer { lock.unlock() }
        if let cachedModel { return cachedModel }
        let config = MLModelConfiguration()
        config.computeUnits = .all
        guard let mlModel = try? MLModel(contentsOf: modelURL, configuration: config),
              let vnModel = try? VNCoreMLModel(for: mlModel) else { return nil }
        cachedModel = vnModel
        return vnModel
    }

    func detect(in image: CGImage, layout: LayoutContext, existingFaces: [CGRect]) async -> [Finding] {
        var results = layout.avatarFindings
        guard let vnModel = loadModel() else { return results }
        let size = CGSize(width: image.width, height: image.height)
        let request = VNCoreMLRequest(model: vnModel)
        request.imageCropAndScaleOption = .scaleFill
        let handler = VNImageRequestHandler(cgImage: image, orientation: .up)
        guard (try? handler.perform([request])) != nil,
              let observations = request.results as? [VNRecognizedObjectObservation] else {
            return results
        }
        for obs in observations {
            guard let top = obs.labels.first, top.confidence >= 0.45 else { continue }
            let rect = VNImageRectForNormalizedRect(obs.boundingBox, Int(size.width), Int(size.height))
            let upright = CGRect(x: rect.minX, y: size.height - rect.maxY, width: rect.width, height: rect.height)
            let quad = [
                CGPoint(x: upright.minX, y: upright.minY),
                CGPoint(x: upright.maxX, y: upright.minY),
                CGPoint(x: upright.maxX, y: upright.maxY),
                CGPoint(x: upright.minX, y: upright.maxY),
            ]
            let label = top.identifier.lowercased()
            let conf: Finding.Confidence = top.confidence >= 0.65 ? .high : .medium
            if label.contains("avatar") {
                if !existingFaces.contains(where: { $0.intersects(upright) }) {
                    results.append(Finding(kind: .avatar, rule: nil, quad: quad, evidence: "", confidence: conf, source: .coreML))
                }
            } else {
                // License plate detector output (e.g. "license_plate" / "plate" / single-class label "0")
                results.append(Finding(kind: .text, rule: .plate, quad: quad, evidence: "", confidence: conf, source: .coreML))
            }
        }
        return results
    }
}

/// Manages local offline model slots, OCR engine mode, local ZIP/.mlpackage import, SHA-256 verification,
/// and memory cache cleanup. Zero automatic network calls ever occur.
@MainActor
@Observable
final class LocalModelManager {

    static let shared = LocalModelManager()

    private let bundle: Bundle
    private let defaults: UserDefaults
    let storageRoot: URL

    private nonisolated static let ocrModeKey = "models.ocrEngineMode"
    private nonisolated static let visualEnabledKey = "models.visualCoreMLEnabled"
    private nonisolated static let nerEnabledKey = "models.chineseNEREnabled"

    var ocrEngineMode: OCREngineMode {
        didSet { defaults.set(ocrEngineMode.rawValue, forKey: Self.ocrModeKey) }
    }
    var isVisualCoreMLEnabled: Bool {
        didSet { defaults.set(isVisualCoreMLEnabled, forKey: Self.visualEnabledKey) }
    }
    var isChineseNEREnabled: Bool {
        didSet { defaults.set(isChineseNEREnabled, forKey: Self.nerEnabledKey) }
    }

    private(set) var paddleOCRSlotState: LocalModelState = .notDownloaded
    private(set) var visualSlotState: LocalModelState = .heuristicFallback
    private(set) var nerSlotState: LocalModelState = .notDownloaded
    private(set) var isImporting = false
    private(set) var importStatusMessage: String?

    @ObservationIgnored private var cachedCoreMLVisual: CoreMLVisualPrivacyDetector?
    @ObservationIgnored private var cachedCoreMLNER: CoreMLChinesePIINEREngine?
    @ObservationIgnored var customNERProvider: (any OnDevicePIINERProtocol)?

    init(bundle: Bundle = .main, storageRoot: URL? = nil, defaults: UserDefaults = .standard) {
        self.bundle = bundle
        self.defaults = defaults
        if let storageRoot {
            self.storageRoot = storageRoot
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(filePath: NSTemporaryDirectory())
            self.storageRoot = appSupport.appending(path: "QuickCover/OfflineModels", directoryHint: .isDirectory)
        }

        self.ocrEngineMode = defaults.string(forKey: Self.ocrModeKey).flatMap(OCREngineMode.init(rawValue:)) ?? .hybridSmart
        self.isVisualCoreMLEnabled = defaults.object(forKey: Self.visualEnabledKey) == nil ? true : defaults.bool(forKey: Self.visualEnabledKey)
        self.isChineseNEREnabled = defaults.object(forKey: Self.nerEnabledKey) == nil ? true : defaults.bool(forKey: Self.nerEnabledKey)
        refreshStates()
    }

    func offlineDirectory(for slot: LocalModelSlot) -> URL {
        storageRoot.appending(path: slot.rawValue, directoryHint: .isDirectory)
    }

    func refreshStates() {
        // 1. PaddleOCR Mobile slot (offline import overrides bundle, otherwise bundled ready)
        let ocrDir = offlineDirectory(for: .paddleOCR)
        if FileManager.default.fileExists(atPath: ocrDir.appending(path: "QuickCoverPPOCRDet.mlmodelc").path) &&
           FileManager.default.fileExists(atPath: ocrDir.appending(path: "QuickCoverPPOCRRec.mlmodelc").path) {
            paddleOCRSlotState = .downloadedReady(bytes: Self.directorySize(at: ocrDir))
        } else if PaddleOCRCoreMLEngine.shared.isReady(bundle: bundle) {
            paddleOCRSlotState = .bundledReady
        } else {
            paddleOCRSlotState = .notDownloaded
        }

        // 2. Visual privacy detector slot
        let visDir = offlineDirectory(for: .visualPrivacyDetector)
        let offlineVis = visDir.appending(path: LocalModelSlot.visualPrivacyDetector.fileName)
        if FileManager.default.fileExists(atPath: offlineVis.path) {
            visualSlotState = .downloadedReady(bytes: Self.directorySize(at: visDir))
            cachedCoreMLVisual = CoreMLVisualPrivacyDetector(modelURL: offlineVis)
        } else if let bundledVisual = resolveBundledModelURL(for: .visualPrivacyDetector) {
            visualSlotState = .bundledReady
            cachedCoreMLVisual = CoreMLVisualPrivacyDetector(modelURL: bundledVisual)
        } else {
            visualSlotState = .heuristicFallback
            cachedCoreMLVisual = nil
        }

        // 3. Chinese PII NER slot
        let nerDir = offlineDirectory(for: .chinesePIINER)
        let offlineNER = nerDir.appending(path: LocalModelSlot.chinesePIINER.fileName)
        let hasVocab = FileManager.default.fileExists(atPath: nerDir.appending(path: "vocab.txt").path)
        let hasLabels = FileManager.default.fileExists(atPath: nerDir.appending(path: "labels.json").path)
        if FileManager.default.fileExists(atPath: offlineNER.path), hasVocab, hasLabels {
            nerSlotState = .downloadedReady(bytes: Self.directorySize(at: nerDir))
            cachedCoreMLNER = CoreMLChinesePIINEREngine(modelDirectory: nerDir)
        } else if let bundledNER = resolveBundledModelURL(for: .chinesePIINER),
                  bundle.url(forResource: "vocab", withExtension: "txt") != nil {
            nerSlotState = .bundledReady
            cachedCoreMLNER = CoreMLChinesePIINEREngine(modelDirectory: bundledNER.deletingLastPathComponent())
        } else {
            nerSlotState = .notDownloaded
            cachedCoreMLNER = nil
        }
    }

    func state(for slot: LocalModelSlot) -> LocalModelState {
        switch slot {
        case .paddleOCR: paddleOCRSlotState
        case .visualPrivacyDetector: visualSlotState
        case .chinesePIINER: nerSlotState
        }
    }

    nonisolated func activeVisualDetector() -> any VisualPrivacyDetectorProtocol {
        let enabled = UserDefaults.standard.object(forKey: Self.visualEnabledKey) as? Bool ?? true
        guard enabled else { return HeuristicVisualPrivacyDetector() }
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(filePath: NSTemporaryDirectory())
        let offlineURL = appSupport.appending(path: "QuickCover/OfflineModels/\(LocalModelSlot.visualPrivacyDetector.rawValue)/\(LocalModelSlot.visualPrivacyDetector.fileName)")
        if FileManager.default.fileExists(atPath: offlineURL.path) {
            return CoreMLVisualPrivacyDetector(modelURL: offlineURL)
        }
        if let url = Self.findBundledURL(for: .visualPrivacyDetector, in: .main) {
            return CoreMLVisualPrivacyDetector(modelURL: url)
        }
        return HeuristicVisualPrivacyDetector()
    }

    func activeNERProviderSnapshot() -> (any OnDevicePIINERProtocol)? {
        if let customNERProvider { return customNERProvider }
        guard isChineseNEREnabled else { return nil }
        return cachedCoreMLNER
    }

    /// Imports an offline model pack (`.zip`, `.mlpackage`, `.mlmodelc`, or folder) completely locally.
    func importOfflinePackage(from sourceURL: URL, for slot: LocalModelSlot, expectedSHA256: String? = nil) async throws {
        isImporting = true
        defer { isImporting = false }

        let needsSecurityScope = sourceURL.startAccessingSecurityScopedResource()
        defer { if needsSecurityScope { sourceURL.stopAccessingSecurityScopedResource() } }

        guard FileManager.default.fileExists(atPath: sourceURL.path) else {
            throw LocalModelImportError.accessDenied
        }
        if let expectedSHA256, !Self.verifySHA256(fileURL: sourceURL, expectedHex: expectedSHA256) {
            throw LocalModelImportError.sha256Mismatch
        }

        let fm = FileManager.default
        let stagingDir = fm.temporaryDirectory.appending(path: "qc_model_import_\(UUID().uuidString)", directoryHint: .isDirectory)
        try fm.createDirectory(at: stagingDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: stagingDir) }

        if sourceURL.pathExtension.lowercased() == "zip" {
            try Self.unzip(fileAt: sourceURL, to: stagingDir)
        } else {
            let dest = stagingDir.appending(path: sourceURL.lastPathComponent)
            try fm.copyItem(at: sourceURL, to: dest)
        }

        // Compile any .mlpackage bundles found inside staging into .mlmodelc, keeping auxiliary files (.txt/.json).
        let targetDir = offlineDirectory(for: slot)
        let tempOutput = fm.temporaryDirectory.appending(path: "qc_model_ready_\(UUID().uuidString)", directoryHint: .isDirectory)
        try fm.createDirectory(at: tempOutput, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempOutput) }

        var compiledCount = 0
        let discoveredItems = Self.collectFilesAndBundles(in: stagingDir)
        var skipPrefixes: [String] = []
        for item in discoveredItems {
            if skipPrefixes.contains(where: { item.path.hasPrefix($0) }) { continue }
            let ext = item.pathExtension.lowercased()
            if ext == "mlpackage" {
                let compiledTemp = try await MLModel.compileModel(at: item)
                let baseName = item.deletingPathExtension().lastPathComponent
                let finalURL = tempOutput.appending(path: "\(baseName).mlmodelc")
                if fm.fileExists(atPath: finalURL.path) { try fm.removeItem(at: finalURL) }
                try fm.moveItem(at: compiledTemp, to: finalURL)
                compiledCount += 1
                skipPrefixes.append(item.path)
            } else if ext == "mlmodelc" {
                let finalURL = tempOutput.appending(path: item.lastPathComponent)
                if fm.fileExists(atPath: finalURL.path) { try fm.removeItem(at: finalURL) }
                try fm.copyItem(at: item, to: finalURL)
                compiledCount += 1
                skipPrefixes.append(item.path)
            } else if ext == "txt" || ext == "json" {
                let finalURL = tempOutput.appending(path: item.lastPathComponent)
                try? fm.removeItem(at: finalURL)
                try fm.copyItem(at: item, to: finalURL)
            }
        }

        guard compiledCount > 0 else {
            throw LocalModelImportError.invalidPackageStructure
        }

        // Slot-specific structural validation
        if slot == .chinesePIINER {
            let hasVocab = fm.fileExists(atPath: tempOutput.appending(path: "vocab.txt").path)
            let hasLabels = fm.fileExists(atPath: tempOutput.appending(path: "labels.json").path)
            let hasModel = fm.fileExists(atPath: tempOutput.appending(path: LocalModelSlot.chinesePIINER.fileName).path)
            guard hasVocab && hasLabels && hasModel else {
                throw LocalModelImportError.invalidPackageStructure
            }
        } else if slot == .paddleOCR {
            let hasDet = fm.fileExists(atPath: tempOutput.appending(path: "QuickCoverPPOCRDet.mlmodelc").path)
            let hasRec = fm.fileExists(atPath: tempOutput.appending(path: "QuickCoverPPOCRRec.mlmodelc").path)
            guard hasDet && hasRec else {
                throw LocalModelImportError.invalidPackageStructure
            }
        }

        try fm.createDirectory(at: storageRoot, withIntermediateDirectories: true)
        if fm.fileExists(atPath: targetDir.path) {
            try fm.removeItem(at: targetDir)
        }
        try fm.moveItem(at: tempOutput, to: targetDir)
        PaddleOCRCoreMLEngine.shared.releaseCachedModels()
        refreshStates()
    }

    /// Explicit user-initiated download helper with mandatory SHA-256 verification.
    func downloadOfflinePackage(from remoteURL: URL, for slot: LocalModelSlot, expectedSHA256: String) async throws {
        let (tempFile, _) = try await URLSession.shared.download(from: remoteURL)
        defer { try? FileManager.default.removeItem(at: tempFile) }
        try await importOfflinePackage(from: tempFile, for: slot, expectedSHA256: expectedSHA256)
    }

    func removeDownloadedModel(_ slot: LocalModelSlot) {
        let target = offlineDirectory(for: slot)
        try? FileManager.default.removeItem(at: target)
        if slot == .paddleOCR { PaddleOCRCoreMLEngine.shared.releaseCachedModels() }
        if slot == .chinesePIINER { cachedCoreMLNER?.releaseCachedModel() }
        if slot == .visualPrivacyDetector { cachedCoreMLVisual?.releaseCachedModel() }
        refreshStates()
    }

    /// Releases cached MLModel weights from memory (e.g., on memory warning or leaving editor).
    func releaseMemoryCaches() {
        cachedCoreMLVisual?.releaseCachedModel()
        cachedCoreMLNER?.releaseCachedModel()
        PaddleOCRCoreMLEngine.shared.releaseCachedModels()
    }

    /// Verifies an offline model file against an expected lowercase hex SHA-256 digest before activation.
    nonisolated static func verifySHA256(fileURL: URL, expectedHex: String) -> Bool {
        guard let data = try? Data(contentsOf: fileURL, options: .mappedIfSafe) else { return false }
        let digest = SHA256.hash(data: data)
        let actual = digest.map { String(format: "%02x", $0) }.joined()
        return actual.caseInsensitiveCompare(expectedHex) == .orderedSame
    }

    // MARK: - Pure Swift ZIP Extractor (Apple Compression framework)

    /// Extracts standard STORED (method 0) and DEFLATED (method 8) ZIP archives using built-in `Compression`.
    nonisolated static func unzip(fileAt zipURL: URL, to destinationDir: URL) throws {
        let data = try Data(contentsOf: zipURL, options: .mappedIfSafe)
        guard data.count >= 22 else { throw LocalModelImportError.zipExtractionFailed }

        func readUInt16(_ offset: Int) -> UInt16 {
            UInt16(data[offset]) | (UInt16(data[offset + 1]) << 8)
        }
        func readUInt32(_ offset: Int) -> UInt32 {
            UInt32(data[offset]) | (UInt32(data[offset + 1]) << 8) | (UInt32(data[offset + 2]) << 16) | (UInt32(data[offset + 3]) << 24)
        }

        // Locate End of Central Directory (0x06054b50)
        var eocdOffset: Int?
        let minSearch = max(0, data.count - 65557)
        for i in stride(from: data.count - 22, through: minSearch, by: -1) {
            if readUInt32(i) == 0x06054B50 {
                eocdOffset = i
                break
            }
        }
        guard let eocd = eocdOffset else { throw LocalModelImportError.zipExtractionFailed }
        let totalEntries = Int(readUInt16(eocd + 10))
        var cdOffset = Int(readUInt32(eocd + 16))
        let fm = FileManager.default
        let destCanonical = destinationDir.standardizedFileURL.path

        for _ in 0..<totalEntries {
            guard cdOffset + 46 <= data.count, readUInt32(cdOffset) == 0x02014B50 else {
                throw LocalModelImportError.zipExtractionFailed
            }
            let method = readUInt16(cdOffset + 10)
            let compSize = Int(readUInt32(cdOffset + 20))
            let uncompSize = Int(readUInt32(cdOffset + 24))
            let nameLen = Int(readUInt16(cdOffset + 28))
            let extraLen = Int(readUInt16(cdOffset + 30))
            let commentLen = Int(readUInt16(cdOffset + 32))
            let localHeaderOffset = Int(readUInt32(cdOffset + 42))

            guard cdOffset + 46 + nameLen <= data.count,
                  let entryName = String(data: data[(cdOffset + 46)..<(cdOffset + 46 + nameLen)], encoding: .utf8) else {
                throw LocalModelImportError.zipExtractionFailed
            }
            cdOffset += 46 + nameLen + extraLen + commentLen

            // Guard against path traversal and macOS resource fork metadata
            if entryName.hasPrefix("__MACOSX") || entryName.contains("..") { continue }
            let targetURL = destinationDir.appending(path: entryName).standardizedFileURL
            guard targetURL.path.hasPrefix(destCanonical) else { continue }

            if entryName.hasSuffix("/") {
                try fm.createDirectory(at: targetURL, withIntermediateDirectories: true)
                continue
            }

            guard localHeaderOffset + 30 <= data.count, readUInt32(localHeaderOffset) == 0x04034B50 else {
                throw LocalModelImportError.zipExtractionFailed
            }
            let lhNameLen = Int(readUInt16(localHeaderOffset + 26))
            let lhExtraLen = Int(readUInt16(localHeaderOffset + 28))
            let payloadStart = localHeaderOffset + 30 + lhNameLen + lhExtraLen
            let payloadEnd = payloadStart + compSize
            guard payloadEnd <= data.count else { throw LocalModelImportError.zipExtractionFailed }

            try fm.createDirectory(at: targetURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let compressedSlice = data[payloadStart..<payloadEnd]

            if method == 0 {
                try compressedSlice.write(to: targetURL)
            } else if method == 8 {
                if uncompSize == 0 {
                    try Data().write(to: targetURL)
                } else {
                    var outBuffer = Data(count: uncompSize)
                    let decodedCount = compressedSlice.withUnsafeBytes { srcPtr in
                        outBuffer.withUnsafeMutableBytes { dstPtr in
                            guard let srcBase = srcPtr.bindMemory(to: UInt8.self).baseAddress,
                                  let dstBase = dstPtr.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                            return compression_decode_buffer(dstBase, uncompSize, srcBase, compSize, nil, COMPRESSION_ZLIB)
                        }
                    }
                    guard decodedCount == uncompSize else { throw LocalModelImportError.zipExtractionFailed }
                    try outBuffer.write(to: targetURL)
                }
            } else {
                throw LocalModelImportError.zipExtractionFailed
            }
        }
    }

    private func resolveBundledModelURL(for slot: LocalModelSlot) -> URL? {
        Self.findBundledURL(for: slot, in: bundle)
    }

    private nonisolated static func findBundledURL(for slot: LocalModelSlot, in bundle: Bundle) -> URL? {
        let base = slot.fileName.replacingOccurrences(of: ".mlmodelc", with: "")
        return bundle.url(forResource: base, withExtension: "mlmodelc")
            ?? bundle.url(forResource: base, withExtension: "mlpackage")
    }

    private static func collectFilesAndBundles(in root: URL) -> [URL] {
        guard let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isDirectoryKey]) else {
            return []
        }
        return (enumerator.allObjects as? [URL] ?? []).sorted { $0.path.count < $1.path.count }
    }

    private static func directorySize(at url: URL) -> Int64 {
        guard let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey]) else {
            return (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
        }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let size = (try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize) {
                total += Int64(size)
            }
        }
        return total
    }
}
