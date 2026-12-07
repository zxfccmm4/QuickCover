import SwiftUI
import UniformTypeIdentifiers

/// Refactored 4-Tab Creative Export & Mockup Studio:
/// - **Live Cached Preview Stage**: 60fps Stage B updates, 100% pinch-zoom & scroll loupe inspector,
///   and interactive horizontal carousel when Long-Image Smart Slicing is enabled.
/// - **Unified 4-Tab Studio Dock**:
///   1. `套壳`: None / Smart Auto-Match / Glass Card / Window Chrome / Real Apple Hardware + `9:41` Clean Status Bar.
///   2. `背景与画幅`: Unified social/App Store aspect ratios + Adaptive Color Mesh / True Gaussian Blur / Gradient / Solid / Photo backdrops + Layout & Dual-Layer Optical Shadow.
///   3. `切片与水印`: OCR-aware Long Screenshot Carousel Slicing + Anti-theft / Leica-style Signature Watermark.
///   4. `格式与隐私`: `PNG / JPEG / HEIC / PDF` + Lossy Quality & Resolution Scale + EXIF Metadata Stripping.
/// - **Complete Last-Mile Bar**: Primary Save to Photos + 1-Tap Copy to Pasteboard + Share + Post-Save Original Screenshot Cleanup.
struct ExportScreen: View {
    enum StudioTab: String, CaseIterable, Identifiable {
        case frame
        case backdrop
        case slice
        case export

        var id: String { rawValue }

        var titleKey: String {
            switch self {
            case .frame: "export.tab.frame"
            case .backdrop: "export.tab.backdropAndRatio"
            case .slice: "export.tab.sliceAndWatermark"
            case .export: "export.tab.formatAndPrivacy"
            }
        }

        var systemImage: String {
            switch self {
            case .frame: "iphone.and.arrow.forward.inward"
            case .backdrop: "paintpalette"
            case .slice: "rectangle.split.1x2"
            case .export: "doc.badge.gearshape"
            }
        }
    }

    @Environment(ShellModel.self) private var shell
    @Environment(EditorModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var tabNamespace

    private struct SharePayload: Identifiable {
        let id = UUID()
        let urls: [URL]
    }

    @State private var studioTab: StudioTab = .frame
    @State private var toastText: String?
    @State private var toastShown = false
    @State private var toastTask: Task<Void, Never>?
    @State private var saveFailed = false
    @State private var isSaving = false
    @State private var isCopying = false
    @State private var isSharing = false
    @State private var sharePayload: SharePayload?
    @State private var renderedPreview: CGImage?
    @State private var renderedSlices: [CGImage] = []
    @State private var estimatedBytesText: String = ""
    @State private var showsWatermarkSheet = false

    @State private var showsDeleteOriginalPrompt = false
    @State private var originalDeleted = false
    @State private var isDeletingOriginal = false

    @State private var successFeedbackCount = 0
    @State private var errorFeedbackCount = 0
    @State private var selectionFeedbackCount = 0

    private var facts: ExportFacts {
        ExportFacts(
            style: model.preferences.style,
            stripMetadata: model.preferences.stripMetadata,
            blurPickedThisTime: shell.stylePickedThisTime == .blur,
            coversText: model.coversText
        )
    }

    private var stripMetadata: Binding<Bool> {
        Binding(get: { model.preferences.stripMetadata }, set: { model.setStripMetadata($0) })
    }

    private var exportFormat: Binding<ExportFormat> {
        Binding(get: { model.preferences.exportFormat }, set: {
            model.setExportFormat($0)
            selectionFeedbackCount += 1
        })
    }

    private var shareItem: CoveredImageExport {
        CoveredImageExport(
            picture: model.picture,
            findings: model.enabledItems.flatMap(\.findings),
            options: model.exportOptions
        )
    }

    private var resolvedTargetUTType: UTType {
        model.resolvedExportUTType()
    }

    private var isPDFExport: Bool {
        resolvedTargetUTType == .pdf
    }

    private var resolvedFormatBadge: String {
        if resolvedTargetUTType == .pdf { return "PDF" }
        if resolvedTargetUTType == .png { return "PNG" }
        if resolvedTargetUTType == .heic { return "HEIC" }
        if resolvedTargetUTType == .jpeg { return "JPEG" }
        return resolvedTargetUTType.preferredFilenameExtension?.uppercased() ?? "IMAGE"
    }

    private var previewAspect: CGFloat {
        Self.aspect(of: renderedPreview ?? model.preview)
    }

    private var outputDimensionText: String {
        let baseStr: String
        if model.sliceOptions.isEnabled && renderedSlices.count > 1 {
            baseStr = "\(L10n.sliceCountBadge(renderedSlices.count)) · \(resolvedFormatBadge)"
        } else if let rendered = renderedPreview {
            // Estimate exact full-res output size from preview-to-full scale
            let approxMul = max(1.0, model.size.width / max(CGFloat(model.preview.width), 1))
            let usesFullScale = !model.deviceFrame.isStudioCanvasActive && model.exportAspectRatio == .original
            let w: Int
            let h: Int
            if usesFullScale {
                let s = model.deviceFrame.outputScale
                w = Int((model.size.width * s).rounded())
                h = Int((model.size.height * s).rounded())
            } else if approxMul > 1.05 && !model.isLongImage {
                w = Int((CGFloat(rendered.width) * min(approxMul, 1.8)).rounded())
                h = Int((CGFloat(rendered.height) * min(approxMul, 1.8)).rounded())
            } else {
                w = rendered.width
                h = rendered.height
            }
            baseStr = "\(w) × \(h) · \(resolvedFormatBadge)"
        } else {
            let scale = model.deviceFrame.outputScale
            let w = Int((model.size.width * scale).rounded())
            let h = Int((model.size.height * scale).rounded())
            baseStr = "\(w) × \(h) · \(resolvedFormatBadge)"
        }
        if !estimatedBytesText.isEmpty {
            return "\(baseStr) · ~\(estimatedBytesText)"
        }
        return baseStr
    }

    private var hasStudioEdits: Bool {
        model.exportAspectRatio != .original
            || model.deviceFrame != .none
            || model.watermark.isEnabled
            || model.sliceOptions.isEnabled
    }

    var body: some View {
        let facts = facts

        GeometryReader { geo in
            let stageHeight = max(225, min(355, geo.size.height * 0.44))

            ZStack(alignment: .top) {
                VStack(spacing: 0) {
                    // 1. Pinned Live Gallery Preview Stage (Zoomable + Carousel Slice Preview)
                    pinnedPreviewStage(width: geo.size.width, height: stageHeight)

                    // 2. Unified 4-Tab Studio Control Dock
                    VStack(spacing: 0) {
                        studioTabStrip
                            .padding(.horizontal, Metrics.pageInset)
                            .padding(.top, 10)
                            .padding(.bottom, 8)

                        ScrollView {
                            VStack(spacing: 12) {
                                switch studioTab {
                                case .frame:
                                    StudioDeviceFramePanel(
                                        onSelectionFeedback: { selectionFeedbackCount += 1 },
                                        onJumpToBackdrop: {
                                            withAnimation(.snappy(duration: 0.22)) {
                                                studioTab = .backdrop
                                            }
                                        }
                                    )
                                case .backdrop:
                                    StudioBackdropPanel {
                                        selectionFeedbackCount += 1
                                    }
                                case .slice:
                                    StudioSliceAndWatermarkPanel(
                                        sliceCount: max(1, renderedSlices.count),
                                        onOpenWatermarkSheet: { showsWatermarkSheet = true },
                                        onSelectionFeedback: { selectionFeedbackCount += 1 }
                                    )
                                case .export:
                                    exportSettingsInspectorContent(facts: facts)
                                }
                            }
                            .padding(.horizontal, Metrics.pageInset)
                            .padding(.top, 2)
                            .padding(.bottom, 22)
                        }
                        .scrollBounceBehavior(.basedOnSize)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.page)
                }

                if let toastText {
                    Toast(
                        text: LocalizedStringKey(toastText),
                        isShown: toastShown,
                        fadeIn: ExportToastTiming.fadeIn,
                        fadeOut: ExportToastTiming.fadeOut
                    )
                    .accessibilityHidden(true)
                    .padding(.top, 10)
                }
            }
        }
        .background(Theme.page.ignoresSafeArea())
        .navigationTitle("6.1.1")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if hasStudioEdits {
                    Button {
                        withAnimation(.snappy(duration: 0.24)) {
                            model.exportAspectRatio = .original
                            model.deviceFrame = .none
                            model.watermark.isEnabled = false
                            model.sliceOptions = .off
                        }
                        selectionFeedbackCount += 1
                    } label: {
                        Label("export.resetEdits", systemImage: "arrow.counterclockwise")
                    }
                    .tint(Theme.secondaryLabel)
                }

                NavigationLink {
                    AboutScreen()
                } label: {
                    Label("about.title", systemImage: "info.circle")
                }
                .accessibilityLabel("about.title")
            }
        }
        .safeAreaBar(edge: .bottom, spacing: 0) {
            bottomActionBar
        }
        .sheet(isPresented: $showsWatermarkSheet) {
            WatermarkSheet()
                .environment(model)
        }
        .sheet(item: $sharePayload) { payload in
            ShareActivitySheet(fileURLs: payload.urls) {
                sharePayload = nil
            }
        }
        .sensoryFeedback(.success, trigger: successFeedbackCount)
        .sensoryFeedback(.error, trigger: errorFeedbackCount)
        .sensoryFeedback(.selection, trigger: selectionFeedbackCount)
        .task(id: byteEstimateTriggerKey) {
            await refreshEstimatedByteCount()
        }
        .onChange(of: saveFailed) { _, failed in
            if failed { AccessibilityNotification.Announcement(L10n.text("6.4.2")).post() }
        }
    }

    // MARK: - Top Pinned Live Preview Stage

    private func pinnedPreviewStage(width: CGFloat, height: CGFloat) -> some View {
        let maxImgH = max(136, height - 52)
        let targetSize: CGSize = if model.sliceOptions.isEnabled && renderedSlices.count > 1 {
            CGSize(width: max(120, width - 24), height: maxImgH)
        } else {
            PictureFit.size(
                aspect: previewAspect,
                maxWidth: max(44, width - 36),
                maxHeight: maxImgH
            )
        }

        return ZStack(alignment: .bottom) {
            LinearGradient(
                colors: [
                    Color(colorScheme == .dark ? .secondarySystemBackground : .systemGroupedBackground),
                    Theme.page.opacity(0.95),
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            CoveredPicture(
                editor: model,
                size: CGSize(
                    width: max(64, min(targetSize.width, width - 24)),
                    height: max(120, min(targetSize.height, maxImgH))
                ),
                onRendered: { rendered in
                    renderedPreview = rendered
                },
                onSlicesRendered: { slices in
                    renderedSlices = slices
                }
            )
            .copyableTransferable([shareItem])
            .padding(.top, 8)
            .padding(.bottom, 34)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            privacySummaryStrip
                .padding(.bottom, 6)
        }
        .frame(height: height)
    }

    // MARK: - Unified 4-Tab Studio Bar

    private var studioTabStrip: some View {
        HStack(spacing: 4) {
            ForEach(StudioTab.allCases) { tab in
                let active = studioTab == tab
                let hasDot = tabHasActiveIndicator(tab)
                Button {
                    withAnimation(.snappy(duration: 0.24)) {
                        studioTab = tab
                    }
                    selectionFeedbackCount += 1
                } label: {
                    VStack(spacing: 3) {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: tab.systemImage)
                                .font(.system(size: 16, weight: active ? .semibold : .medium))
                                .frame(height: 19)
                            if hasDot {
                                Circle()
                                    .fill(active ? .white : Theme.accent)
                                    .frame(width: 5, height: 5)
                                    .offset(x: 6, y: -2)
                            }
                        }
                        Text(LocalizedStringKey(tab.titleKey))
                            .font(.system(size: 11, weight: active ? .semibold : .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                    }
                    .foregroundStyle(active ? .white : Theme.secondaryLabel)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background {
                        if active {
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .fill(Theme.accentButton)
                                .matchedGeometryEffect(id: "exportStudioTabPill", in: tabNamespace)
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(PressStyle(scale: 0.96))
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .fill(Theme.fill.opacity(0.65))
        )
    }

    private func tabHasActiveIndicator(_ tab: StudioTab) -> Bool {
        switch tab {
        case .frame:
            model.deviceFrame.isActive
        case .backdrop:
            model.exportAspectRatio != .original || (model.deviceFrame.isStudioCanvasActive && model.deviceFrame.showsBackground)
        case .slice:
            model.sliceOptions.isEnabled || model.watermark.isActive
        case .export:
            model.preferences.exportFormat != .original || model.deviceFrame.outputScale < 0.99
        }
    }

    // MARK: - Studio Tab 4: Format, Quality, Scale & Privacy Controls

    private func exportSettingsInspectorContent(facts: ExportFacts) -> some View {
        let cardShape = ConcentricRectangle(corners: .concentric(minimum: 18), isUniform: true)
        let supportsQuality = model.preferences.exportFormat.supportsQuality(original: model.picture.fileType) && !model.deviceFrame.needsPNG

        return VStack(spacing: 10) {
            VStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        IconTile(
                            systemImage: "doc.badge.gearshape",
                            ground: Color.blue.opacity(colorScheme == .dark ? 0.22 : 0.12),
                            tint: .blue
                        )
                        Text("export.format")
                            .font(.body)
                            .foregroundStyle(Theme.body)
                        Spacer()
                        if model.deviceFrame.needsPNG && model.preferences.exportFormat != .pdf {
                            Text("PNG · Alpha")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.accent)
                        }
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            ForEach(ExportFormat.allCases) { format in
                                let selected = model.preferences.exportFormat == format
                                Button {
                                    exportFormat.wrappedValue = format
                                } label: {
                                    Text(LocalizedStringKey(format.titleKey))
                                        .font(.caption.weight(selected ? .semibold : .medium))
                                        .foregroundStyle(selected ? .white : Theme.body)
                                        .padding(.horizontal, 13)
                                        .padding(.vertical, 7)
                                        .background(Capsule().fill(selected ? Theme.accentButton : Theme.fill))
                                }
                                .buttonStyle(PressStyle(scale: 0.95))
                            }
                        }
                    }
                }

                if supportsQuality {
                    Divider()

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Label("export.quality", systemImage: "sparkles")
                                .font(.subheadline)
                            Spacer()
                            Text(verbatim: "\(Int((model.preferences.exportQuality * 100).rounded()))%")
                                .font(.footnote.weight(.semibold).monospacedDigit())
                                .foregroundStyle(Theme.secondaryLabel)
                                .contentTransition(.numericText())
                        }
                        Slider(
                            value: Binding(
                                get: { model.preferences.exportQuality },
                                set: { model.setExportQuality($0) }
                            ),
                            in: 0.65...1.00,
                            step: 0.05
                        )
                        .tint(Theme.accent)
                    }
                }

                Divider()

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label("frame.outputScale", systemImage: "aspectratio")
                            .font(.subheadline)
                        Spacer()
                        Text(verbatim: "\(Int((model.deviceFrame.outputScale * 100).rounded()))%")
                            .font(.footnote.weight(.semibold).monospacedDigit())
                            .foregroundStyle(Theme.secondaryLabel)
                            .contentTransition(.numericText())
                    }
                    HStack(spacing: 8) {
                        ForEach([1.0, 0.75, 0.5], id: \.self) { preset in
                            let isCurrent = abs(model.deviceFrame.outputScale - preset) < 0.01
                            Button {
                                model.deviceFrame.outputScale = preset
                                selectionFeedbackCount += 1
                            } label: {
                                Text(verbatim: "\(Int(preset * 100))%")
                                    .font(.caption.weight(isCurrent ? .semibold : .medium))
                                    .foregroundStyle(isCurrent ? .white : Theme.body)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                                    .background(Capsule().fill(isCurrent ? Theme.accentButton : Theme.fill))
                            }
                            .buttonStyle(PressStyle(scale: 0.95))
                        }
                    }
                }

                Divider()

                ExportToggleRow(title: "6.2.1", footnote: facts.footnote, isOn: stripMetadata)
                    .padding(.horizontal, -14)
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 4)
            .background(cardShape.fill(Theme.card))
            .overlay(cardShape.stroke(Theme.cardBorder(for: colorScheme), lineWidth: 0.5))

            if facts.showsCoveredLine {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.footnote.weight(.semibold))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(Theme.accent)
                        .accessibilityHidden(true)
                    Text("6.2.4")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryLabel)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 6)
            }

            if let noticeKey = facts.noticeKey {
                NoticeBar(
                    systemImage: "exclamationmark.triangle.fill",
                    tint: Theme.blurNoticeIcon,
                    ground: Theme.blurNotice,
                    text: noticeKey,
                    stacksWhenTooWide: true
                ) {
                    SmallButton(title: "6.3.2") { switchToSolid() }
                }
            }
        }
    }

    // MARK: - Floating Telemetry & Long-Image Quick Pill

    private var privacySummaryStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                Text(verbatim: outputDimensionText)
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Theme.body)
                    .contentTransition(.numericText())
                    .fixedSize()
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(.ultraThinMaterial, in: Capsule())

                if model.isLongImage && !model.sliceOptions.isEnabled {
                    Button {
                        withAnimation(.snappy(duration: 0.22)) {
                            model.sliceOptions.isEnabled = true
                            studioTab = .slice
                        }
                        selectionFeedbackCount += 1
                    } label: {
                        Label("slice.quickChip", systemImage: "rectangle.split.1x2.fill")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.orange)
                            .fixedSize()
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(.ultraThinMaterial, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }

                if model.deviceFrame.isActive {
                    let badgeLabel: String = switch model.deviceFrame.resolvedTarget(for: model.size) {
                    case .hardware(let hw): hw.displayName
                    case .windowChrome: L10n.text("frame.mode.windowChrome")
                    case .glassCard, .none: L10n.text("frame.mode.glassCard")
                    }
                    Label(badgeLabel, systemImage: model.deviceFrame.frameMode.systemImage)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                        .fixedSize()
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(.ultraThinMaterial, in: Capsule())
                }

                if !model.enabledItems.isEmpty {
                    Label(L10n.coveredCount(model.enabledItems.count), systemImage: "checkmark.shield.fill")
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(Theme.accent)
                        .fixedSize()
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(.ultraThinMaterial, in: Capsule())
                }
            }
            .padding(.horizontal, Metrics.pageInset)
        }
    }

    // MARK: - Complete 3-Action Bottom Bar + Post-Save Original Cleanup

    private var bottomActionBar: some View {
        let isBusyAny = isSaving || isCopying || isSharing
        return GlassEffectContainer(spacing: 10) {
            VStack(spacing: 8) {
                if saveFailed {
                    NoticeBar(
                        systemImage: "exclamationmark.circle.fill",
                        tint: Theme.errorIcon,
                        ground: Theme.fillTwo,
                        text: "6.4.2"
                    ) {
                        TextButton(title: "6.4.3") { save() }
                    }
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                } else if showsDeleteOriginalPrompt && !originalDeleted, let assetID = model.picture.assetLocalIdentifier {
                    HStack(spacing: 10) {
                        Image(systemName: "trash.slash.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.orange)
                        Text("export.deleteOriginalHint")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Theme.body)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Button {
                            deleteOriginal(assetID: assetID)
                        } label: {
                            if isDeletingOriginal {
                                ProgressView().controlSize(.mini)
                            } else {
                                Text("export.deleteOriginalAction")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.red)
                            }
                        }
                        .disabled(isDeletingOriginal)

                        Button {
                            withAnimation(.snappy(duration: 0.2)) {
                                showsDeleteOriginalPrompt = false
                            }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(Theme.secondaryLabel)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Theme.card))
                    .overlay(Capsule().stroke(Theme.cardBorder(for: colorScheme), lineWidth: 0.5))
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                }

                HStack(spacing: 10) {
                    if isPDFExport {
                        PrimaryButton(
                            title: "export.saveOrSharePDF",
                            systemImage: "doc.richtext",
                            isBusy: isSharing
                        ) {
                            share()
                        }
                    } else {
                        PrimaryButton(
                            title: model.sliceOptions.isEnabled && renderedSlices.count > 1 ? "export.saveAllSlices" : "6.1.3",
                            systemImage: "square.and.arrow.down",
                            isBusy: isSaving
                        ) {
                            save()
                        }
                    }

                    // Dedicated 1-Tap Copy Button (Paste directly into WeChat / Slack / Notion / Telegram!)
                    Button {
                        copyToPasteboard()
                    } label: {
                        Group {
                            if isCopying {
                                ProgressView().controlSize(.small)
                            } else {
                                Image(systemName: "doc.on.doc")
                                    .font(.body.weight(.semibold))
                            }
                        }
                        .frame(width: 50, height: 50)
                        .contentShape(.circle)
                        .glassEffect(.regular.interactive(), in: .circle)
                    }
                    .buttonStyle(PressStyle(scale: 0.94))
                    .disabled(isBusyAny)
                    .accessibilityLabel("export.copyButton")

                    if !isPDFExport {
                        Button {
                            share()
                        } label: {
                            Group {
                                if isSharing {
                                    ProgressView().controlSize(.small)
                                } else {
                                    Image(systemName: "square.and.arrow.up")
                                        .font(.body.weight(.semibold))
                                }
                            }
                            .frame(width: 50, height: 50)
                            .contentShape(.circle)
                            .glassEffect(.regular.interactive(), in: .circle)
                        }
                        .buttonStyle(PressStyle(scale: 0.94))
                        .disabled(isBusyAny)
                        .accessibilityLabel("6.1.4")
                    }
                }
            }
            .padding(.horizontal, Metrics.pageInset)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .animation(.snappy(duration: 0.25), value: saveFailed)
        .animation(.snappy(duration: 0.24), value: showsDeleteOriginalPrompt)
    }

    // MARK: - Actions & Byte Telemetry

    private var byteEstimateTriggerKey: String {
        let w = renderedPreview?.width ?? 0
        let h = renderedPreview?.height ?? 0
        let q = Int((model.preferences.exportQuality * 100).rounded())
        return "\(w)x\(h)-\(resolvedFormatBadge)-\(q)-\(renderedSlices.count)-\(model.sliceOptions.isEnabled)"
    }

    @MainActor
    private func refreshEstimatedByteCount() async {
        guard let sample = renderedPreview else {
            estimatedBytesText = ""
            return
        }
        let targetType = resolvedTargetUTType
        let quality = model.preferences.exportQuality
        let sliceCount = model.sliceOptions.isEnabled ? max(1, renderedSlices.count) : 1
        let areaScale: Double = {
            let fullArea = Double(model.size.width * model.size.height) * (model.deviceFrame.outputScale * model.deviceFrame.outputScale)
            let sampleArea = Double(max(1, sample.width * sample.height))
            return max(1.0, min(fullArea / sampleArea, 6.0))
        }()

        let bytes = await Task.detached(priority: .utility) { () -> Int in
            guard let sampleData = try? MaskRenderer.encodeCGImage(sample, targetType: targetType, quality: quality) else {
                return 0
            }
            return Int((Double(sampleData.count) * pow(areaScale, 0.72) * Double(sliceCount)).rounded())
        }.value

        guard !Task.isCancelled else { return }
        estimatedBytesText = ExportActions.formattedByteCount(bytes)
    }

    private func switchToSolid() {
        selectionFeedbackCount += 1
        withAnimation(.snappy(duration: 0.25)) {
            model.setStyle(.solid)
        }
    }

    private func save() {
        guard !isSaving else { return }
        isSaving = true
        Task { @MainActor in
            defer { isSaving = false }
            do {
                let payloads = try await model.exportPayloads()
                let photoPayloads = payloads.filter { $0.fileType != .pdf }.map(\.data)
                try await ExportActions.saveMultipleToPhotos(photoPayloads)
                saveFailed = false
                successFeedbackCount += 1
                showToast(photoPayloads.count > 1 ? "export.toastSavedSlices" : "6.4.1")
                if model.picture.assetLocalIdentifier != nil && !originalDeleted {
                    showsDeleteOriginalPrompt = true
                }
            } catch {
                errorFeedbackCount += 1
                saveFailed = true
            }
        }
    }

    private func copyToPasteboard() {
        guard !isCopying else { return }
        isCopying = true
        Task { @MainActor in
            defer { isCopying = false }
            do {
                let payloads = try await model.exportPayloads()
                let mapped: [(data: Data, fileType: UTType?)] = payloads.map { ($0.data, $0.fileType) }
                ExportActions.copyMultiple(mapped)
                successFeedbackCount += 1
                showToast("6.4.4")
            } catch {
                errorFeedbackCount += 1
            }
        }
    }

    private func share() {
        guard !isSharing else { return }
        isSharing = true
        Task { @MainActor in
            defer { isSharing = false }
            do {
                let payloads = try await model.exportPayloads()
                let mapped: [(data: Data, fileType: UTType?)] = payloads.map { ($0.data, $0.fileType) }
                let urls = try ExportActions.makeShareFileURLs(items: mapped)
                sharePayload = SharePayload(urls: urls)
                selectionFeedbackCount += 1
            } catch {
                errorFeedbackCount += 1
            }
        }
    }

    private func deleteOriginal(assetID: String) {
        guard !isDeletingOriginal else { return }
        isDeletingOriginal = true
        Task { @MainActor in
            defer { isDeletingOriginal = false }
            do {
                let deleted = try await ExportActions.deleteOriginalAsset(localIdentifier: assetID)
                if deleted {
                    originalDeleted = true
                    showsDeleteOriginalPrompt = false
                    successFeedbackCount += 1
                    showToast("export.toastDeletedOriginal")
                }
            } catch {
                // User cancelled native iOS confirmation dialog or permission denied — leave state intact cleanly.
            }
        }
    }

    private func showToast(_ text: String) {
        toastTask?.cancel()
        toastText = text
        toastShown = true
        AccessibilityNotification.Announcement(L10n.text(text)).post()
        toastTask = Task { @MainActor in
            try? await Task.sleep(for: ExportToastTiming.shows)
            guard !Task.isCancelled else { return }
            toastShown = false
            try? await Task.sleep(for: ExportToastTiming.clears)
            guard !Task.isCancelled else { return }
            toastText = nil
        }
    }

    private static func aspect(of image: CGImage) -> CGFloat {
        guard image.height > 0 else { return 1 }
        return CGFloat(image.width) / CGFloat(image.height)
    }
}
