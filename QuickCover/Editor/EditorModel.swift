import CoreGraphics
import Foundation
import Observation
import UniformTypeIdentifiers

/// One thing on the picture that is covered, or can be.
struct MaskItem: Identifiable, Equatable, Sendable {
    enum Group: String, Sendable {
        case face, text, code
    }

    enum Origin: Sendable, Equatable {
        /// Found by the recognizer and on by default.
        case suggestion
        /// Medium-confidence suspected privacy item: off by default, shown as dashed outline for 1-tap cover.
        case candidate
        /// Drawn by hand.
        case manual
        /// A text line no rule matched; off until asked for.
        case textLine
    }

    let id: Int
    var group: Group
    var origin: Origin
    /// For text that matched a rule, which one.
    var rule: TextRule?
    /// True when detected as a non-face chat avatar.
    var isAvatar: Bool
    /// The boxes of the item, each top-left, top-right, bottom-right, bottom-left, in upright
    /// full-size pixels.
    var quads: [[CGPoint]]
    var isOn: Bool
    /// What was read there. For the checklist's accessibility label and for tests.
    var evidence: String
    /// Text the recognizer read, a rule's hit or a text line. Not a box drawn by hand.
    var isTextRead: Bool { group == .text && origin != .manual }

    /// Height of Vision's box before any padding, in upright full-size pixels.
    var textHeight: CGFloat?

    init(id: Int, group: Group, origin: Origin, rule: TextRule?, quads: [[CGPoint]], isOn: Bool, evidence: String,
         textHeight: CGFloat? = nil, isAvatar: Bool = false) {
        precondition(!quads.isEmpty, "an item is at least one box")
        self.id = id
        self.group = group
        self.origin = origin
        self.rule = rule
        self.isAvatar = isAvatar
        self.quads = quads
        self.isOn = isOn
        self.evidence = evidence
        self.textHeight = textHeight
    }

    init(id: Int, group: Group, origin: Origin, rule: TextRule?, quad: [CGPoint], isOn: Bool, evidence: String,
         textHeight: CGFloat? = nil, isAvatar: Bool = false) {
        self.init(id: id, group: group, origin: origin, rule: rule, quads: [quad], isOn: isOn, evidence: evidence,
                  textHeight: textHeight, isAvatar: isAvatar)
    }

    var quad: [CGPoint] { quads[0] }

    var bounds: CGRect {
        quads.map { Geometry.bounds(of: $0) }.reduce(CGRect.null) { $0.union($1) }
    }

    var isListed: Bool { origin != .textLine || isOn }

    var finding: Finding { findings[0] }

    var findings: [Finding] {
        quads.map {
            Finding(kind: Kind.of(group, isAvatar: isAvatar), rule: rule, quad: $0, evidence: evidence,
                    textHeight: textHeight, drawnByHand: origin == .manual)
        }
    }

    private enum Kind {
        static func of(_ group: Group, isAvatar: Bool) -> Finding.Kind {
            switch group {
            case .face: isAvatar ? .avatar : .face
            case .text: .text
            case .code: .code
            }
        }
    }
}

/// Interactive magic animation burst emitted whenever covers are added, erased, removed, or restyled.
struct MagicBurstEvent: Identifiable, Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case cover
        case erase
        case uncover
        case styleMorph
        case aiScan
    }

    let id: UUID
    /// Bounding rects in upright full-size pixels where the particle/shimmer wave originates.
    let rects: [CGRect]
    let kind: Kind
    let createdAt: TimeInterval

    init(rects: [CGRect], kind: Kind, createdAt: TimeInterval = Date().timeIntervalSinceReferenceDate) {
        self.id = UUID()
        self.rects = rects
        self.kind = kind
        self.createdAt = createdAt
    }
}

/// The picture being worked on: covers, Apple Intelligence semantic scan, style/color/emoji/granularity,
/// interactive magic animation events, anti-theft watermark, and export.
@MainActor
@Observable
final class EditorModel {

    enum Recognition: Equatable {
        case running
        case done
        /// Nothing was found in time or the recognizer failed: only hand-drawn boxes are available.
        case failed
    }

    /// Defaults that survive launches. Local only.
    struct Preferences: Equatable, Sendable {
        var style: MaskStyle
        var stripMetadata: Bool
        var solidColor: SolidColorPreset = .black
        var customSolidColor: CustomColorRGB? = nil
        var mosaicTint: MosaicTint = .original
        var emoji: String = EmojiPreset.default
        var recentEmojis: [String] = []
        var strength: MaskStrength = .standard
        var exportFormat: ExportFormat = .original
        var exportQuality: Double = 0.92
        var autoAppleIntelligence: Bool = true

        static let styleKey = "editor.style"
        static let stripMetadataKey = "editor.stripMetadata"
        static let solidColorKey = "editor.solidColor"
        static let customSolidColorKey = "editor.customSolidColor"
        static let mosaicTintKey = "editor.mosaicTint"
        static let emojiKey = "editor.emoji"
        static let recentEmojisKey = "editor.recentEmojis"
        static let strengthKey = "editor.strength"
        static let exportFormatKey = "editor.exportFormat"
        static let exportQualityKey = "editor.exportQuality"
        static let autoAppleIntelligenceKey = "editor.autoAppleIntelligence"

        init(
            style: MaskStyle,
            stripMetadata: Bool,
            solidColor: SolidColorPreset = .black,
            customSolidColor: CustomColorRGB? = nil,
            mosaicTint: MosaicTint = .original,
            emoji: String = EmojiPreset.default,
            recentEmojis: [String] = [],
            strength: MaskStrength = .standard,
            exportFormat: ExportFormat = .original,
            exportQuality: Double = 0.92,
            autoAppleIntelligence: Bool = true
        ) {
            self.style = style
            self.stripMetadata = stripMetadata
            self.solidColor = solidColor
            self.customSolidColor = customSolidColor
            self.mosaicTint = mosaicTint
            self.emoji = emoji
            self.recentEmojis = recentEmojis
            self.strength = strength
            self.exportFormat = exportFormat
            self.exportQuality = min(max(exportQuality, 0.50), 1.0)
            self.autoAppleIntelligence = autoAppleIntelligence
        }

        static func load(from defaults: UserDefaults = .standard) -> Preferences {
            let style = defaults.string(forKey: styleKey).flatMap(MaskStyle.init(rawValue:)) ?? .default
            let strip = defaults.object(forKey: stripMetadataKey) == nil ? true : defaults.bool(forKey: stripMetadataKey)
            let solidColor = defaults.string(forKey: solidColorKey).flatMap(SolidColorPreset.init(rawValue:)) ?? .black
            let customSolid = defaults.data(forKey: customSolidColorKey).flatMap {
                try? JSONDecoder().decode(CustomColorRGB.self, from: $0)
            }
            let mosaicTint = defaults.data(forKey: mosaicTintKey).flatMap {
                try? JSONDecoder().decode(MosaicTint.self, from: $0)
            } ?? .original
            let emoji = defaults.string(forKey: emojiKey) ?? EmojiPreset.default
            let recentEmojis = defaults.stringArray(forKey: recentEmojisKey) ?? []
            let strength = defaults.string(forKey: strengthKey).flatMap(MaskStrength.init(rawValue:)) ?? .standard
            let format = defaults.string(forKey: exportFormatKey).flatMap(ExportFormat.init(rawValue:)) ?? .original
            let quality = defaults.object(forKey: exportQualityKey) == nil ? 0.92 : defaults.double(forKey: exportQualityKey)
            let autoAI = defaults.object(forKey: autoAppleIntelligenceKey) == nil ? true : defaults.bool(forKey: autoAppleIntelligenceKey)
            return Preferences(
                style: style,
                stripMetadata: strip,
                solidColor: solidColor,
                customSolidColor: customSolid,
                mosaicTint: mosaicTint,
                emoji: emoji,
                recentEmojis: recentEmojis,
                strength: strength,
                exportFormat: format,
                exportQuality: quality,
                autoAppleIntelligence: autoAI
            )
        }

        func save(to defaults: UserDefaults = .standard) {
            defaults.set(style.rawValue, forKey: Self.styleKey)
            defaults.set(stripMetadata, forKey: Self.stripMetadataKey)
            defaults.set(solidColor.rawValue, forKey: Self.solidColorKey)
            if let customSolidColor, let encoded = try? JSONEncoder().encode(customSolidColor) {
                defaults.set(encoded, forKey: Self.customSolidColorKey)
            } else {
                defaults.removeObject(forKey: Self.customSolidColorKey)
            }
            if let encoded = try? JSONEncoder().encode(mosaicTint) {
                defaults.set(encoded, forKey: Self.mosaicTintKey)
            }
            defaults.set(emoji, forKey: Self.emojiKey)
            defaults.set(recentEmojis, forKey: Self.recentEmojisKey)
            defaults.set(strength.rawValue, forKey: Self.strengthKey)
            defaults.set(exportFormat.rawValue, forKey: Self.exportFormatKey)
            defaults.set(exportQuality, forKey: Self.exportQualityKey)
            defaults.set(autoAppleIntelligence, forKey: Self.autoAppleIntelligenceKey)
        }
    }

    let picture: PictureSource
    /// Upright full-size pixels.
    let size: CGSize
    /// Upright, long side at most `previewLongSide`. The screen shows this, never the full pixels.
    let preview: CGImage
    let previewScale: CGSize

    private(set) var recognition: Recognition = .running
    private(set) var items: [MaskItem] = []
    private(set) var preferences: Preferences
    /// Per-image anti-theft watermark settings (intentionally off by default on each new image).
    var watermark: WatermarkOptions = .off
    /// Per-image Apple device mockup frame applied on export.
    var deviceFrame: DeviceFrameOptions = .none
    /// Per-image export aspect ratio preset (social media covers, App Store screenshots, or original).
    var exportAspectRatio: ExportAspectRatio = .original
    /// Fit vs center-crop fill mode when an explicit export aspect ratio is chosen.
    var exportAspectFit: ExportAspectFitMode = .fit
    /// Backdrop style around the picture when `.fit` aspect framing adds margins.
    var exportAspectBackdrop: ExportAspectBackdrop = .adaptiveBlur
    /// Per-image smart carousel slicing configuration for tall screenshots.
    var sliceOptions: SliceOptions = .off
    /// Whether the current picture is tall enough (`height / width >= 2.15`) to suggest smart carousel slicing.
    var isLongImage: Bool { LongImageSlicer.isLongImage(size: size) }
    /// Protected vertical rects (all OCR text lines + active privacy covers) in full-size pixels so slicing avoids cutting text.
    var sliceProtectedRects: [CGRect] {
        var rects = adoptedScaledTextLines.map { Geometry.bounds(of: $0.quad) }
        for item in items where item.isOn || item.origin == .textLine {
            rects.append(item.bounds)
        }
        return rects
    }
    /// Whether the watermark configuration sheet is presented.
    var watermarkShown = false
    /// Whether the expanded emoji catalog picker sheet is presented.
    var emojiPickerShown = false
    /// Whether the floating in-editor quick style tray is expanded.
    var styleTrayShown = false
    /// Selected hand-drawn box ID for quick reposition or delete on canvas.
    var selectedManualID: Int?
    /// While true the picture is shown without its covers (hold to see the original).
    var showsOriginal = false
    /// Whether Review Each Item is up.
    var reviewShown = false
    /// Whether the drawing tool is selected.
    var drawToolOn = false
    /// The item the picture should scroll to, set by "locate", cleared by the picture once there.
    var locateRequest: Int?

    /// Live status for Apple Intelligence on-device semantic privacy detection.
    private(set) var isRunningIntelligence = false
    private(set) var lastIntelligenceAddedCount: Int?
    private(set) var lastIntelligenceCandidateCount: Int?
    private(set) var lastIntelligenceEngine: AppleIntelligenceAdvisor.Engine?
    /// Latest interactive magic sparkle / shimmer burst for `EditorPicture` to render.
    private(set) var magicBurst: MagicBurstEvent?

    private var nextID = 1
    private var undoStack: [[MaskItem]] = []
    private var redoStack: [[MaskItem]] = []
    private var recognitionTask: Task<Void, Never>?
    /// Scaled `TextLine`s from the most recent `adopt(_:)` so semantic scans retain rawQuads & segments.
    @ObservationIgnored private var adoptedScaledTextLines: [TextLine] = []
    @ObservationIgnored private var lastRecognitionPicture: CGImage?
    var recognitionTimeout: Duration = .seconds(12)
    @ObservationIgnored var onStyleChanged: ((MaskStyle) -> Void)?

    init(picture: PictureSource, previewLongSide: Int = 2048, defaults: UserDefaults = .standard) {
        self.picture = picture
        size = picture.size
        preview = picture.thumbnail(maxLongSide: previewLongSide) ?? .blank
        previewScale = CGSize(width: preview.width > 0 ? size.width / CGFloat(preview.width) : 1,
                              height: preview.height > 0 ? size.height / CGFloat(preview.height) : 1)
        preferences = Preferences.load(from: defaults)
        self.defaults = defaults
    }

    private let defaults: UserDefaults

    /// Combined appearance state for preview & export rendering.
    var maskAppearance: MaskAppearance {
        MaskAppearance(
            style: preferences.style,
            solidColor: preferences.solidColor,
            customSolidColor: preferences.customSolidColor,
            mosaicTint: preferences.mosaicTint,
            emoji: preferences.emoji,
            strength: preferences.strength,
            watermark: watermark
        )
    }

    /// Resolved export options for `MaskRenderer.encode` and `CoveredImageExport`.
    var exportOptions: MaskRenderer.Options {
        MaskRenderer.Options(
            style: preferences.style,
            solidColor: preferences.solidColor,
            customSolidColor: preferences.customSolidColor,
            mosaicTint: preferences.mosaicTint,
            emoji: preferences.emoji,
            strength: preferences.strength,
            watermark: watermark,
            stripMetadata: preferences.stripMetadata,
            format: preferences.exportFormat,
            quality: preferences.exportQuality,
            deviceFrame: deviceFrame,
            exportAspectRatio: exportAspectRatio,
            exportAspectFit: exportAspectFit,
            exportAspectBackdrop: exportAspectBackdrop
        )
    }

    /// Quick-bar emojis merging recently picked custom emojis ahead of curated defaults.
    var quickBarEmojis: [String] {
        var combined: [String] = []
        for symbol in ([preferences.emoji] + preferences.recentEmojis + EmojiPreset.quickBar) {
            guard !symbol.isEmpty, !combined.contains(symbol) else { continue }
            combined.append(symbol)
            if combined.count >= 10 { break }
        }
        return combined
    }

    // MARK: - Recognition & Apple Intelligence

    func startRecognition() {
        guard recognitionTask == nil else { return }
        recognitionTask = Task { [weak self] in
            await self?.recognize()
        }
    }

    func cancelRecognition() {
        recognitionTask?.cancel()
        recognitionTask = nil
    }

    /// Marks the session ready for manual drawing or direct export without running auto-redaction.
    func markReadyWithoutRecognition() {
        cancelRecognition()
        recognition = .done
    }

    func retryRecognition() {
        cancelRecognition()
        items = []
        undoStack = []
        redoStack = []
        locateRequest = nil
        selectedManualID = nil
        showsOriginal = false
        drawToolOn = false
        lastIntelligenceAddedCount = nil
        lastIntelligenceCandidateCount = nil
        lastIntelligenceEngine = nil
        adoptedScaledTextLines = []
        lastRecognitionPicture = nil
        recognition = .running
        startRecognition()
    }

    func resetTransientState() {
        showsOriginal = false
        drawToolOn = false
        reviewShown = false
        watermarkShown = false
        emojiPickerShown = false
        styleTrayShown = false
        selectedManualID = nil
    }

    private func recognize() async {
        let ocrMode = LocalModelManager.shared.ocrEngineMode
        let ocrDir = LocalModelManager.shared.offlineDirectory(for: .paddleOCR)
        let options = Recognizer.Options(
            enableLongImageTiling: true,
            enableZeroFaceSecondPass: true,
            enableSelectiveCorrection: true,
            ocrEngineMode: ocrMode,
            paddleOCROfflineDirectory: ocrDir
        )
        let recognizer = Recognizer(options: options)
        let picture = self.picture
        let fallbackPreview = self.preview
        let timeout = recognitionTimeout
        let outcome = await withTaskGroup(of: (RecognitionResult, CGImage)?.self) { group in
            group.addTask {
                let input = picture.recognitionImage() ?? fallbackPreview
                guard let result = try? await recognizer.recognize(input) else { return nil }
                return (result, input)
            }
            group.addTask {
                try? await Task.sleep(for: timeout)
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
        guard !Task.isCancelled else { return }
        if let (result, recognitionInput) = outcome {
            lastRecognitionPicture = recognitionInput
            adopt(result)
            recognition = .done
            let initialRects = enabledItems.map(\.bounds)
            if !initialRects.isEmpty {
                emitBurst(rects: initialRects, kind: preferences.style == .conceal ? .erase : .cover)
            }
            if preferences.autoAppleIntelligence {
                await runAppleIntelligenceScan(applyMagicErase: false, silentWhenNone: true)
            }
        } else {
            recognition = .failed
        }
        recognitionTask = nil
    }

    /// Runs on-device semantic PII detection (2D Layout KV, Native NLP, Custom Dictionary, CoreML NER,
    /// and Windowed Apple Intelligence) across all OCR lines, adding precise substring masks for
    /// high-confidence items and dashed canvas candidates for medium-confidence items.
    @discardableResult
    func runAppleIntelligenceScan(applyMagicErase: Bool = false, silentWhenNone: Bool = false) async -> Int {
        guard !isRunningIntelligence else { return 0 }
        isRunningIntelligence = true
        defer { isRunningIntelligence = false }

        let allLines: [TextLine] = if !adoptedScaledTextLines.isEmpty {
            adoptedScaledTextLines
        } else {
            items.filter { $0.origin == .textLine }.map {
                TextLine(quad: $0.quad, text: $0.evidence, lineHeight: $0.textHeight)
            }
        }
        let existingFindings = items.filter { $0.origin == .suggestion || $0.origin == .candidate }.flatMap(\.findings)
        let customSnapshot = CustomWordListStore.shared.snapshot()
        let nerProvider = LocalModelManager.shared.activeNERProviderSnapshot()

        let report = await AppleIntelligenceAdvisor.detectSensitiveEntities(
            lines: allLines,
            existingFindings: existingFindings,
            imageSize: size,
            image: lastRecognitionPicture,
            customWords: customSnapshot,
            nerProvider: nerProvider,
            allowAppleIntelligence: true
        )
        guard !Task.isCancelled else { return 0 }

        // Merge any visual privacy findings (CoreML license plates / chat avatars) when image pixels exist.
        var extraVisuals = report.avatarFindings
        if let recPic = lastRecognitionPicture {
            let visualDetector = LocalModelManager.shared.activeVisualDetector()
            let existingFaces = items.filter { $0.group == .face }.map(\.bounds)
            let layout = LayoutContext(scene: report.scene, kvHits: [], avatarFindings: [], lineRoles: [:])
            let visualHits = await visualDetector.detect(in: recPic, layout: layout, existingFaces: existingFaces)
            for hit in visualHits where !extraVisuals.contains(hit) {
                extraVisuals.append(hit)
            }
        }

        let existingCoveredBoxes = items.filter { $0.origin == .suggestion || $0.origin == .candidate }.map(\.bounds)
        var newHighItems: [MaskItem] = []
        var newCandidateItems: [MaskItem] = []

        func alreadyPresent(_ box: CGRect, in pool: [CGRect]) -> Bool {
            let boxArea = max(box.width * box.height, 1)
            return pool.contains { existing in
                let inter = box.intersection(existing)
                guard !inter.isNull else { return false }
                let minArea = max(min(boxArea, existing.width * existing.height), 1)
                return (inter.width * inter.height) / minArea >= 0.65
            }
        }

        for hit in report.findings {
            guard allLines.indices.contains(hit.lineIndex) else { continue }
            let line = allLines[hit.lineIndex]
            let quad = SubstringQuadMapper.quad(for: hit.range, in: line, rule: hit.rule, allLines: allLines)
            let rect = Geometry.bounds(of: quad)
            let checkPool = existingCoveredBoxes + newHighItems.map(\.bounds) + newCandidateItems.map(\.bounds)
            guard !alreadyPresent(rect, in: checkPool) else { continue }

            let isHigh = hit.confidence == .high
            let item = MaskItem(
                id: nextID,
                group: .text,
                origin: isHigh ? .suggestion : .candidate,
                rule: hit.rule,
                quads: [quad],
                isOn: isHigh,
                evidence: hit.exactText,
                textHeight: line.lineHeight
            )
            nextID += 1
            if isHigh {
                newHighItems.append(item)
            } else {
                newCandidateItems.append(item)
            }
        }

        let recScale: CGSize = if let pic = lastRecognitionPicture, pic.width > 0, pic.height > 0 {
            CGSize(width: size.width / CGFloat(pic.width), height: size.height / CGFloat(pic.height))
        } else {
            CGSize(width: 1, height: 1)
        }

        for visual in extraVisuals {
            let scaled = visual.scaled(by: recScale)
            let checkPool = existingCoveredBoxes + newHighItems.map(\.bounds) + newCandidateItems.map(\.bounds)
            guard !alreadyPresent(scaled.box, in: checkPool) else { continue }
            let isHigh = scaled.confidence == .high
            let item = MaskItem(
                id: nextID,
                group: group(of: scaled),
                origin: isHigh ? .suggestion : .candidate,
                rule: scaled.rule,
                quads: scaled.quads,
                isOn: isHigh,
                evidence: scaled.evidence,
                textHeight: scaled.textHeight,
                isAvatar: scaled.kind == .avatar
            )
            nextID += 1
            if isHigh {
                newHighItems.append(item)
            } else {
                newCandidateItems.append(item)
            }
        }

        if !newHighItems.isEmpty || !newCandidateItems.isEmpty {
            pushUndo()
            items.append(contentsOf: newHighItems)
            items.append(contentsOf: newCandidateItems)
        }

        if applyMagicErase && preferences.style != .conceal {
            setStyle(.conceal)
        }

        let newlyCoveredRects = newHighItems.map(\.bounds)
        lastIntelligenceEngine = report.engine
        if !silentWhenNone || !newlyCoveredRects.isEmpty {
            lastIntelligenceAddedCount = newlyCoveredRects.count
        }
        lastIntelligenceCandidateCount = newCandidateItems.count

        let burstRects = !newlyCoveredRects.isEmpty ? newlyCoveredRects : enabledItems.map(\.bounds)
        if !burstRects.isEmpty {
            emitBurst(rects: burstRects, kind: applyMagicErase ? .erase : .aiScan)
        }

        return newlyCoveredRects.count
    }

    /// Turns a recognition of the preview picture into items in full-size pixels.
    func adopt(_ result: RecognitionResult) {
        var scale = CGSize(width: size.width / max(result.size.width, 1), height: size.height / max(result.size.height, 1))
        if result.size == .zero { scale = CGSize(width: 1, height: 1) }
        let scaledResult = result.scaled(by: scale)
        adoptedScaledTextLines = scaledResult.textLines

        var new: [MaskItem] = []
        for finding in scaledResult.findings {
            let isHigh = finding.confidence == .high
            new.append(MaskItem(
                id: nextID,
                group: group(of: finding),
                origin: isHigh ? .suggestion : .candidate,
                rule: finding.rule,
                quads: finding.quads,
                isOn: isHigh,
                evidence: finding.evidence,
                textHeight: finding.textHeight,
                isAvatar: finding.kind == .avatar
            ))
            nextID += 1
        }
        for line in scaledResult.textLines {
            new.append(MaskItem(
                id: nextID,
                group: .text,
                origin: .textLine,
                rule: nil,
                quads: [line.quad],
                isOn: false,
                evidence: line.text,
                textHeight: line.lineHeight
            ))
            nextID += 1
        }
        items = new
        undoStack = []
        redoStack = []
    }

    private func group(of finding: Finding) -> MaskItem.Group {
        switch finding.kind {
        case .face, .avatar: .face
        case .text: .text
        case .code: .code
        }
    }

    // MARK: - What is covered

    var enabledItems: [MaskItem] { items.filter(\.isOn) }

    var coversText: Bool { enabledItems.contains { $0.isTextRead } }

    var checklist: [MaskItem] { items.filter(\.isListed) }

    var counts: (faces: Int, texts: Int, codes: Int) {
        var faces = 0, texts = 0, codes = 0
        for item in checklist where item.isOn {
            switch item.group {
            case .face: faces += 1
            case .text: texts += 1
            case .code: codes += 1
            }
        }
        return (faces, texts, codes)
    }

    var coversAllText: Bool {
        let lines = items.filter { $0.origin == .textLine }
        return !lines.isEmpty && lines.allSatisfy(\.isOn)
    }

    /// Suggested items belonging to a given category (`face`, `text` suggestions, or `code`).
    func suggestionItems(in group: MaskItem.Group) -> [MaskItem] {
        items.filter { $0.origin == .suggestion && $0.group == group }
    }

    /// Whether every suggested item in `group` is currently covered.
    func isGroupCovered(_ group: MaskItem.Group) -> Bool {
        let matched = suggestionItems(in: group)
        return !matched.isEmpty && matched.allSatisfy(\.isOn)
    }

    /// Batch toggles all auto-detected items in a category (`face`, sensitive `text`, or `code`).
    func setGroupCovered(_ group: MaskItem.Group, _ on: Bool) {
        let changedIndices = items.indices.filter {
            items[$0].origin == .suggestion && items[$0].group == group && items[$0].isOn != on
        }
        guard !changedIndices.isEmpty else { return }
        pushUndo()
        var rects: [CGRect] = []
        for index in changedIndices {
            items[index].isOn = on
            rects.append(items[index].bounds)
        }
        emitBurst(rects: rects, kind: on ? activeCoverBurstKind : .uncover)
    }

    // MARK: - Edits (each one undoable)

    func setOn(_ id: Int, _ on: Bool) {
        guard let index = items.firstIndex(where: { $0.id == id }), items[index].isOn != on else { return }
        pushUndo()
        items[index].isOn = on
        emitBurst(rects: [items[index].bounds], kind: on ? activeCoverBurstKind : .uncover)
    }

    func toggle(_ id: Int) {
        guard let item = items.first(where: { $0.id == id }) else { return }
        setOn(id, !item.isOn)
    }

    func remove(_ id: Int) {
        guard let removed = items.first(where: { $0.id == id }) else { return }
        pushUndo()
        items.removeAll { $0.id == id }
        if selectedManualID == id { selectedManualID = nil }
        emitBurst(rects: [removed.bounds], kind: .uncover)
    }

    /// Adds a box drawn by hand. `rect` is in full-size upright pixels.
    func addManualBox(_ rect: CGRect) {
        guard rect.width >= 4, rect.height >= 4 else { return }
        pushUndo()
        items.append(MaskItem(id: nextID, group: .text, origin: .manual, rule: nil,
                              quads: [[CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
                                      CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY)]],
                              isOn: true, evidence: ""))
        nextID += 1
        emitBurst(rects: [rect], kind: activeCoverBurstKind)
    }

    /// Moves a hand-drawn box by `(dx, dy)` in full-size upright pixels, clamped within the image bounds.
    func moveManualBox(_ id: Int, by delta: CGSize) {
        guard let index = items.firstIndex(where: { $0.id == id && $0.origin == .manual }) else { return }
        let bounds = items[index].bounds
        let clampedDX = min(max(delta.width, -bounds.minX), size.width - bounds.maxX)
        let clampedDY = min(max(delta.height, -bounds.minY), size.height - bounds.maxY)
        guard abs(clampedDX) >= 1 || abs(clampedDY) >= 1 else { return }
        pushUndo()
        items[index].quads = items[index].quads.map { quad in
            quad.map { CGPoint(x: $0.x + clampedDX, y: $0.y + clampedDY) }
        }
    }

    func setAllText(_ on: Bool) {
        let changedIndices = items.indices.filter { items[$0].origin == .textLine && items[$0].isOn != on }
        guard !changedIndices.isEmpty else { return }
        pushUndo()
        var rects: [CGRect] = []
        for index in changedIndices {
            items[index].isOn = on
            rects.append(items[index].bounds)
        }
        emitBurst(rects: rects, kind: on ? activeCoverBurstKind : .uncover)
    }

    func setStyle(_ style: MaskStyle) {
        guard preferences.style != style else { return }
        preferences.style = style
        preferences.save(to: defaults)
        onStyleChanged?(style)
        let rects = enabledItems.map(\.bounds)
        if !rects.isEmpty {
            emitBurst(rects: rects, kind: style == .conceal ? .erase : .styleMorph)
        }
    }

    func setSolidColor(_ preset: SolidColorPreset) {
        guard preferences.solidColor != preset || preferences.customSolidColor != nil else { return }
        preferences.solidColor = preset
        preferences.customSolidColor = nil
        preferences.save(to: defaults)
        emitStyleMorphIfActive()
    }

    func setCustomSolidColor(_ color: CustomColorRGB) {
        guard preferences.customSolidColor != color else { return }
        preferences.customSolidColor = color
        preferences.save(to: defaults)
        emitStyleMorphIfActive()
    }

    func setMosaicTint(_ tint: MosaicTint) {
        guard preferences.mosaicTint != tint else { return }
        preferences.mosaicTint = tint
        preferences.save(to: defaults)
        emitStyleMorphIfActive()
    }

    func setEmoji(_ emoji: String) {
        let cleaned = emoji.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        let singleEmoji = String(cleaned.prefix(1))
        var recents = preferences.recentEmojis.filter { $0 != singleEmoji }
        recents.insert(singleEmoji, at: 0)
        if recents.count > 12 { recents = Array(recents.prefix(12)) }
        let changed = preferences.emoji != singleEmoji || preferences.recentEmojis != recents
        guard changed else { return }
        preferences.emoji = singleEmoji
        preferences.recentEmojis = recents
        preferences.save(to: defaults)
        emitStyleMorphIfActive()
    }

    func setStrength(_ strength: MaskStrength) {
        guard preferences.strength != strength else { return }
        preferences.strength = strength
        preferences.save(to: defaults)
        emitStyleMorphIfActive()
    }

    func setExportFormat(_ format: ExportFormat) {
        guard preferences.exportFormat != format else { return }
        preferences.exportFormat = format
        preferences.save(to: defaults)
    }

    func setExportQuality(_ quality: Double) {
        let clamped = min(max(quality, 0.50), 1.0)
        guard abs(preferences.exportQuality - clamped) > 0.001 else { return }
        preferences.exportQuality = clamped
        preferences.save(to: defaults)
    }

    func setAutoAppleIntelligence(_ on: Bool) {
        guard preferences.autoAppleIntelligence != on else { return }
        preferences.autoAppleIntelligence = on
        preferences.save(to: defaults)
    }

    private var activeCoverBurstKind: MagicBurstEvent.Kind {
        preferences.style == .conceal ? .erase : .cover
    }

    private func emitStyleMorphIfActive() {
        let rects = enabledItems.map(\.bounds)
        if !rects.isEmpty {
            emitBurst(rects: rects, kind: .styleMorph)
        }
    }

    private func emitBurst(rects: [CGRect], kind: MagicBurstEvent.Kind) {
        guard !rects.isEmpty else { return }
        magicBurst = MagicBurstEvent(rects: rects, kind: kind)
    }

    /// Medium-confidence suspected privacy items currently awaiting user confirmation on canvas.
    var uncoveredCandidates: [MaskItem] {
        items.filter { $0.origin == .candidate && !$0.isOn }
    }

    /// One-tap undoable action to cover every medium-confidence candidate item on the canvas.
    func coverAllCandidates() {
        let changedIndices = items.indices.filter { items[$0].origin == .candidate && !items[$0].isOn }
        guard !changedIndices.isEmpty else { return }
        pushUndo()
        var rects: [CGRect] = []
        for index in changedIndices {
            items[index].isOn = true
            rects.append(items[index].bounds)
        }
        emitBurst(rects: rects, kind: activeCoverBurstKind)
    }

    /// Finds an uncovered item hit by a tap in upright full-size pixels.
    func uncoveredItem(at point: CGPoint, minimumSide: CGFloat, smallTargetPad: CGFloat) -> MaskItem? {
        if let candidate = items.first(where: {
            $0.origin == .candidate && !$0.isOn && hits($0, at: point, minimumSide: minimumSide, smallTargetPad: smallTargetPad)
        }) {
            return candidate
        }
        return items.first { item in
            guard !item.isOn else { return false }
            return hits(item, at: point, minimumSide: minimumSide, smallTargetPad: smallTargetPad)
        }
    }

    /// Finds the topmost item (preferring hand-drawn boxes, then covered suggestions, then dashed
    /// candidates, then uncovered suggestions/text lines) at `point` in upright full-size pixels.
    func hitItem(at point: CGPoint, minimumSide: CGFloat, smallTargetPad: CGFloat) -> MaskItem? {
        if let manual = items.reversed().first(where: {
            $0.origin == .manual && $0.isOn && hits($0, at: point, minimumSide: minimumSide, smallTargetPad: smallTargetPad)
        }) {
            return manual
        }
        if let active = items.reversed().first(where: {
            $0.isOn && hits($0, at: point, minimumSide: minimumSide, smallTargetPad: smallTargetPad)
        }) {
            return active
        }
        return uncoveredItem(at: point, minimumSide: minimumSide, smallTargetPad: smallTargetPad)
    }

    private func hits(_ item: MaskItem, at point: CGPoint, minimumSide: CGFloat, smallTargetPad: CGFloat) -> Bool {
        item.quads.contains { quad in
            var rect = Geometry.bounds(of: quad)
            if rect.width < minimumSide || rect.height < minimumSide {
                rect = rect.insetBy(dx: -smallTargetPad, dy: -smallTargetPad)
            }
            return rect.contains(point)
        }
    }

    func setStripMetadata(_ on: Bool) {
        guard preferences.stripMetadata != on else { return }
        preferences.stripMetadata = on
        preferences.save(to: defaults)
    }

    func requestLocate(_ id: Int) { locateRequest = id }

    // MARK: - Undo / redo

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    private func pushUndo() {
        undoStack.append(items)
        if undoStack.count > 50 { undoStack.removeFirst() }
        redoStack = []
    }

    func undo() {
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(items)
        items = previous
        if let selected = selectedManualID, !items.contains(where: { $0.id == selected }) {
            selectedManualID = nil
        }
    }

    func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(items)
        items = next
    }

    // MARK: - Export (2-Stage Cached Full-Res Base + Multi-Format / Multi-Slice / Quick Export)

    private struct FullResBaseCacheKey: Equatable {
        let itemIDs: [Int]
        let quadsHash: Int
        let style: MaskStyle
        let solidColor: SolidColorPreset
        let customSolidColor: CustomColorRGB?
        let mosaicTint: MosaicTint
        let emoji: String
        let strength: MaskStrength
        let tiledWatermark: WatermarkOptions?
    }

    @ObservationIgnored private var cachedFullResKey: FullResBaseCacheKey?
    @ObservationIgnored private var cachedFullResBase: CGImage?

    private var currentFullResCacheKey: FullResBaseCacheKey {
        var hasher = Hasher()
        for item in enabledItems {
            hasher.combine(item.id)
            for q in item.quads {
                for p in q {
                    hasher.combine(Int(p.x.rounded()))
                    hasher.combine(Int(p.y.rounded()))
                }
            }
        }
        let tiledWM = (watermark.isActive && watermark.placement == .tiled) ? watermark : nil
        return FullResBaseCacheKey(
            itemIDs: enabledItems.map(\.id),
            quadsHash: hasher.finalize(),
            style: preferences.style,
            solidColor: preferences.solidColor,
            customSolidColor: preferences.customSolidColor,
            mosaicTint: preferences.mosaicTint,
            emoji: preferences.emoji,
            strength: preferences.strength,
            tiledWatermark: tiledWM
        )
    }

    func resolvedExportUTType(formatOverride: ExportFormat? = nil, frameOverride: DeviceFrameOptions? = nil) -> UTType {
        let fmt = formatOverride ?? preferences.exportFormat
        let frm = frameOverride ?? deviceFrame
        let raw = fmt.utType(original: picture.fileType)
        if frm.needsPNG && raw != .pdf {
            return .png
        }
        return raw
    }

    /// Computes or reuses the full-resolution Stage A redacted image.
    private func fullResolutionRedactedBase() async throws -> CGImage {
        let key = currentFullResCacheKey
        if cachedFullResKey == key, let cached = cachedFullResBase {
            return cached
        }
        let picture = self.picture
        let findings = enabledItems.flatMap(\.findings)
        let appearance = maskAppearance
        let base = try await Task.detached(priority: .userInitiated) {
            let upright = try picture.uprightImage()
            return MaskRenderer.renderRedactedBase(upright, findings: findings, appearance: appearance)
        }.value
        cachedFullResKey = key
        cachedFullResBase = base
        return base
    }

    /// Exports one or multiple encoded payloads (single image, multi-slice social carousel, or single/multi-page PDF).
    func exportPayloads() async throws -> [(data: Data, fileType: UTType)] {
        let base = try await fullResolutionRedactedBase()
        let sliceOpts = sliceOptions
        let protected = sliceProtectedRects
        let frameOpts = deviceFrame
        let wm = watermark
        let aspect = exportAspectRatio
        let fit = exportAspectFit
        let backdrop = exportAspectBackdrop
        let targetType = resolvedExportUTType()
        let quality = preferences.exportQuality
        let stripMeta = preferences.stripMetadata
        let sourceRef = picture.source

        return try await Task.detached(priority: .userInitiated) {
            if sliceOpts.isEnabled {
                let sliceImages = LongImageSlicer.renderSlices(
                    redactedBase: base,
                    sliceOptions: sliceOpts,
                    protectedRects: protected,
                    deviceFrame: frameOpts,
                    watermark: wm
                )
                if targetType == .pdf {
                    let pdf = try MaskRenderer.encodePDF(pages: sliceImages, quality: quality)
                    return [(pdf, .pdf)]
                }
                let sliceType: UTType = (frameOpts.needsPNG && !sliceOpts.framesEachSlice) ? .png : targetType
                return try sliceImages.map { img in
                    let data = try MaskRenderer.encodeCGImage(
                        img,
                        targetType: sliceType,
                        quality: quality,
                        metadataSource: nil,
                        stripMetadata: true
                    )
                    return (data, sliceType)
                }
            } else {
                let finalImage = MaskRenderer.applyStudioAndAspect(
                    base,
                    watermark: wm,
                    deviceFrame: frameOpts,
                    exportAspectRatio: aspect,
                    exportAspectFit: fit,
                    exportAspectBackdrop: backdrop
                )
                let data = try MaskRenderer.encodeCGImage(
                    finalImage,
                    targetType: targetType,
                    quality: quality,
                    metadataSource: sourceRef,
                    stripMetadata: stripMeta
                )
                return [(data, targetType)]
            }
        }.value
    }

    /// Primary single-file export entry point (returns multi-page PDF if slicing + PDF is active, or first/single image).
    func exportData() async throws -> Data {
        let payloads = try await exportPayloads()
        guard let first = payloads.first else { throw MaskRenderer.Failure.cannotEncode }
        return first.data
    }

    /// Instant 1-tap export from `EditorScreen` long-press menu without entering `ExportScreen`.
    func quickExport(smartFrame: Bool = false, preferPNGForPasteboard: Bool = false) async throws -> (data: Data, fileType: UTType) {
        let base = try await fullResolutionRedactedBase()
        var frameOpts = smartFrame
            ? DeviceFrameOptions(frameMode: .smart, showsBackground: true, backdropKind: .adaptiveColor)
            : .none
        if !smartFrame {
            frameOpts = deviceFrame
        }
        let targetType: UTType = preferPNGForPasteboard ? .png : resolvedExportUTType(frameOverride: frameOpts)
        let wm = watermark
        let quality = preferences.exportQuality
        let stripMeta = preferences.stripMetadata
        let sourceRef = picture.source

        return try await Task.detached(priority: .userInitiated) {
            let rendered = MaskRenderer.applyStudioAndAspect(
                base,
                watermark: wm,
                deviceFrame: frameOpts,
                exportAspectRatio: .original
            )
            let data = try MaskRenderer.encodeCGImage(
                rendered,
                targetType: targetType,
                quality: quality,
                metadataSource: sourceRef,
                stripMetadata: stripMeta
            )
            return (data, targetType)
        }.value
    }
}

extension CGImage {
    /// A blank 1×1 picture, for a source whose preview could not be decoded.
    static var blank: CGImage { CGImage.rgbaContext(width: 1, height: 1)!.makeImage()! }
}
