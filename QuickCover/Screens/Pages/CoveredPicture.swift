import SwiftUI

/// Live preview of the flattened export output with:
/// - **Two-Stage Caching**: Stage A (redacted base) is cached independently of Stage B (frame, backdrop,
///   aspect ratio, shadow, and slicing), keeping slider adjustments at 60fps.
/// - **Multi-Slice Carousel**: Automatically switches into a paged horizontal preview when `sliceOptions.isEnabled`
///   produces 2+ pages so users can inspect every cut seam before saving.
/// - **100% Zoom & Scroll Inspector**: Tapping the loupe badge opens a full-screen pinch-zoom & pan viewer
///   ideal for verifying tall long screenshots, status bar cleanup, and bezel details.
struct CoveredPicture: View {
    let editor: EditorModel
    let size: CGSize
    var onRendered: ((CGImage) -> Void)? = nil
    var onSlicesRendered: (([CGImage]) -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme
    @State private var cachedStageAKey: StageACacheKey?
    @State private var cachedRedactedBase: CGImage?
    @State private var cachedBaseSourcePreview: CGImage?
    @State private var cachedBaseScale: CGSize = CGSize(width: 1, height: 1)

    @State private var image: CGImage?
    @State private var slices: [CGImage] = []
    @State private var activeSlicePage: Int = 0
    @State private var showsOriginal = false
    @State private var showsZoomInspector = false
    @State private var holdFeedbackCount = 0

    private var showsTransparentCheckerboard: Bool {
        editor.deviceFrame.needsPNG && !showsOriginal && (!editor.sliceOptions.isEnabled || !editor.sliceOptions.framesEachSlice)
    }

    private var isMultiSlicePreview: Bool {
        editor.sliceOptions.isEnabled && slices.count > 1 && !showsOriginal
    }

    var body: some View {
        if isMultiSlicePreview {
            multiSliceCarouselView
                .task(id: stageBKey) { await renderPreview() }
        } else {
            singleStageView
                .task(id: stageBKey) { await renderPreview() }
                .fullScreenCover(isPresented: $showsZoomInspector) {
                    PreviewZoomInspectorSheet(
                        renderedImage: image ?? editor.preview,
                        originalImage: cachedBaseSourcePreview ?? editor.preview
                    )
                }
        }
    }

    // MARK: - Single Composite Preview

    private var singleStageView: some View {
        let shape = ConcentricRectangle(corners: .concentric(minimum: 16), isUniform: true)
        return ZStack(alignment: .top) {
            if showsTransparentCheckerboard {
                TransparentCheckerboard()
                    .frame(width: size.width, height: size.height)
            }

            Image(decorative: (showsOriginal ? (cachedBaseSourcePreview ?? editor.preview) : (image ?? editor.preview)), scale: 1)
                .resizable()
                .scaledToFit()
                .frame(width: size.width, height: size.height)

            if showsOriginal {
                Text("4.8.6")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .glassEffect(.regular, in: .capsule)
                    .padding(.top, 10)
                    .transition(.opacity.combined(with: .scale(scale: 0.92)))
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if !showsOriginal {
                HStack(spacing: 6) {
                    Button {
                        showsZoomInspector = true
                    } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 26, height: 26)
                            .background(Color.black.opacity(0.48), in: Circle())
                            .overlay(Circle().stroke(Color.white.opacity(0.20), lineWidth: 0.5))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("export.zoomInspect")

                    Image(systemName: "eye")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 26, height: 26)
                        .background(Color.black.opacity(0.42), in: Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.18), lineWidth: 0.5))
                        .accessibilityHidden(true)
                }
                .padding(8)
                .transition(.opacity)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(shape)
        .overlay(
            shape.stroke(
                colorScheme == .dark ? Color.white.opacity(0.12) : Color.black.opacity(0.08),
                lineWidth: 0.5
            )
        )
        .shadow(
            color: .black.opacity(colorScheme == .dark ? 0.35 : 0.14),
            radius: 20,
            y: 8
        )
        .contentShape(.rect)
        .onLongPressGesture(minimumDuration: 0.18, maximumDistance: 24, perform: {}, onPressingChanged: { pressing in
            withAnimation(.easeInOut(duration: 0.14)) {
                showsOriginal = pressing
            }
            if pressing {
                holdFeedbackCount += 1
            }
        })
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.6), trigger: holdFeedbackCount)
        .animation(.easeInOut(duration: 0.18), value: image != nil)
        .animation(.snappy(duration: 0.22), value: editor.deviceFrame)
        .animation(.snappy(duration: 0.24), value: editor.exportAspectRatio)
    }

    // MARK: - Multi-Slice Horizontal Carousel Preview

    private var multiSliceCarouselView: some View {
        let cardShape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return VStack(spacing: 6) {
            TabView(selection: $activeSlicePage) {
                ForEach(Array(slices.enumerated()), id: \.offset) { idx, sliceImg in
                    let aspect = CGFloat(sliceImg.width) / max(CGFloat(sliceImg.height), 1)
                    let fitted = PictureFit.size(
                        aspect: aspect,
                        maxWidth: max(80, size.width - 28),
                        maxHeight: max(90, size.height - 26)
                    )
                    ZStack {
                        if showsTransparentCheckerboard {
                            TransparentCheckerboard()
                                .frame(width: fitted.width, height: fitted.height)
                        }
                        Image(decorative: sliceImg, scale: 1)
                            .resizable()
                            .scaledToFit()
                            .frame(width: fitted.width, height: fitted.height)
                    }
                    .clipShape(cardShape)
                    .overlay(cardShape.stroke(Color.primary.opacity(0.10), lineWidth: 0.5))
                    .shadow(color: .black.opacity(colorScheme == .dark ? 0.32 : 0.12), radius: 14, y: 6)
                    .tag(idx)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: max(100, size.height - 22))

            HStack(spacing: 5) {
                ForEach(0..<min(slices.count, 10), id: \.self) { dot in
                    Capsule()
                        .fill(dot == min(activeSlicePage, 9) ? Theme.accent : Theme.secondaryLabel.opacity(0.32))
                        .frame(width: dot == min(activeSlicePage, 9) ? 14 : 5, height: 5)
                }
                Text(verbatim: "\(min(activeSlicePage + 1, slices.count)) / \(slices.count)")
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Theme.secondaryLabel)
                    .padding(.leading, 4)
            }
        }
        .frame(width: size.width, height: size.height)
    }

    // MARK: - Two-Stage Render Pipeline

    private var stageAKey: StageACacheKey {
        let wm = editor.watermark
        let inScreenWM: WatermarkOptions? = (wm.isActive && wm.placement == .tiled) ? wm : nil
        return StageACacheKey(
            editor: ObjectIdentifier(editor),
            items: editor.enabledItems.map(\.id),
            style: editor.preferences.style,
            solidColor: editor.preferences.solidColor,
            customSolidColor: editor.preferences.customSolidColor,
            mosaicTint: editor.preferences.mosaicTint,
            emoji: editor.preferences.emoji,
            strength: editor.preferences.strength,
            tiledWatermark: inScreenWM
        )
    }

    private var stageBKey: StageBRenderKey {
        StageBRenderKey(
            stageA: stageAKey,
            postWatermark: (editor.watermark.isActive && editor.watermark.placement != .tiled) ? editor.watermark : nil,
            deviceFrame: editor.deviceFrame,
            exportAspectRatio: editor.exportAspectRatio,
            exportAspectFit: editor.exportAspectFit,
            exportAspectBackdrop: editor.exportAspectBackdrop,
            sliceOptions: editor.sliceOptions
        )
    }

    @MainActor
    private func renderPreview() async {
        let currentStageA = stageAKey
        let baseImage: CGImage
        let scaleFromFull: CGSize

        if cachedStageAKey == currentStageA, let existingBase = cachedRedactedBase {
            baseImage = existingBase
            scaleFromFull = cachedBaseScale
        } else {
            let isLong = editor.isLongImage
            let picture = editor.picture
            let defaultPreview = editor.preview
            let fullSize = editor.size
            let rawItems = editor.enabledItems
            let appearance = editor.maskAppearance

            let computed = await Task.detached(priority: .userInitiated) { () -> (CGImage, CGImage, CGSize) in
                let sourceImg: CGImage = if isLong, let crisp = picture.recognitionImage(maxShortSide: 1080, maxLongSide: 5200) {
                    crisp
                } else {
                    defaultPreview
                }
                let shrink = CGSize(
                    width: sourceImg.width > 0 ? fullSize.width / CGFloat(sourceImg.width) : 1,
                    height: sourceImg.height > 0 ? fullSize.height / CGFloat(sourceImg.height) : 1
                )
                let toPreview = CGSize(width: 1 / max(shrink.width, 0.001), height: 1 / max(shrink.height, 0.001))
                let findings = rawItems.flatMap(\.findings).map { $0.scaled(by: toPreview) }
                let cut = MaskRenderer.onShrunkPicture(shrink: shrink)
                let base = MaskRenderer.renderRedactedBase(
                    sourceImg,
                    findings: findings,
                    appearance: appearance,
                    blurGrain: cut.blurGrain,
                    floor: cut.floor
                )
                return (base, sourceImg, toPreview)
            }.value

            guard !Task.isCancelled else { return }
            cachedStageAKey = currentStageA
            cachedRedactedBase = computed.0
            cachedBaseSourcePreview = computed.1
            cachedBaseScale = computed.2
            baseImage = computed.0
            scaleFromFull = computed.2
        }

        let wm = editor.watermark
        let deviceFrame = editor.deviceFrame
        let exportAspectRatio = editor.exportAspectRatio
        let exportAspectFit = editor.exportAspectFit
        let exportAspectBackdrop = editor.exportAspectBackdrop
        let sliceOpts = editor.sliceOptions
        let fullProtected = editor.sliceProtectedRects

        let result = await Task.detached(priority: .userInitiated) { () -> (CGImage, [CGImage]) in
            if sliceOpts.isEnabled {
                let scaledProtected = fullProtected.map { r in
                    CGRect(
                        x: r.minX * scaleFromFull.width,
                        y: r.minY * scaleFromFull.height,
                        width: r.width * scaleFromFull.width,
                        height: r.height * scaleFromFull.height
                    )
                }
                let renderedSlices = LongImageSlicer.renderSlices(
                    redactedBase: baseImage,
                    sliceOptions: sliceOpts,
                    protectedRects: scaledProtected,
                    deviceFrame: deviceFrame,
                    watermark: wm
                )
                let primary = renderedSlices.first ?? baseImage
                return (primary, renderedSlices)
            } else {
                let single = MaskRenderer.applyStudioAndAspect(
                    baseImage,
                    watermark: wm,
                    deviceFrame: deviceFrame,
                    exportAspectRatio: exportAspectRatio,
                    exportAspectFit: exportAspectFit,
                    exportAspectBackdrop: exportAspectBackdrop
                )
                return (single, [])
            }
        }.value

        guard !Task.isCancelled else { return }
        image = result.0
        slices = result.1
        if activeSlicePage >= max(1, result.1.count) {
            activeSlicePage = 0
        }
        onRendered?(result.0)
        onSlicesRendered?(result.1)
    }
}

// MARK: - Full-Screen Interactive Zoom & Long-Screenshot Scroll Inspector

private struct PreviewZoomInspectorSheet: View {
    let renderedImage: CGImage
    let originalImage: CGImage

    @Environment(\.dismiss) private var dismiss
    @State private var showsOriginal = false
    @State private var zoomScale: CGFloat = 1.0
    @State private var lastZoomScale: CGFloat = 1.0

    private var activeCG: CGImage {
        showsOriginal ? originalImage : renderedImage
    }

    private var isTallScrollable: Bool {
        guard activeCG.width > 0 else { return false }
        return CGFloat(activeCG.height) / CGFloat(activeCG.width) > 1.85
    }

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                ZStack {
                    Color.black.ignoresSafeArea()

                    ScrollView([.horizontal, .vertical], showsIndicators: true) {
                        let aspect = CGFloat(activeCG.width) / max(CGFloat(activeCG.height), 1)
                        let baseW: CGFloat = isTallScrollable
                            ? max(200, geo.size.width - 24)
                            : PictureFit.size(aspect: aspect, maxWidth: geo.size.width - 20, maxHeight: geo.size.height - 20).width
                        let baseH = max(100, baseW / max(aspect, 0.01))

                        Image(decorative: activeCG, scale: 1)
                            .resizable()
                            .interpolation(.high)
                            .frame(width: baseW * zoomScale, height: baseH * zoomScale)
                            .padding(12)
                            .frame(
                                minWidth: geo.size.width,
                                minHeight: geo.size.height
                            )
                    }
                    .gesture(
                        MagnifyGesture()
                            .onChanged { val in
                                zoomScale = min(max(lastZoomScale * val.magnification, 1.0), 4.5)
                            }
                            .onEnded { _ in
                                lastZoomScale = zoomScale
                            }
                    )
                    .onTapGesture(count: 2) {
                        withAnimation(.snappy(duration: 0.24)) {
                            if zoomScale > 1.05 {
                                zoomScale = 1.0
                                lastZoomScale = 1.0
                            } else {
                                zoomScale = 2.2
                                lastZoomScale = 2.2
                            }
                        }
                    }
                }
            }
            .navigationTitle("export.zoomTitle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showsOriginal.toggle()
                    } label: {
                        Label(
                            showsOriginal ? "4.8.6" : "export.compareOriginal",
                            systemImage: showsOriginal ? "eye.slash.fill" : "eye.fill"
                        )
                    }
                    .tint(showsOriginal ? .orange : .white)
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button("frame.done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .tint(.white)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

private struct TransparentCheckerboard: View {
    var body: some View {
        Canvas { ctx, size in
            let cell: CGFloat = 10
            let rows = Int(ceil(size.height / cell))
            let cols = Int(ceil(size.width / cell))
            let light = Color(white: 0.90)
            let dark = Color(white: 0.80)
            for r in 0..<rows {
                for c in 0..<cols {
                    let rect = CGRect(x: CGFloat(c) * cell, y: CGFloat(r) * cell, width: cell, height: cell)
                    ctx.fill(Path(rect), with: .color((r + c).isMultiple(of: 2) ? light : dark))
                }
            }
        }
    }
}

private struct StageACacheKey: Equatable {
    let editor: ObjectIdentifier
    let items: [Int]
    let style: MaskStyle
    let solidColor: SolidColorPreset
    let customSolidColor: CustomColorRGB?
    let mosaicTint: MosaicTint
    let emoji: String
    let strength: MaskStrength
    let tiledWatermark: WatermarkOptions?
}

private struct StageBRenderKey: Equatable {
    let stageA: StageACacheKey
    let postWatermark: WatermarkOptions?
    let deviceFrame: DeviceFrameOptions
    let exportAspectRatio: ExportAspectRatio
    let exportAspectFit: ExportAspectFitMode
    let exportAspectBackdrop: ExportAspectBackdrop
    let sliceOptions: SliceOptions
}
