import CoreGraphics
import CoreText
import Foundation
import UIKit

/// Target aspect-ratio presets for splitting tall screenshots into multi-image social carousels.
enum SlicePreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case xiaohongshu3x4
    case instagram4x5
    case story9x16
    case phoneScreen
    case square1x1

    var id: String { rawValue }

    var titleKey: String { "slice.preset.\(rawValue)" }

    var ratioBadge: String {
        switch self {
        case .xiaohongshu3x4: "3:4"
        case .instagram4x5: "4:5"
        case .story9x16: "9:16"
        case .phoneScreen: "1:2.16"
        case .square1x1: "1:1"
        }
    }

    var widthToHeightRatio: CGFloat {
        switch self {
        case .xiaohongshu3x4: 3.0 / 4.0
        case .instagram4x5: 4.0 / 5.0
        case .story9x16: 9.0 / 16.0
        case .phoneScreen: 1.0 / 2.16
        case .square1x1: 1.0
        }
    }

    /// Social carousel feeds (Xiaohongshu / Instagram / Square) lock all slides to Slide 1's aspect ratio,
    /// so padding a shorter final slice prevents the platform from cropping the last slide's content.
    var prefersUniformFinalSlide: Bool {
        switch self {
        case .xiaohongshu3x4, .instagram4x5, .square1x1: true
        case .story9x16, .phoneScreen: false
        }
    }
}

/// Configuration for splitting long screenshots into crisp, readable multi-page carousels.
struct SliceOptions: Equatable, Codable, Sendable {
    var isEnabled: Bool = false
    var preset: SlicePreset = .xiaohongshu3x4
    /// Automatically shifts cut lines into whitespace gaps so OCR text lines & redaction masks are never cut in half.
    var smartAvoidText: Bool = true
    /// Draws a subtle `1 / N` pill badge in the bottom-right corner of each slice.
    var showsPageBadge: Bool = true
    /// Wraps each slice individually onto a matching studio backdrop card instead of raw edge-to-edge cuts.
    var framesEachSlice: Bool = false

    static let off = SliceOptions()
}

/// Vertical pixel interval `[topY, bottomY)` in top-left image coordinates for a single slice.
struct SliceSpan: Equatable, Sendable {
    let index: Int
    let topY: Int
    let bottomY: Int

    var height: Int { max(1, bottomY - topY) }
}

/// Smart OCR-aware & whitespace-seeking long-screenshot slicer.
enum LongImageSlicer {

    private static let sRGB = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

    /// Whether an image is tall enough (`height / width >= 2.15`) to benefit from carousel slicing.
    static func isLongImage(size: CGSize) -> Bool {
        guard size.width > 0 else { return false }
        return (size.height / size.width) >= 2.15
    }

    /// Computes vertical cut spans (`0..<image.height` from top) that avoid bisecting protected OCR lines
    /// and redaction boxes while seeking low-energy horizontal background rows.
    static func computeSpans(
        for image: CGImage,
        options: SliceOptions,
        protectedRects: [CGRect] = []
    ) -> [SliceSpan] {
        let w = image.width
        let h = image.height
        guard w > 0, h > 0 else { return [] }

        let rawRatio = options.preset.widthToHeightRatio
        // When wrapping each slice onto a studio card, slightly shorter inner content leaves room for card margins.
        let effectiveTargetH: Int = if options.framesEachSlice {
            max(64, Int((CGFloat(w) / rawRatio * 0.88).rounded()))
        } else {
            max(64, Int((CGFloat(w) / rawRatio).rounded()))
        }

        if h <= Int(Double(effectiveTargetH) * 1.15) {
            return [SliceSpan(index: 0, topY: 0, bottomY: h)]
        }

        let protectedBands = mergedProtectedIntervals(rects: protectedRects, imageHeight: h)
        let rowEnergies = options.smartAvoidText ? computeRowEnergies(of: image) : []

        var spans: [SliceSpan] = []
        var cursorY = 0
        var idx = 0

        while cursorY < h {
            let remaining = h - cursorY
            if remaining <= Int(Double(effectiveTargetH) * 1.16) {
                spans.append(SliceSpan(index: idx, topY: cursorY, bottomY: h))
                break
            }

            let idealY = cursorY + effectiveTargetH
            let cutY: Int
            if options.smartAvoidText {
                let strictMaxY = (options.preset.prefersUniformFinalSlide && !options.framesEachSlice)
                    ? min(h - 32, idealY)
                    : min(h - 32, cursorY + Int(Double(effectiveTargetH) * 1.12))
                let fwd = (options.preset.prefersUniformFinalSlide && !options.framesEachSlice)
                    ? 0
                    : Int(Double(effectiveTargetH) * 0.10)
                cutY = findSmartCutY(
                    idealY: idealY,
                    minY: max(cursorY + Int(Double(effectiveTargetH) * 0.52), cursorY + 32),
                    maxY: strictMaxY,
                    searchBack: Int(Double(effectiveTargetH) * 0.24),
                    searchForward: fwd,
                    protectedBands: protectedBands,
                    rowEnergies: rowEnergies
                )
            } else {
                cutY = min(h, idealY)
            }

            let safeCut = max(cursorY + 16, min(h, cutY))
            spans.append(SliceSpan(index: idx, topY: cursorY, bottomY: safeCut))
            cursorY = safeCut
            idx += 1
        }

        return spans
    }

    /// Renders all final `CGImage` slices for preview carousels, multi-photo library save, or multi-page PDF export.
    static func renderSlices(
        redactedBase: CGImage,
        sliceOptions: SliceOptions,
        protectedRects: [CGRect] = [],
        deviceFrame: DeviceFrameOptions = .none,
        watermark: WatermarkOptions = .off
    ) -> [CGImage] {
        // If user framed the entire long screenshot first (e.g. extended iPhone frame or Window Chrome)
        // and did NOT ask to frame each slice separately, slice the framed result; otherwise slice the
        // redacted base and optionally wrap each slice in its own studio card!
        let slicesSource: CGImage
        let mappedProtected: [CGRect]
        if !sliceOptions.framesEachSlice && deviceFrame.isStudioCanvasActive {
            let postWM: WatermarkOptions = (watermark.isActive && watermark.placement != .tiled) ? watermark : .off
            slicesSource = DeviceFrameRenderer.render(
                screen: redactedBase,
                options: deviceFrame,
                watermark: postWM,
                targetAspectOverride: nil
            )
            // Scale protected y-intervals proportionally onto the framed tall canvas
            let scaleY = CGFloat(slicesSource.height) / max(CGFloat(redactedBase.height), 1)
            mappedProtected = protectedRects.map {
                CGRect(x: $0.minX, y: $0.minY * scaleY, width: $0.width, height: $0.height * scaleY)
            }
        } else {
            slicesSource = redactedBase
            mappedProtected = protectedRects
        }

        let spans = computeSpans(for: slicesSource, options: sliceOptions, protectedRects: mappedProtected)
        guard spans.count > 1 else {
            let single = MaskRenderer.applyStudioAndAspect(
                redactedBase,
                watermark: watermark,
                deviceFrame: deviceFrame,
                exportAspectRatio: .original
            )
            return [single]
        }

        let total = spans.count
        let targetUniformH = max(64, Int((CGFloat(slicesSource.width) / sliceOptions.preset.widthToHeightRatio).rounded()))

        var output: [CGImage] = []
        output.reserveCapacity(total)

        for (i, span) in spans.enumerated() {
            let cropRect = CGRect(x: 0, y: span.topY, width: slicesSource.width, height: span.height)
            guard let rawSlice = slicesSource.cropping(to: cropRect) else { continue }

            var pageImage: CGImage
            if sliceOptions.framesEachSlice {
                var cardOpts = deviceFrame
                if !cardOpts.isActive || cardOpts.frameMode == .hardware || cardOpts.frameMode == .smart {
                    cardOpts.model = nil
                    cardOpts.frameMode = .glassCard
                }
                cardOpts.showsBackground = true
                let postWM: WatermarkOptions = (watermark.isActive && watermark.placement != .tiled) ? watermark : .off
                pageImage = DeviceFrameRenderer.render(
                    screen: rawSlice,
                    options: cardOpts,
                    watermark: postWM,
                    targetAspectOverride: sliceOptions.preset.widthToHeightRatio
                )
            } else if sliceOptions.preset.prefersUniformFinalSlide && rawSlice.height < targetUniformH {
                pageImage = padBottomToHeight(rawSlice, targetHeight: targetUniformH)
            } else {
                pageImage = rawSlice
            }

            if sliceOptions.showsPageBadge {
                pageImage = stampPageBadge(on: pageImage, page: i + 1, total: total)
            }
            output.append(pageImage)
        }

        return output
    }

    // MARK: - Smart Cut Seam Scoring

    private static func mergedProtectedIntervals(rects: [CGRect], imageHeight: Int) -> [ClosedRange<Int>] {
        let h = imageHeight
        var raw: [ClosedRange<Int>] = []
        raw.reserveCapacity(rects.count)
        for r in rects where r.height > 1 && r.height < CGFloat(h) * 0.35 {
            let pad = max(3, Int((r.height * 0.14).rounded()))
            let lo = max(0, Int(r.minY.rounded(.down)) - pad)
            let hi = min(h, Int(r.maxY.rounded(.up)) + pad)
            if hi > lo {
                raw.append(lo...hi)
            }
        }
        guard !raw.isEmpty else { return [] }
        raw.sort { $0.lowerBound < $1.lowerBound }

        var merged: [ClosedRange<Int>] = [raw[0]]
        for interval in raw.dropFirst() {
            let last = merged[merged.count - 1]
            if interval.lowerBound <= last.upperBound + 2 {
                merged[merged.count - 1] = last.lowerBound...max(last.upperBound, interval.upperBound)
            } else {
                merged.append(interval)
            }
        }
        return merged
    }

    /// Computes per-row visual activity energy `[0...255]` in top-down Y coordinates using a compact 64px-wide strip.
    private static func computeRowEnergies(of image: CGImage) -> [Double] {
        let h = image.height
        let sampleW = min(64, max(8, image.width))
        guard h >= 8,
              let ctx = CGImage.rgbaContext(width: sampleW, height: h),
              let ptr = ctx.data else {
            return Array(repeating: 0, count: max(0, h))
        }
        ctx.interpolationQuality = .low
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: sampleW, height: h))
        let bytes = ptr.assumingMemoryBound(to: UInt8.self)
        let stride = ctx.bytesPerRow

        // Note: `CGImage.rgbaContext` stores row 0 at the visual TOP of the drawn CGImage in CGBitmapContext memory!
        var energies = [Double](repeating: 0, count: h)
        for y in 0..<h {
            let rowPtr = bytes + y * stride
            let nextPtr = bytes + min(h - 1, y + 1) * stride
            var diffSum = 0.0
            for x in 0..<sampleW {
                let c = x * 4
                let r = Double(rowPtr[c]), g = Double(rowPtr[c + 1]), b = Double(rowPtr[c + 2])
                if x + 1 < sampleW {
                    let rn = Double(rowPtr[c + 4]), gn = Double(rowPtr[c + 5]), bn = Double(rowPtr[c + 6])
                    diffSum += (abs(r - rn) + abs(g - gn) + abs(b - bn)) / 3.0
                }
                let rv = Double(nextPtr[c]), gv = Double(nextPtr[c + 1]), bv = Double(nextPtr[c + 2])
                diffSum += (abs(r - rv) + abs(g - gv) + abs(b - bv)) / 3.0
            }
            energies[y] = diffSum / Double(sampleW * 2)
        }
        return energies
    }

    private static func findSmartCutY(
        idealY: Int,
        minY: Int,
        maxY: Int,
        searchBack: Int,
        searchForward: Int,
        protectedBands: [ClosedRange<Int>],
        rowEnergies: [Double]
    ) -> Int {
        let lo = max(minY, idealY - searchBack)
        let hi = min(maxY, idealY + searchForward)
        guard hi > lo else { return min(maxY, max(minY, idealY)) }

        let span = Double(max(1, hi - lo))
        var bestY = idealY
        var bestScore = Double.greatestFiniteMagnitude

        for y in Swift.stride(from: lo, through: hi, by: 2) {
            var score = 0.0

            // 1. Strongly avoid cutting inside any OCR text line or privacy mask box
            for band in protectedBands {
                if band.lowerBound > y { break }
                if band.contains(y) {
                    let distToEdge = Double(min(y - band.lowerBound, band.upperBound - y))
                    score += 10_000.0 + distToEdge * 25.0
                    break
                }
            }

            // 2. Prefer flat whitespace rows (3-row local window energy)
            if !rowEnergies.isEmpty {
                let e0 = rowEnergies[max(0, y - 1)]
                let e1 = rowEnergies[min(rowEnergies.count - 1, y)]
                let e2 = rowEnergies[min(rowEnergies.count - 1, y + 1)]
                score += (e0 + e1 * 2.0 + e2) * 2.2
            }

            // 3. Gentle pull toward `idealY` so slices keep balanced heights
            let normDist = Double(abs(y - idealY)) / span
            score += normDist * normDist * 16.0

            if score < bestScore {
                bestScore = score
                bestY = y
            }
        }

        return bestY
    }

    // MARK: - Final Slide Padding & Page Counter Pill

    private static func padBottomToHeight(_ slice: CGImage, targetHeight: Int) -> CGImage {
        guard targetHeight > slice.height,
              let ctx = CGImage.rgbaContext(width: slice.width, height: targetHeight) else {
            return slice
        }
        let fill = bottomStripMedianColor(of: slice)
        ctx.setFillColor(fill)
        ctx.fill(CGRect(x: 0, y: 0, width: slice.width, height: targetHeight))
        ctx.interpolationQuality = .high
        ctx.draw(slice, in: CGRect(x: 0, y: targetHeight - slice.height, width: slice.width, height: slice.height))
        return ctx.makeImage() ?? slice
    }

    private static func bottomStripMedianColor(of image: CGImage) -> CGColor {
        let stripH = max(1, min(8, image.height))
        guard let sub = image.cropping(to: CGRect(x: 0, y: image.height - stripH, width: image.width, height: stripH)),
              let tiny = CGImage.rgbaContext(width: 16, height: 1),
              let ptr = tiny.data else {
            return CGColor(colorSpace: sRGB, components: [0.97, 0.97, 0.98, 1])!
        }
        tiny.draw(sub, in: CGRect(x: 0, y: 0, width: 16, height: 1))
        let b = ptr.assumingMemoryBound(to: UInt8.self)
        var rs: [UInt8] = [], gs: [UInt8] = [], bs: [UInt8] = []
        for i in 0..<16 {
            rs.append(b[i * 4]); gs.append(b[i * 4 + 1]); bs.append(b[i * 4 + 2])
        }
        rs.sort(); gs.sort(); bs.sort()
        return CGColor(
            colorSpace: sRGB,
            components: [CGFloat(rs[8]) / 255.0, CGFloat(gs[8]) / 255.0, CGFloat(bs[8]) / 255.0, 1]
        )!
    }

    private static func stampPageBadge(on image: CGImage, page: Int, total: Int) -> CGImage {
        let w = image.width
        let h = image.height
        guard let ctx = CGImage.rgbaContext(width: w, height: h) else { return image }
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))

        let shortSide = CGFloat(min(w, h))
        let fontSize = max(15, min(32, (shortSide * 0.024).rounded()))
        let label = "\(page) / \(total)"
        let attr = NSAttributedString(
            string: label,
            attributes: [
                .font: UIFont.monospacedDigitSystemFont(ofSize: fontSize, weight: .semibold),
                .foregroundColor: UIColor.white,
            ]
        )
        let line = CTLineCreateWithAttributedString(attr)
        let bounds = CTLineGetBoundsWithOptions(line, .useOpticalBounds)

        let padX = fontSize * 0.72
        let padY = fontSize * 0.38
        let pillW = bounds.width + padX * 2
        let pillH = bounds.height + padY * 2
        let margin = max(18, (shortSide * 0.032).rounded())
        let pillRect = CGRect(
            x: CGFloat(w) - pillW - margin,
            y: margin,
            width: pillW,
            height: pillH
        )
        let pillPath = UIBezierPath(roundedRect: pillRect, cornerRadius: pillH / 2).cgPath

        ctx.saveGState()
        ctx.addPath(pillPath)
        ctx.setFillColor(CGColor(colorSpace: sRGB, components: [0.08, 0.09, 0.11, 0.62])!)
        ctx.fillPath()
        ctx.addPath(pillPath)
        ctx.setStrokeColor(CGColor(colorSpace: sRGB, components: [1, 1, 1, 0.22])!)
        ctx.setLineWidth(max(1.0, fontSize * 0.06))
        ctx.strokePath()

        ctx.textPosition = CGPoint(
            x: pillRect.midX - bounds.width / 2 - bounds.origin.x,
            y: pillRect.midY - bounds.height / 2 - bounds.origin.y
        )
        CTLineDraw(line, ctx)
        ctx.restoreGState()

        return ctx.makeImage() ?? image
    }
}
