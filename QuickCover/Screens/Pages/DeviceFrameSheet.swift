import PhotosUI
import SwiftUI
import UIKit

// MARK: - Platform Brand Icons for Export Aspect Ratios

/// Authentic vector platform brand badge for each `ExportAspectRatio` preset.
struct PlatformAspectBadgeView: View {
    let preset: ExportAspectRatio
    var size: CGFloat = 30

    var body: some View {
        let radius = size * 0.26
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)

        ZStack {
            switch preset {
            case .xiaohongshu3x4:
                shape.fill(
                    LinearGradient(
                        colors: [Color(red: 1.0, green: 0.14, blue: 0.26), Color(red: 0.93, green: 0.06, blue: 0.20)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                Text(verbatim: "小红书")
                    .font(.system(size: size * 0.275, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.45)
                    .lineLimit(1)
                    .padding(.horizontal, size * 0.08)

            case .douyin9x16:
                shape.fill(Color(red: 0.07, green: 0.07, blue: 0.09))
                Canvas { ctx, s in
                    func notePath(offset: CGSize) -> Path {
                        let w = s.width, h = s.height
                        let ox = offset.width, oy = offset.height
                        var p = Path()
                        p.move(to: CGPoint(x: w * 0.56 + ox, y: h * 0.21 + oy))
                        p.addLine(to: CGPoint(x: w * 0.56 + ox, y: h * 0.62 + oy))
                        p.addArc(
                            center: CGPoint(x: w * 0.42 + ox, y: h * 0.63 + oy),
                            radius: w * 0.14,
                            startAngle: .degrees(0),
                            endAngle: .degrees(265),
                            clockwise: false
                        )
                        p.move(to: CGPoint(x: w * 0.56 + ox, y: h * 0.22 + oy))
                        p.addQuadCurve(
                            to: CGPoint(x: w * 0.76 + ox, y: h * 0.36 + oy),
                            control: CGPoint(x: w * 0.62 + ox, y: h * 0.34 + oy)
                        )
                        return p
                    }
                    let stroke = StrokeStyle(lineWidth: s.width * 0.105, lineCap: .round, lineJoin: .round)
                    ctx.stroke(notePath(offset: CGSize(width: -s.width * 0.045, height: -s.height * 0.035)),
                               with: .color(Color(red: 0.15, green: 0.96, blue: 0.93)), style: stroke)
                    ctx.stroke(notePath(offset: CGSize(width: s.width * 0.045, height: s.height * 0.035)),
                               with: .color(Color(red: 1.0, green: 0.17, blue: 0.33)), style: stroke)
                    ctx.stroke(notePath(offset: .zero), with: .color(.white), style: stroke)
                }

            case .wechatCover:
                shape.fill(
                    LinearGradient(
                        colors: [Color(red: 0.09, green: 0.80, blue: 0.42), Color(red: 0.03, green: 0.68, blue: 0.34)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                Canvas { ctx, s in
                    let w = s.width, h = s.height
                    let backRect = CGRect(x: w * 0.17, y: h * 0.23, width: w * 0.46, height: h * 0.37)
                    ctx.fill(Path(ellipseIn: backRect), with: .color(.white))
                    var backTail = Path()
                    backTail.move(to: CGPoint(x: w * 0.24, y: h * 0.55))
                    backTail.addLine(to: CGPoint(x: w * 0.20, y: h * 0.64))
                    backTail.addLine(to: CGPoint(x: w * 0.34, y: h * 0.58))
                    backTail.closeSubpath()
                    ctx.fill(backTail, with: .color(.white))

                    let frontRect = CGRect(x: w * 0.40, y: h * 0.40, width: w * 0.43, height: h * 0.34)
                    ctx.fill(Path(ellipseIn: frontRect.insetBy(dx: -w * 0.025, dy: -w * 0.025)),
                             with: .color(Color(red: 0.05, green: 0.72, blue: 0.36)))
                    ctx.fill(Path(ellipseIn: frontRect), with: .color(.white))
                    var frontTail = Path()
                    frontTail.move(to: CGPoint(x: w * 0.75, y: h * 0.69))
                    frontTail.addLine(to: CGPoint(x: w * 0.80, y: h * 0.78))
                    frontTail.addLine(to: CGPoint(x: w * 0.67, y: h * 0.73))
                    frontTail.closeSubpath()
                    ctx.fill(frontTail, with: .color(.white))

                    let green = Color(red: 0.04, green: 0.69, blue: 0.34)
                    let eyeR = w * 0.036
                    for cx in [w * 0.33, w * 0.47] {
                        ctx.fill(Path(ellipseIn: CGRect(x: cx - eyeR, y: h * 0.39 - eyeR, width: eyeR * 2, height: eyeR * 2)), with: .color(green))
                    }
                    let fEyeR = w * 0.032
                    for cx in [w * 0.54, w * 0.68] {
                        ctx.fill(Path(ellipseIn: CGRect(x: cx - fEyeR, y: h * 0.55 - fEyeR, width: fEyeR * 2, height: fEyeR * 2)), with: .color(green))
                    }
                }

            case .bilibili16x9:
                shape.fill(
                    LinearGradient(
                        colors: [Color(red: 0.99, green: 0.47, blue: 0.62), Color(red: 0.95, green: 0.35, blue: 0.54)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                Canvas { ctx, s in
                    let w = s.width, h = s.height
                    var ant = Path()
                    ant.move(to: CGPoint(x: w * 0.32, y: h * 0.21))
                    ant.addLine(to: CGPoint(x: w * 0.44, y: h * 0.34))
                    ant.move(to: CGPoint(x: w * 0.68, y: h * 0.21))
                    ant.addLine(to: CGPoint(x: w * 0.56, y: h * 0.34))
                    ctx.stroke(ant, with: .color(.white), style: StrokeStyle(lineWidth: w * 0.072, lineCap: .round))

                    let tvRect = CGRect(x: w * 0.19, y: h * 0.33, width: w * 0.62, height: h * 0.43)
                    ctx.stroke(Path(roundedRect: tvRect, cornerRadius: w * 0.11), with: .color(.white), lineWidth: w * 0.075)

                    var details = Path()
                    details.move(to: CGPoint(x: w * 0.34, y: h * 0.50))
                    details.addLine(to: CGPoint(x: w * 0.43, y: h * 0.54))
                    details.move(to: CGPoint(x: w * 0.66, y: h * 0.50))
                    details.addLine(to: CGPoint(x: w * 0.57, y: h * 0.54))
                    details.move(to: CGPoint(x: w * 0.43, y: h * 0.62))
                    details.addQuadCurve(to: CGPoint(x: w * 0.50, y: h * 0.62), control: CGPoint(x: w * 0.465, y: h * 0.66))
                    details.addQuadCurve(to: CGPoint(x: w * 0.57, y: h * 0.62), control: CGPoint(x: w * 0.535, y: h * 0.66))
                    ctx.stroke(details, with: .color(.white), style: StrokeStyle(lineWidth: w * 0.058, lineCap: .round, lineJoin: .round))
                }

            case .portrait4x5:
                shape.fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.99, green: 0.85, blue: 0.46),
                            Color(red: 0.98, green: 0.49, blue: 0.12),
                            Color(red: 0.84, green: 0.16, blue: 0.46),
                            Color(red: 0.59, green: 0.18, blue: 0.75),
                            Color(red: 0.31, green: 0.36, blue: 0.84),
                        ],
                        startPoint: .bottomLeading,
                        endPoint: .topTrailing
                    )
                )
                ZStack {
                    RoundedRectangle(cornerRadius: size * 0.16, style: .continuous)
                        .stroke(.white, lineWidth: size * 0.068)
                        .frame(width: size * 0.56, height: size * 0.56)
                    Circle()
                        .stroke(.white, lineWidth: size * 0.068)
                        .frame(width: size * 0.25, height: size * 0.25)
                    Circle()
                        .fill(.white)
                        .frame(width: size * 0.075, height: size * 0.075)
                        .offset(x: size * 0.16, y: -size * 0.16)
                }

            case .youtube16x9:
                shape.fill(Color.white)
                    .overlay(shape.stroke(Color.black.opacity(0.10), lineWidth: 0.6))
                RoundedRectangle(cornerRadius: size * 0.14, style: .continuous)
                    .fill(Color(red: 1.0, green: 0.0, blue: 0.0))
                    .frame(width: size * 0.74, height: size * 0.52)
                    .overlay {
                        Image(systemName: "play.fill")
                            .font(.system(size: size * 0.24, weight: .bold))
                            .foregroundStyle(.white)
                            .offset(x: size * 0.02)
                    }

            case .xCard16x9:
                shape.fill(Color.black)
                Canvas { ctx, s in
                    let w = s.width, h = s.height
                    var ribbon = Path()
                    ribbon.move(to: CGPoint(x: w * 0.24, y: h * 0.22))
                    ribbon.addLine(to: CGPoint(x: w * 0.36, y: h * 0.22))
                    ribbon.addLine(to: CGPoint(x: w * 0.76, y: h * 0.78))
                    ribbon.addLine(to: CGPoint(x: w * 0.64, y: h * 0.78))
                    ribbon.closeSubpath()
                    ctx.stroke(ribbon, with: .color(.white), style: StrokeStyle(lineWidth: w * 0.068, lineJoin: .round))

                    var slash = Path()
                    slash.move(to: CGPoint(x: w * 0.72, y: h * 0.22))
                    slash.addLine(to: CGPoint(x: w * 0.26, y: h * 0.78))
                    ctx.stroke(slash, with: .color(.white), style: StrokeStyle(lineWidth: w * 0.072, lineCap: .round))
                }

            case .appStorePhone69, .appStoreIPad13, .appStoreMac16x10:
                shape.fill(
                    LinearGradient(
                        colors: [Color(red: 0.11, green: 0.77, blue: 1.0), Color(red: 0.07, green: 0.44, blue: 0.96)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                Canvas { ctx, s in
                    let w = s.width, h = s.height
                    let stroke = StrokeStyle(lineWidth: w * 0.088, lineCap: .round, lineJoin: .round)
                    var bars = Path()
                    bars.move(to: CGPoint(x: w * 0.50, y: h * 0.23))
                    bars.addLine(to: CGPoint(x: w * 0.25, y: h * 0.72))
                    bars.move(to: CGPoint(x: w * 0.44, y: h * 0.23))
                    bars.addLine(to: CGPoint(x: w * 0.75, y: h * 0.72))
                    bars.move(to: CGPoint(x: w * 0.22, y: h * 0.58))
                    bars.addLine(to: CGPoint(x: w * 0.78, y: h * 0.58))
                    ctx.stroke(bars, with: .color(.white), style: stroke)
                }

            case .original, .square1x1, .portrait2x3, .classic4x3, .photo3x2:
                shape.fill(Color.secondary.opacity(0.14))
                if let r = preset.ratio {
                    let box = size * 0.56
                    let w = r >= 1 ? box : max(size * 0.24, box * r)
                    let h = r >= 1 ? max(size * 0.24, box / r) : box
                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                        .strokeBorder(Theme.accent, lineWidth: 1.7)
                        .frame(width: w, height: h)
                } else {
                    Image(systemName: "aspectratio")
                        .font(.system(size: size * 0.48, weight: .medium))
                        .foregroundStyle(Theme.accent)
                }
            }
        }
        .frame(width: size, height: size)
        .overlay(shape.stroke(Color.white.opacity(0.16), lineWidth: 0.5))
    }
}

// MARK: - Studio Tab 1: Unified Frame Paradigm Selector (None / Smart / Glass Card / Window / Apple Hardware)

struct StudioDeviceFramePanel: View {
    @Environment(EditorModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme

    var onSelectionFeedback: () -> Void
    var onJumpToBackdrop: (() -> Void)? = nil

    private var frame: DeviceFrameOptions { model.deviceFrame }

    private var smartMatchedTarget: ResolvedFrameTarget {
        DeviceFrameRenderer.smartMatch(for: model.size)
    }

    private var effectiveIPhoneActive: Bool {
        switch frame.resolvedTarget(for: model.size) {
        case .hardware(let hw): hw.category == .iPhone
        default: false
        }
    }

    private var effectiveRotatableMobile: Bool {
        switch frame.resolvedTarget(for: model.size) {
        case .hardware(let hw): hw.category == .iPhone || hw.category == .iPad
        default: false
        }
    }

    var body: some View {
        let cardShape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        VStack(spacing: 12) {
            // 1. Top Paradigm Strip: 无壳 · 智能匹配 · 玻璃卡片 · 窗口顶栏 · Apple 真机
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(FrameMode.allCases) { mode in
                        paradigmCard(for: mode)
                    }
                }
                .padding(.vertical, 2)
            }

            // 2. Contextual Detail Inspector for Active Frame Mode
            switch frame.frameMode {
            case .none:
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        IconTile(
                            systemImage: "sparkles.rectangle.stack",
                            ground: Theme.accent.opacity(colorScheme == .dark ? 0.22 : 0.12),
                            tint: Theme.accent
                        )
                        VStack(alignment: .leading, spacing: 2) {
                            Text("frame.noneTitle")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.body)
                            Text("frame.framelessHint")
                                .font(.caption)
                                .foregroundStyle(Theme.secondaryLabel)
                        }
                        Spacer(minLength: 0)
                    }

                    HStack(spacing: 8) {
                        Button {
                            var next = model.deviceFrame
                            next.model = nil
                            next.frameMode = .smart
                            next.showsBackground = true
                            model.deviceFrame = next
                            onSelectionFeedback()
                        } label: {
                            Label("frame.mode.smart", systemImage: "sparkles")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity, minHeight: 42)
                                .background(Capsule().fill(Theme.accentButton))
                        }
                        .buttonStyle(PressStyle(scale: 0.96))

                        if let onJumpToBackdrop {
                            Button {
                                onJumpToBackdrop()
                            } label: {
                                Label("export.customizeBackdrop", systemImage: "paintpalette")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Theme.body)
                                    .frame(maxWidth: .infinity, minHeight: 42)
                                    .background(Capsule().fill(Theme.fill))
                            }
                            .buttonStyle(PressStyle(scale: 0.96))
                        }
                    }
                }
                .padding(14)
                .background(cardShape.fill(Theme.card))
                .overlay(cardShape.stroke(Theme.cardBorder(for: colorScheme), lineWidth: 0.5))

            case .smart:
                smartMatchCard(cardShape: cardShape)

            case .glassCard:
                glassCardInspector(cardShape: cardShape)

            case .windowChrome:
                windowChromeInspector(cardShape: cardShape)

            case .hardware:
                appleHardwareInspector(cardShape: cardShape)
            }

            // 3. iPhone Status Bar Normalization (`9:41`) & Dynamic Island Controls when iPhone is active
            if effectiveIPhoneActive {
                iPhoneDetailsCard(cardShape: cardShape)
            } else if effectiveRotatableMobile {
                orientationCard(cardShape: cardShape)
            }
        }
    }

    private func paradigmCard(for mode: FrameMode) -> some View {
        let selected = frame.frameMode == mode
        let shape = RoundedRectangle(cornerRadius: 15, style: .continuous)
        return Button {
            withAnimation(.snappy(duration: 0.22)) {
                var next = model.deviceFrame
                switch mode {
                case .none:
                    next.model = nil
                    next.frameMode = .none
                case .smart:
                    next.model = nil
                    next.frameMode = .smart
                    if !next.showsBackground && !next.enableFramelessBackdrop {
                        next.showsBackground = true
                    }
                case .glassCard:
                    next.model = nil
                    next.frameMode = .glassCard
                    next.showsBackground = true
                case .windowChrome:
                    next.model = nil
                    next.frameMode = .windowChrome
                    next.showsBackground = true
                case .hardware:
                    if next.model == nil {
                        if case .hardware(let autoModel) = smartMatchedTarget {
                            next.model = autoModel
                        } else {
                            next.model = .iPhonePro
                        }
                    }
                    next.frameMode = .hardware
                    next.finish = next.resolvedFinish
                }
                model.deviceFrame = next
            }
            onSelectionFeedback()
        } label: {
            VStack(spacing: 5) {
                Image(systemName: mode.systemImage)
                    .font(.system(size: 17, weight: selected ? .semibold : .medium))
                    .frame(height: 22)
                Text(LocalizedStringKey(mode.titleKey))
                    .font(.caption.weight(selected ? .semibold : .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(selected ? .white : Theme.body)
            .frame(minWidth: 78)
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .background(shape.fill(selected ? Theme.accentButton : Theme.card))
            .overlay(
                shape.stroke(
                    selected ? Theme.accentButton : Theme.cardBorder(for: colorScheme),
                    lineWidth: selected ? 1 : 0.5
                )
            )
        }
        .buttonStyle(PressStyle(scale: 0.95))
    }

    @ViewBuilder
    private func smartMatchCard(cardShape: RoundedRectangle) -> some View {
        let matchedLabel: String = switch smartMatchedTarget {
        case .hardware(let hw): hw.displayName
        case .windowChrome: L10n.text("frame.mode.windowChrome")
        case .glassCard, .none: L10n.text("frame.mode.glassCard")
        }

        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                IconTile(
                    systemImage: "sparkles",
                    ground: Theme.accent.opacity(colorScheme == .dark ? 0.22 : 0.12),
                    tint: Theme.accent
                )
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("frame.smartMatchedTitle")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.body)
                        Text(verbatim: matchedLabel)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Theme.accent.opacity(0.14)))
                    }
                    Text("frame.smartMatchedSub")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryLabel)
                }
                Spacer(minLength: 0)
            }

            if case .hardware(let hw) = smartMatchedTarget, hw.availableFinishes.count > 1 {
                Divider()
                finishSelectorRow(finishes: hw.availableFinishes, targetModel: hw)
            }
        }
        .padding(14)
        .background(cardShape.fill(Theme.card))
        .overlay(cardShape.stroke(Theme.cardBorder(for: colorScheme), lineWidth: 0.5))
    }

    @ViewBuilder
    private func glassCardInspector(cardShape: RoundedRectangle) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Label("frame.cornerRadius", systemImage: "square.on.square")
                        .font(.subheadline)
                    Spacer()
                    Text(verbatim: "\(Int((frame.framelessCornerRadius * 100).rounded()))%")
                        .font(.footnote.weight(.semibold).monospacedDigit())
                        .foregroundStyle(Theme.secondaryLabel)
                        .contentTransition(.numericText())
                }
                Slider(
                    value: Binding(
                        get: { model.deviceFrame.framelessCornerRadius },
                        set: { model.deviceFrame.framelessCornerRadius = $0 }
                    ),
                    in: 0.00...0.12,
                    step: 0.005
                )
                .tint(Theme.accent)
            }

            Divider()

            shadowIntensityRow
        }
        .padding(14)
        .background(cardShape.fill(Theme.card))
        .overlay(cardShape.stroke(Theme.cardBorder(for: colorScheme), lineWidth: 0.5))
    }

    @ViewBuilder
    private func windowChromeInspector(cardShape: RoundedRectangle) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("frame.winStyleTitle")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.secondaryLabel)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(WindowChromeStyle.allCases) { style in
                    let isSel = frame.windowStyle == style
                    Button {
                        model.deviceFrame.windowStyle = style
                        onSelectionFeedback()
                    } label: {
                        HStack(spacing: 6) {
                            HStack(spacing: 3) {
                                Circle().fill(Color(red: 1, green: 0.37, blue: 0.34)).frame(width: 6, height: 6)
                                Circle().fill(Color(red: 1, green: 0.74, blue: 0.18)).frame(width: 6, height: 6)
                                Circle().fill(Color(red: 0.15, green: 0.79, blue: 0.25)).frame(width: 6, height: 6)
                            }
                            Text(LocalizedStringKey(style.titleKey))
                                .font(.caption.weight(isSel ? .semibold : .medium))
                                .foregroundStyle(isSel ? Theme.accent : Theme.body)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(isSel ? Theme.accent.opacity(colorScheme == .dark ? 0.22 : 0.11) : Theme.fill)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(isSel ? Theme.accent : Theme.cardBorder(for: colorScheme), lineWidth: isSel ? 1.5 : 0.5)
                        )
                    }
                    .buttonStyle(PressStyle(scale: 0.96))
                }
            }

            TextField(
                frame.windowStyle.showsAddressPill ? "frame.winURLPlaceholder" : "frame.winTitlePlaceholder",
                text: Binding(
                    get: { model.deviceFrame.windowTitle },
                    set: { model.deviceFrame.windowTitle = $0 }
                )
            )
            .textFieldStyle(.roundedBorder)
            .submitLabel(.done)
        }
        .padding(14)
        .background(cardShape.fill(Theme.card))
        .overlay(cardShape.stroke(Theme.cardBorder(for: colorScheme), lineWidth: 0.5))
    }

    @ViewBuilder
    private func appleHardwareInspector(cardShape: RoundedRectangle) -> some View {
        let activeCategory = frame.model?.category ?? .iPhone
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(DeviceCategory.allCases.filter { $0 != .none }) { category in
                        let selected = activeCategory == category
                        Button {
                            var next = model.deviceFrame
                            next.model = category.models.first
                            next.frameMode = .hardware
                            next.finish = next.resolvedFinish
                            model.deviceFrame = next
                            onSelectionFeedback()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: category.systemImage)
                                    .font(.caption.weight(.semibold))
                                Text(LocalizedStringKey(category.titleKey))
                                    .font(.caption.weight(.semibold))
                            }
                            .foregroundStyle(selected ? .white : Theme.body)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(selected ? Theme.accentButton : Theme.fill))
                        }
                        .buttonStyle(PressStyle(scale: 0.95))
                    }
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(activeCategory.models) { deviceModel in
                        modelCard(for: deviceModel)
                    }
                }
                .padding(.vertical, 2)
            }

            if let selectedModel = frame.model, selectedModel.availableFinishes.count > 1 {
                Divider()
                finishSelectorRow(finishes: selectedModel.availableFinishes, targetModel: selectedModel)
            }
        }
        .padding(14)
        .background(cardShape.fill(Theme.card))
        .overlay(cardShape.stroke(Theme.cardBorder(for: colorScheme), lineWidth: 0.5))
    }

    @ViewBuilder
    private func iPhoneDetailsCard(cardShape: RoundedRectangle) -> some View {
        VStack(spacing: 10) {
            Toggle(isOn: Binding(
                get: { model.deviceFrame.statusBarMode == .clean941 },
                set: { enabled in
                    model.deviceFrame.statusBarMode = enabled ? .clean941 : .original
                    onSelectionFeedback()
                }
            )) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("frame.cleanStatusBar")
                        .font(.subheadline)
                    Text("frame.cleanStatusBarSub")
                        .font(.caption2)
                        .foregroundStyle(Theme.secondaryLabel)
                }
            }
            .tint(Theme.accent)

            Divider()

            HStack {
                Text("frame.islandTitle")
                    .font(.subheadline)
                Spacer(minLength: 8)
                Picker("frame.islandTitle", selection: Binding(
                    get: { model.deviceFrame.dynamicIslandMode },
                    set: {
                        model.deviceFrame.dynamicIslandMode = $0
                        onSelectionFeedback()
                    }
                )) {
                    ForEach(DynamicIslandMode.allCases) { mode in
                        Text(LocalizedStringKey(mode.titleKey)).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 185)
            }

            Divider()

            orientationRow
        }
        .padding(14)
        .background(cardShape.fill(Theme.card))
        .overlay(cardShape.stroke(Theme.cardBorder(for: colorScheme), lineWidth: 0.5))
    }

    @ViewBuilder
    private func orientationCard(cardShape: RoundedRectangle) -> some View {
        orientationRow
            .padding(14)
            .background(cardShape.fill(Theme.card))
            .overlay(cardShape.stroke(Theme.cardBorder(for: colorScheme), lineWidth: 0.5))
    }

    private var orientationRow: some View {
        HStack {
            Text("frame.orientationTitle")
                .font(.subheadline)
            Spacer(minLength: 8)
            Picker("frame.orientationTitle", selection: Binding(
                get: { model.deviceFrame.orientation },
                set: {
                    model.deviceFrame.orientation = $0
                    onSelectionFeedback()
                }
            )) {
                ForEach(DeviceOrientationMode.allCases) { mode in
                    Text(LocalizedStringKey(mode.titleKey)).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: 185)
        }
    }

    private var shadowIntensityRow: some View {
        HStack {
            Label("frame.showsShadow", systemImage: "shadow")
                .font(.subheadline)
            Spacer(minLength: 8)
            Picker("frame.showsShadow", selection: Binding(
                get: { model.deviceFrame.shadowIntensity },
                set: {
                    model.deviceFrame.shadowIntensity = $0
                    onSelectionFeedback()
                }
            )) {
                ForEach(ShadowIntensity.allCases) { level in
                    Text(LocalizedStringKey(level.titleKey)).tag(level)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: 205)
        }
    }

    @ViewBuilder
    private func finishSelectorRow(finishes: [DeviceFinish], targetModel: AppleDeviceModel) -> some View {
        let currentFinish = frame.resolvedFinish(for: targetModel)
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(finishes) { finish in
                    let isSelected = currentFinish == finish
                    Button {
                        model.deviceFrame.finish = finish
                        onSelectionFeedback()
                    } label: {
                        VStack(spacing: 4) {
                            ZStack {
                                Circle()
                                    .fill(Color(cgColor: finish.cgColor))
                                    .frame(width: 26, height: 26)
                                    .overlay(Circle().strokeBorder(Color.primary.opacity(0.18), lineWidth: 0.75))
                                if isSelected {
                                    Circle()
                                        .strokeBorder(Theme.accent, lineWidth: 2)
                                        .frame(width: 34, height: 34)
                                }
                            }
                            .frame(width: 36, height: 36)

                            Text(LocalizedStringKey(finish.titleKey))
                                .font(.caption2.weight(isSelected ? .semibold : .regular))
                                .foregroundStyle(isSelected ? Theme.accent : Theme.secondaryLabel)
                                .lineLimit(1)
                        }
                        .frame(minWidth: 48)
                    }
                    .buttonStyle(PressStyle(scale: 0.94))
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func modelCard(for deviceModel: AppleDeviceModel) -> some View {
        let isSelected = frame.model == deviceModel
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return Button {
            var next = model.deviceFrame
            next.model = deviceModel
            next.frameMode = .hardware
            next.finish = next.resolvedFinish
            model.deviceFrame = next
            onSelectionFeedback()
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: deviceModel.systemImage)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(isSelected ? Theme.accent : Theme.secondaryLabel)
                    Spacer(minLength: 4)
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Theme.accent)
                    }
                }

                Text(verbatim: deviceModel.displayName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isSelected ? Theme.accent : Theme.body)
                    .lineLimit(1)

                Text(verbatim: deviceModel.specTag)
                    .font(.caption2)
                    .foregroundStyle(Theme.secondaryLabel)
                    .lineLimit(1)
            }
            .frame(minWidth: 140, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(shape.fill(isSelected ? Theme.accent.opacity(colorScheme == .dark ? 0.22 : 0.11) : Theme.fill))
            .overlay(
                shape.strokeBorder(
                    isSelected ? Theme.accent : Theme.cardBorder(for: colorScheme),
                    lineWidth: isSelected ? 1.6 : 0.5
                )
            )
        }
        .buttonStyle(PressStyle(scale: 0.96))
    }
}

// MARK: - Studio Tab 2: Unified Backdrop, Aspect Ratio, Padding & Showcase Layout

struct StudioBackdropPanel: View {
    @Environment(EditorModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme

    var onSelectionFeedback: () -> Void
    var showsAspectSection: Bool = true
    var showsLayoutSection: Bool = true

    @State private var aspectCategory: ExportAspectCategory = .all
    @State private var pickedBackdropItem: PhotosPickerItem?
    @State private var isLoadingPhoto = false
    @State private var recipeCursor = 0
    @State private var selectedHue: Double = 0.60

    private var frame: DeviceFrameOptions { model.deviceFrame }

    private var hasActiveBackdrop: Bool {
        frame.isStudioCanvasActive && frame.showsBackground
    }

    private var visibleAspectPresets: [ExportAspectRatio] {
        ExportAspectRatio.presets(in: aspectCategory)
    }

    private var customBackgroundColorBinding: Binding<Color> {
        Binding(
            get: {
                let c = frame.solidBackgroundColor
                return Color(red: c.red, green: c.green, blue: c.blue)
            },
            set: { newColor in
                if let rgb = CustomColorRGB(cgColor: UIColor(newColor).cgColor) {
                    var next = model.deviceFrame
                    next.solidBackgroundColor = rgb
                    next.backdropKind = .solidColor
                    next.showsBackground = true
                    if !next.isActive { next.enableFramelessBackdrop = true }
                    model.deviceFrame = next
                }
            }
        )
    }

    private var gradStartBinding: Binding<Color> {
        Binding(
            get: { Color(red: frame.customGradientStart.red, green: frame.customGradientStart.green, blue: frame.customGradientStart.blue) },
            set: { newColor in
                if let rgb = CustomColorRGB(cgColor: UIColor(newColor).cgColor) {
                    var next = model.deviceFrame
                    next.customGradientStart = rgb
                    next.usesCustomGradient = true
                    next.backdropKind = .gradient
                    next.showsBackground = true
                    if !next.isActive { next.enableFramelessBackdrop = true }
                    model.deviceFrame = next
                }
            }
        )
    }

    private var gradMidBinding: Binding<Color> {
        Binding(
            get: {
                let c = frame.customGradientMid ?? blendRGB(frame.customGradientStart, frame.customGradientEnd)
                return Color(red: c.red, green: c.green, blue: c.blue)
            },
            set: { newColor in
                if let rgb = CustomColorRGB(cgColor: UIColor(newColor).cgColor) {
                    var next = model.deviceFrame
                    next.customGradientMid = rgb
                    next.usesCustomGradient = true
                    next.backdropKind = .gradient
                    next.showsBackground = true
                    if !next.isActive { next.enableFramelessBackdrop = true }
                    model.deviceFrame = next
                }
            }
        )
    }

    private var gradEndBinding: Binding<Color> {
        Binding(
            get: { Color(red: frame.customGradientEnd.red, green: frame.customGradientEnd.green, blue: frame.customGradientEnd.blue) },
            set: { newColor in
                if let rgb = CustomColorRGB(cgColor: UIColor(newColor).cgColor) {
                    var next = model.deviceFrame
                    next.customGradientEnd = rgb
                    next.usesCustomGradient = true
                    next.backdropKind = .gradient
                    next.showsBackground = true
                    if !next.isActive { next.enableFramelessBackdrop = true }
                    model.deviceFrame = next
                }
            }
        )
    }

    var body: some View {
        let cardShape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        VStack(spacing: 12) {
            // 1. Unified Aspect Ratio Section (Social / App Store / Standard)
            if showsAspectSection {
                aspectRatioCard(cardShape: cardShape)
            }

            // 2. Studio Backdrop Engine Strip (无/透明 · 智能主色 · 高斯模糊 · 渐变 · 纯色 · 图片)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Button {
                        withAnimation(.snappy(duration: 0.22)) {
                            var next = model.deviceFrame
                            if next.isActive {
                                next.showsBackground = false
                            } else {
                                next.enableFramelessBackdrop = false
                                next.showsBackground = true
                            }
                            model.deviceFrame = next
                        }
                        onSelectionFeedback()
                    } label: {
                        let isOff = !frame.isStudioCanvasActive || (frame.isActive && !frame.showsBackground)
                        HStack(spacing: 5) {
                            Image(systemName: frame.isActive ? "checkerboard.rectangle" : "nosign")
                                .font(.caption.weight(.semibold))
                            Text(frame.isActive ? "frame.backdrop.transparent" : "frame.bgOff")
                                .font(.caption.weight(.semibold))
                        }
                        .foregroundStyle(isOff ? .white : Theme.body)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(isOff ? Theme.accentButton : Theme.fill))
                    }
                    .buttonStyle(PressStyle(scale: 0.95))

                    ForEach(DeviceBackdropKind.allCases) { kind in
                        let isSel = hasActiveBackdrop && frame.backdropKind == kind
                        Button {
                            withAnimation(.snappy(duration: 0.22)) {
                                var next = model.deviceFrame
                                next.backdropKind = kind
                                next.showsBackground = true
                                if !next.isActive { next.enableFramelessBackdrop = true }
                                model.deviceFrame = next
                            }
                            onSelectionFeedback()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: iconName(for: kind))
                                    .font(.caption.weight(.semibold))
                                Text(LocalizedStringKey(kind.titleKey))
                                    .font(.caption.weight(.semibold))
                            }
                            .foregroundStyle(isSel ? .white : Theme.body)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(isSel ? Theme.accentButton : Theme.fill))
                        }
                        .buttonStyle(PressStyle(scale: 0.95))
                    }
                }
                .padding(.vertical, 2)
            }

            // 3. Active Backdrop Inspector
            if hasActiveBackdrop {
                switch frame.backdropKind {
                case .adaptiveColor:
                    VStack(alignment: .leading, spacing: 4) {
                        Label("frame.bgKind.adaptiveColor", systemImage: "wand.and.rays")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.body)
                        Text("frame.backdrop.adaptiveColorDesc")
                            .font(.footnote)
                            .foregroundStyle(Theme.secondaryLabel)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(cardShape.fill(Theme.card))
                    .overlay(cardShape.stroke(Theme.cardBorder(for: colorScheme), lineWidth: 0.5))

                case .adaptiveBlur:
                    VStack(alignment: .leading, spacing: 4) {
                        Label("frame.bgKind.adaptiveBlur", systemImage: "drop.halffull")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.body)
                        Text("frame.backdrop.adaptiveBlurDesc")
                            .font(.footnote)
                            .foregroundStyle(Theme.secondaryLabel)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(cardShape.fill(Theme.card))
                    .overlay(cardShape.stroke(Theme.cardBorder(for: colorScheme), lineWidth: 0.5))

                case .solidColor:
                    solidPaletteEditor(cardShape: cardShape)

                case .gradient:
                    gradientSynthesizerEditor(cardShape: cardShape)

                case .customImage:
                    customImageEditor(cardShape: cardShape)
                }
            }

            // 4. Margin / Scale, Shadow & Showcase Templates
            if showsLayoutSection && frame.isStudioCanvasActive {
                StudioLayoutPanel(onSelectionFeedback: onSelectionFeedback)
            }
        }
        .onChange(of: pickedBackdropItem) { _, item in
            guard let item else { return }
            Task { @MainActor in
                isLoadingPhoto = true
                defer {
                    isLoadingPhoto = false
                    pickedBackdropItem = nil
                }
                if let source = await Intake.picture(from: item),
                   let cg = source.thumbnail(maxLongSide: 2400) {
                    var next = model.deviceFrame
                    next.customBackgroundImage = CustomBackdropImage(image: cg)
                    next.backdropKind = .customImage
                    next.showsBackground = true
                    if !next.isActive { next.enableFramelessBackdrop = true }
                    model.deviceFrame = next
                    onSelectionFeedback()
                }
            }
        }
    }

    @ViewBuilder
    private func aspectRatioCard(cardShape: RoundedRectangle) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(ExportAspectCategory.allCases) { cat in
                        let selected = aspectCategory == cat
                        Button {
                            withAnimation(.snappy(duration: 0.20)) {
                                aspectCategory = cat
                            }
                            onSelectionFeedback()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: cat.systemImage)
                                    .font(.caption2.weight(.semibold))
                                Text(LocalizedStringKey(cat.titleKey))
                                    .font(.caption2.weight(.semibold))
                            }
                            .foregroundStyle(selected ? .white : Theme.body)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(selected ? Theme.accentButton : Theme.fill))
                        }
                        .buttonStyle(PressStyle(scale: 0.95))
                    }
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(visibleAspectPresets) { preset in
                        let selected = model.exportAspectRatio == preset
                        Button {
                            withAnimation(.snappy(duration: 0.22)) {
                                model.exportAspectRatio = preset
                                if preset != .original && !model.deviceFrame.isStudioCanvasActive && model.exportAspectFit == .fit {
                                    model.deviceFrame.enableFramelessBackdrop = true
                                    model.deviceFrame.showsBackground = true
                                }
                            }
                            onSelectionFeedback()
                        } label: {
                            VStack(spacing: 6) {
                                PlatformAspectBadgeView(preset: preset, size: 28)
                                VStack(spacing: 1) {
                                    Text(LocalizedStringKey(preset.titleKey))
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(selected ? .white : Theme.body)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                    Text(verbatim: preset.ratioBadge ?? "Auto")
                                        .font(.system(size: 9.5, weight: .medium).monospacedDigit())
                                        .foregroundStyle(selected ? .white.opacity(0.9) : Theme.secondaryLabel)
                                }
                            }
                            .frame(width: 80, height: 74)
                            .padding(.horizontal, 4)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(selected ? Theme.accentButton : Theme.fill)
                            )
                        }
                        .buttonStyle(PressStyle(scale: 0.95))
                    }
                }
            }

            if model.exportAspectRatio != .original {
                HStack {
                    Text("export.fitModeLabel")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Theme.secondaryLabel)
                    Spacer()
                    Picker("", selection: Binding(
                        get: { model.exportAspectFit },
                        set: {
                            model.exportAspectFit = $0
                            onSelectionFeedback()
                        }
                    )) {
                        ForEach(ExportAspectFitMode.allCases) { fitMode in
                            Text(LocalizedStringKey(fitMode.titleKey)).tag(fitMode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(maxWidth: 165)
                }
            }
        }
        .padding(14)
        .background(cardShape.fill(Theme.card))
        .overlay(cardShape.stroke(Theme.cardBorder(for: colorScheme), lineWidth: 0.5))
    }

    @ViewBuilder
    private func solidPaletteEditor(cardShape: RoundedRectangle) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("frame.solidPaletteTitle")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.secondaryLabel)
                Spacer()
                Text(verbatim: hexString(for: frame.solidBackgroundColor))
                    .font(.caption.weight(.semibold).monospaced())
                    .foregroundStyle(Theme.secondaryLabel)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Theme.fill))
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 6), spacing: 10) {
                ForEach(DeviceFrameOptions.solidSwatches, id: \.self) { swatch in
                    let isSel = frame.solidBackgroundColor == swatch
                    Button {
                        var next = model.deviceFrame
                        next.solidBackgroundColor = swatch
                        next.backdropKind = .solidColor
                        next.showsBackground = true
                        if !next.isActive { next.enableFramelessBackdrop = true }
                        model.deviceFrame = next
                        onSelectionFeedback()
                    } label: {
                        ZStack {
                            Circle()
                                .fill(Color(red: swatch.red, green: swatch.green, blue: swatch.blue))
                                .frame(width: 30, height: 30)
                                .overlay(Circle().strokeBorder(Color.primary.opacity(0.18), lineWidth: 0.75))
                            if isSel {
                                Circle()
                                    .strokeBorder(Theme.accent, lineWidth: 2.2)
                                    .frame(width: 38, height: 38)
                            }
                        }
                        .frame(height: 40)
                    }
                    .buttonStyle(PressStyle(scale: 0.92))
                }
            }

            HStack(spacing: 12) {
                GeometryReader { geo in
                    let w = max(geo.size.width, 1)
                    ZStack(alignment: .leading) {
                        LinearGradient(
                            colors: (0...6).map { Color(hue: Double($0) / 6.0, saturation: 0.78, brightness: 0.92) },
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color.primary.opacity(0.12), lineWidth: 0.5))

                        Circle()
                            .fill(Color(hue: selectedHue, saturation: 0.78, brightness: 0.92))
                            .frame(width: 22, height: 22)
                            .overlay(Circle().stroke(.white, lineWidth: 2))
                            .shadow(color: .black.opacity(0.22), radius: 3, y: 1)
                            .offset(x: max(0, min(w - 22, CGFloat(selectedHue) * (w - 22))))
                    }
                    .contentShape(.rect)
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                let hue = min(max(Double(value.location.x / w), 0), 1)
                                selectedHue = hue
                                let ui = UIColor(hue: hue, saturation: 0.78, brightness: 0.92, alpha: 1)
                                var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
                                if ui.getRed(&r, green: &g, blue: &b, alpha: &a) {
                                    var next = model.deviceFrame
                                    next.solidBackgroundColor = CustomColorRGB(red: Double(r), green: Double(g), blue: Double(b))
                                    next.backdropKind = .solidColor
                                    next.showsBackground = true
                                    if !next.isActive { next.enableFramelessBackdrop = true }
                                    model.deviceFrame = next
                                }
                            }
                    )
                }
                .frame(height: 22)

                ColorPicker("frame.customColor", selection: customBackgroundColorBinding, supportsOpacity: false)
                    .labelsHidden()
            }
        }
        .padding(14)
        .background(cardShape.fill(Theme.card))
        .overlay(cardShape.stroke(Theme.cardBorder(for: colorScheme), lineWidth: 0.5))
    }

    @ViewBuilder
    private func gradientSynthesizerEditor(cardShape: RoundedRectangle) -> some View {
        VStack(spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(DeviceGradientPreset.allCases) { preset in
                        let isSel = !frame.usesCustomGradient && frame.gradientPreset == preset
                        let gradientColors = preset.stops.map { Color(red: $0.0, green: $0.1, blue: $0.2) }
                        Button {
                            var next = model.deviceFrame
                            next.backdropKind = .gradient
                            next.usesCustomGradient = false
                            next.gradientPreset = preset
                            if let first = preset.stops.first, let last = preset.stops.last {
                                next.customGradientStart = CustomColorRGB(red: Double(first.0), green: Double(first.1), blue: Double(first.2))
                                next.customGradientMid = preset.stops.count >= 3
                                    ? CustomColorRGB(red: Double(preset.stops[1].0), green: Double(preset.stops[1].1), blue: Double(preset.stops[1].2))
                                    : nil
                                next.customGradientEnd = CustomColorRGB(red: Double(last.0), green: Double(last.1), blue: Double(last.2))
                            }
                            model.deviceFrame = next
                            onSelectionFeedback()
                        } label: {
                            VStack(spacing: 4) {
                                ZStack {
                                    Circle()
                                        .fill(LinearGradient(colors: gradientColors, startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .frame(width: 34, height: 34)
                                        .overlay(Circle().strokeBorder(Color.primary.opacity(0.15), lineWidth: 0.75))
                                    if isSel {
                                        Circle()
                                            .strokeBorder(Theme.accent, lineWidth: 2.2)
                                            .frame(width: 42, height: 42)
                                    }
                                }
                                .frame(width: 44, height: 44)

                                Text(LocalizedStringKey(preset.titleKey))
                                    .font(.caption2.weight(isSel ? .semibold : .regular))
                                    .foregroundStyle(isSel ? Theme.accent : Theme.secondaryLabel)
                                    .lineLimit(1)
                            }
                            .frame(minWidth: 48)
                        }
                        .buttonStyle(PressStyle(scale: 0.94))
                    }
                }
                .padding(.vertical, 2)
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("frame.customGradTitle", systemImage: "paintpalette")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.secondaryLabel)
                    Spacer()

                    Button {
                        var next = model.deviceFrame
                        let swap = next.customGradientStart
                        next.customGradientStart = next.customGradientEnd
                        next.customGradientEnd = swap
                        next.usesCustomGradient = true
                        next.backdropKind = .gradient
                        model.deviceFrame = next
                        onSelectionFeedback()
                    } label: {
                        Label("frame.gradSwap", systemImage: "arrow.left.arrow.right")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Theme.body)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Theme.fill))
                    }
                    .buttonStyle(PressStyle(scale: 0.94))

                    Button {
                        let recipes = DeviceFrameOptions.customGradientRecipes
                        let pick = recipes[recipeCursor % recipes.count]
                        recipeCursor += 1
                        var next = model.deviceFrame
                        next.customGradientStart = pick.0
                        next.customGradientMid = pick.1
                        next.customGradientEnd = pick.2
                        next.usesCustomGradient = true
                        next.backdropKind = .gradient
                        model.deviceFrame = next
                        onSelectionFeedback()
                    } label: {
                        Label("frame.gradInspire", systemImage: "sparkles")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Theme.accentButton))
                    }
                    .buttonStyle(PressStyle(scale: 0.94))
                }

                let previewColors = frame.activeGradientStops.map { Color(red: $0.0, green: $0.1, blue: $0.2) }
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(LinearGradient(colors: previewColors, startPoint: .leading, endPoint: .trailing))
                    .frame(height: 18)
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Color.primary.opacity(0.14), lineWidth: 0.5))

                HStack(spacing: 8) {
                    HStack(spacing: 5) {
                        ColorPicker("", selection: gradStartBinding, supportsOpacity: false)
                            .labelsHidden()
                        Text("frame.gradStart")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Theme.body)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .padding(.horizontal, 8)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.fill))

                    if frame.customGradientMid != nil {
                        HStack(spacing: 4) {
                            ColorPicker("", selection: gradMidBinding, supportsOpacity: false)
                                .labelsHidden()
                            Text("frame.gradMid")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(Theme.body)
                                .lineLimit(1)
                            Button {
                                var next = model.deviceFrame
                                next.customGradientMid = nil
                                next.usesCustomGradient = true
                                next.backdropKind = .gradient
                                model.deviceFrame = next
                                onSelectionFeedback()
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.caption)
                                    .foregroundStyle(Theme.secondaryLabel)
                            }
                            .buttonStyle(.plain)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .padding(.horizontal, 8)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.fill))
                    } else {
                        Button {
                            var next = model.deviceFrame
                            next.customGradientMid = blendRGB(next.customGradientStart, next.customGradientEnd)
                            next.usesCustomGradient = true
                            next.backdropKind = .gradient
                            model.deviceFrame = next
                            onSelectionFeedback()
                        } label: {
                            Label("frame.gradAddMid", systemImage: "plus")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.accent)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .padding(.horizontal, 8)
                                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.accent.opacity(0.12)))
                        }
                        .buttonStyle(PressStyle(scale: 0.95))
                    }

                    HStack(spacing: 5) {
                        ColorPicker("", selection: gradEndBinding, supportsOpacity: false)
                            .labelsHidden()
                        Text("frame.gradEnd")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Theme.body)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .padding(.horizontal, 8)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.fill))
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(GradientDirection.allCases) { dir in
                            let isDir = frame.gradientDirection == dir
                            Button {
                                model.deviceFrame.gradientDirection = dir
                                model.deviceFrame.backdropKind = .gradient
                                onSelectionFeedback()
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: dir.systemImage)
                                        .font(.system(size: 11, weight: .semibold))
                                    Text(LocalizedStringKey(dir.titleKey))
                                        .font(.caption2.weight(.medium))
                                }
                                .foregroundStyle(isDir ? .white : Theme.body)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(isDir ? Theme.accentButton : Theme.fill))
                            }
                            .buttonStyle(PressStyle(scale: 0.95))
                        }
                    }
                }
            }
            .padding(14)
            .background(cardShape.fill(Theme.card))
            .overlay(cardShape.stroke(Theme.cardBorder(for: colorScheme), lineWidth: 0.5))
        }
    }

    @ViewBuilder
    private func customImageEditor(cardShape: RoundedRectangle) -> some View {
        VStack(spacing: 12) {
            if let customBg = frame.customBackgroundImage {
                HStack(spacing: 12) {
                    Image(decorative: customBg.image, scale: 1)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 60, height: 60)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.primary.opacity(0.15), lineWidth: 0.5))

                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            PhotosPicker(selection: $pickedBackdropItem, matching: .images) {
                                Label("frame.customImageChange", systemImage: "photo.on.rectangle")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 6)
                                    .background(Capsule().fill(Theme.accentButton))
                            }
                            .buttonStyle(PressStyle(scale: 0.95))

                            Button(role: .destructive) {
                                var next = model.deviceFrame
                                next.customBackgroundImage = nil
                                next.backdropKind = .adaptiveColor
                                model.deviceFrame = next
                                onSelectionFeedback()
                            } label: {
                                Text("frame.customImageClear")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Theme.secondaryLabel)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Capsule().fill(Theme.fill))
                            }
                            .buttonStyle(PressStyle(scale: 0.95))
                        }

                        Text(verbatim: "\(customBg.image.width) × \(customBg.image.height)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(Theme.secondaryLabel)
                    }
                    Spacer(minLength: 0)
                }

                VStack(spacing: 8) {
                    HStack {
                        Label("frame.customImageBlur", systemImage: "drop.halffull")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Theme.body)
                        Spacer()
                        Text(verbatim: "\(Int((frame.customImageBlur * 100).rounded()))%")
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .foregroundStyle(Theme.secondaryLabel)
                    }
                    Slider(
                        value: Binding(
                            get: { model.deviceFrame.customImageBlur },
                            set: { model.deviceFrame.customImageBlur = $0 }
                        ),
                        in: 0...1,
                        step: 0.05
                    )
                    .tint(Theme.accent)

                    HStack {
                        Label("frame.customImageDim", systemImage: "sun.min")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Theme.body)
                        Spacer()
                        Text(verbatim: "\(Int((frame.customImageDim * 100).rounded()))%")
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .foregroundStyle(Theme.secondaryLabel)
                    }
                    Slider(
                        value: Binding(
                            get: { model.deviceFrame.customImageDim },
                            set: { model.deviceFrame.customImageDim = $0 }
                        ),
                        in: 0...0.60,
                        step: 0.05
                    )
                    .tint(Theme.accent)
                }
            } else {
                let loading = isLoadingPhoto
                PhotosPicker(selection: $pickedBackdropItem, matching: .images) {
                    VStack(spacing: 8) {
                        if loading {
                            ProgressView()
                        } else {
                            Image(systemName: "photo.badge.plus")
                                .font(.title2.weight(.medium))
                                .foregroundStyle(Theme.accent)
                        }
                        Text("frame.customImagePick")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.body)
                        Text("frame.customImagePickSub")
                            .font(.caption)
                            .foregroundStyle(Theme.secondaryLabel)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(style: StrokeStyle(lineWidth: 1.2, dash: [6, 4]))
                            .foregroundStyle(Theme.accent.opacity(0.45))
                    )
                }
                .buttonStyle(PressStyle(scale: 0.98))
            }
        }
        .padding(14)
        .background(cardShape.fill(Theme.card))
        .overlay(cardShape.stroke(Theme.cardBorder(for: colorScheme), lineWidth: 0.5))
    }

    private func iconName(for kind: DeviceBackdropKind) -> String {
        switch kind {
        case .adaptiveColor: "wand.and.rays"
        case .adaptiveBlur: "drop.halffull"
        case .gradient: "circle.lefthalf.filled"
        case .solidColor: "paintpalette"
        case .customImage: "photo.on.rectangle"
        }
    }

    private func blendRGB(_ a: CustomColorRGB, _ b: CustomColorRGB) -> CustomColorRGB {
        CustomColorRGB(
            red: (a.red + b.red) * 0.5,
            green: (a.green + b.green) * 0.5,
            blue: (a.blue + b.blue) * 0.5
        )
    }

    private func hexString(for rgb: CustomColorRGB) -> String {
        let r = Int((rgb.red * 255).rounded())
        let g = Int((rgb.green * 255).rounded())
        let b = Int((rgb.blue * 255).rounded())
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}

// MARK: - Studio Layout & Padding Sub-Panel

struct StudioLayoutPanel: View {
    @Environment(EditorModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme

    var onSelectionFeedback: () -> Void

    private var frame: DeviceFrameOptions { model.deviceFrame }

    var body: some View {
        let cardShape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        VStack(spacing: 12) {
            if frame.showsBackground {
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Label(frame.isActive ? "frame.deviceScale" : "frame.subjectScale", systemImage: "arrow.up.left.and.arrow.down.right")
                                .font(.subheadline)
                            Spacer()
                            Text(verbatim: "\(Int((frame.deviceScale * 100).rounded()))%")
                                .font(.footnote.weight(.semibold).monospacedDigit())
                                .foregroundStyle(Theme.secondaryLabel)
                                .contentTransition(.numericText())
                        }
                        Slider(
                            value: Binding(
                                get: { model.deviceFrame.deviceScale },
                                set: { model.deviceFrame.deviceScale = $0 }
                            ),
                            in: 0.56...0.96,
                            step: 0.02
                        )
                        .tint(Theme.accent)
                    }

                    Divider()

                    HStack {
                        Label("frame.showsShadow", systemImage: "shadow")
                            .font(.subheadline)
                        Spacer(minLength: 8)
                        Picker("frame.showsShadow", selection: Binding(
                            get: { model.deviceFrame.shadowIntensity },
                            set: {
                                model.deviceFrame.shadowIntensity = $0
                                onSelectionFeedback()
                            }
                        )) {
                            ForEach(ShadowIntensity.allCases) { level in
                                Text(LocalizedStringKey(level.titleKey)).tag(level)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(maxWidth: 205)
                    }
                }
                .padding(14)
                .background(cardShape.fill(Theme.card))
                .overlay(cardShape.stroke(Theme.cardBorder(for: colorScheme), lineWidth: 0.5))
            }

            // Presentation Templates
            VStack(alignment: .leading, spacing: 10) {
                Text("frame.section.template")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.secondaryLabel)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                    ForEach(DeviceShowcaseTemplate.allCases) { tpl in
                        templateTile(for: tpl)
                    }
                }

                if frame.template == .heroTopTitle {
                    VStack(spacing: 8) {
                        TextField(
                            "frame.heroTitlePlaceholder",
                            text: Binding(
                                get: { model.deviceFrame.heroTitle },
                                set: { model.deviceFrame.heroTitle = $0 }
                            )
                        )
                        .textFieldStyle(.roundedBorder)
                        .submitLabel(.done)

                        TextField(
                            "frame.heroSubtitlePlaceholder",
                            text: Binding(
                                get: { model.deviceFrame.heroSubtitle },
                                set: { model.deviceFrame.heroSubtitle = $0 }
                            )
                        )
                        .textFieldStyle(.roundedBorder)
                        .submitLabel(.done)
                    }
                    .padding(.top, 2)
                }
            }
            .padding(14)
            .background(cardShape.fill(Theme.card))
            .overlay(cardShape.stroke(Theme.cardBorder(for: colorScheme), lineWidth: 0.5))
        }
    }

    private func templateTile(for tpl: DeviceShowcaseTemplate) -> some View {
        let isSelected = frame.isStudioCanvasActive && frame.template == tpl
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        return Button {
            var next = model.deviceFrame
            next.template = tpl
            if !next.isActive { next.enableFramelessBackdrop = true }
            if (tpl == .heroTopTitle || tpl == .bottomBleed || tpl == .topBleed || !next.isActive) && !next.showsBackground {
                next.showsBackground = true
            }
            model.deviceFrame = next
            onSelectionFeedback()
        } label: {
            VStack(spacing: 5) {
                Image(systemName: tpl.systemImage)
                    .font(.system(size: 16, weight: .medium))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(isSelected ? Theme.accent : Theme.body)
                    .frame(height: 22)

                Text(LocalizedStringKey(tpl.titleKey))
                    .font(.caption2.weight(isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? Theme.accent : Theme.body)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .padding(.horizontal, 6)
            .background(shape.fill(isSelected ? Theme.accent.opacity(colorScheme == .dark ? 0.22 : 0.12) : Theme.fill))
            .overlay(
                shape.strokeBorder(
                    isSelected ? Theme.accent : Theme.cardBorder(for: colorScheme),
                    lineWidth: isSelected ? 1.6 : 0.5
                )
            )
        }
        .buttonStyle(PressStyle(scale: 0.96))
    }
}

// MARK: - Studio Tab 3: Smart Long-Image Slicing & Watermark Panel

struct StudioSliceAndWatermarkPanel: View {
    @Environment(EditorModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme

    let sliceCount: Int
    var onOpenWatermarkSheet: () -> Void
    var onSelectionFeedback: () -> Void

    var body: some View {
        let cardShape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        VStack(spacing: 12) {
            // 1. Smart Long-Screenshot Slicing Card
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    IconTile(
                        systemImage: "rectangle.split.1x2.fill",
                        ground: (model.sliceOptions.isEnabled ? Theme.accent : Color.orange)
                            .opacity(colorScheme == .dark ? 0.22 : 0.12),
                        tint: model.sliceOptions.isEnabled ? Theme.accent : .orange
                    )

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text("slice.title")
                                .font(.body.weight(.medium))
                                .foregroundStyle(Theme.body)
                            if model.isLongImage && !model.sliceOptions.isEnabled {
                                Text("slice.recommendedBadge")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(.orange)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(Color.orange.opacity(0.15)))
                            } else if model.sliceOptions.isEnabled && sliceCount > 1 {
                                Text(L10n.sliceCountBadge(sliceCount))
                                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
                                    .foregroundStyle(Theme.accent)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(Theme.accent.opacity(0.15)))
                            }
                        }
                        Text("slice.subtitle")
                            .font(.caption)
                            .foregroundStyle(Theme.secondaryLabel)
                            .lineLimit(2)
                    }

                    Spacer(minLength: 4)

                    Toggle("", isOn: Binding(
                        get: { model.sliceOptions.isEnabled },
                        set: { enabled in
                            withAnimation(.snappy(duration: 0.22)) {
                                model.sliceOptions.isEnabled = enabled
                            }
                            onSelectionFeedback()
                        }
                    ))
                    .labelsHidden()
                    .tint(Theme.accent)
                }

                if model.sliceOptions.isEnabled {
                    Divider()

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(SlicePreset.allCases) { preset in
                                let selected = model.sliceOptions.preset == preset
                                Button {
                                    model.sliceOptions.preset = preset
                                    onSelectionFeedback()
                                } label: {
                                    VStack(spacing: 2) {
                                        Text(LocalizedStringKey(preset.titleKey))
                                            .font(.caption.weight(.semibold))
                                        Text(verbatim: preset.ratioBadge)
                                            .font(.system(size: 10, weight: .medium).monospacedDigit())
                                            .opacity(0.82)
                                    }
                                    .foregroundStyle(selected ? .white : Theme.body)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(selected ? Theme.accentButton : Theme.fill)
                                    )
                                }
                                .buttonStyle(PressStyle(scale: 0.95))
                            }
                        }
                    }

                    Toggle(isOn: Binding(
                        get: { model.sliceOptions.smartAvoidText },
                        set: {
                            model.sliceOptions.smartAvoidText = $0
                            onSelectionFeedback()
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("slice.smartAvoidText")
                                .font(.subheadline)
                            Text("slice.smartAvoidTextSub")
                                .font(.caption2)
                                .foregroundStyle(Theme.secondaryLabel)
                        }
                    }
                    .tint(Theme.accent)

                    Toggle("slice.pageBadge", isOn: Binding(
                        get: { model.sliceOptions.showsPageBadge },
                        set: {
                            model.sliceOptions.showsPageBadge = $0
                            onSelectionFeedback()
                        }
                    ))
                    .font(.subheadline)
                    .tint(Theme.accent)

                    Toggle("slice.frameEachSlice", isOn: Binding(
                        get: { model.sliceOptions.framesEachSlice },
                        set: {
                            model.sliceOptions.framesEachSlice = $0
                            onSelectionFeedback()
                        }
                    ))
                    .font(.subheadline)
                    .tint(Theme.accent)
                }
            }
            .padding(14)
            .background(cardShape.fill(Theme.card))
            .overlay(cardShape.stroke(Theme.cardBorder(for: colorScheme), lineWidth: 0.5))

            // 2. Anti-Theft Diagonal Watermark & Bottom Device Signature Card
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    Button(action: onOpenWatermarkSheet) {
                        HStack(spacing: 12) {
                            IconTile(
                                systemImage: "checkerboard.shield",
                                ground: (model.watermark.isActive ? Theme.accent : Color.teal)
                                    .opacity(colorScheme == .dark ? 0.22 : 0.12),
                                tint: model.watermark.isActive ? Theme.accent : .teal
                            )

                            VStack(alignment: .leading, spacing: 2) {
                                Text("export.watermarkRow")
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(Theme.body)
                                if model.watermark.isActive {
                                    Text(LocalizedStringKey(model.watermark.placement.titleKey))
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(Theme.accent)
                                        .lineLimit(1)
                                } else {
                                    Text("export.watermarkCardSub")
                                        .font(.caption)
                                        .foregroundStyle(Theme.secondaryLabel)
                                        .lineLimit(1)
                                }
                            }
                            Spacer(minLength: 4)
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)

                    Toggle("", isOn: Binding(
                        get: { model.watermark.isEnabled },
                        set: { newVal in
                            model.watermark.isEnabled = newVal
                            if newVal && model.watermark.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                model.watermark.text = L10n.text(
                                    model.watermark.placement == .bottomBadge ? "wm.preset.showcase" : "wm.preset.business"
                                )
                            }
                            onSelectionFeedback()
                        }
                    ))
                    .labelsHidden()
                    .tint(Theme.accent)

                    Button(action: onOpenWatermarkSheet) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(Theme.accent.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                }

                if model.watermark.isEnabled {
                    Picker("wm.placement", selection: Binding(
                        get: { model.watermark.placement },
                        set: { newPlacement in
                            model.watermark.placement = newPlacement
                            onSelectionFeedback()
                        }
                    )) {
                        ForEach(WatermarkOptions.Placement.allCases) { placement in
                            Text(LocalizedStringKey(placement.titleKey)).tag(placement)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
            }
            .padding(14)
            .background(cardShape.fill(Theme.card))
            .overlay(cardShape.stroke(Theme.cardBorder(for: colorScheme), lineWidth: 0.5))
        }
    }
}

// MARK: - Standalone Pushable Studio (Maintained cleanly via Shared Modular Panels)

struct DeviceFrameStudioView: View {
    enum Tab: String, CaseIterable, Identifiable {
        case model
        case backdrop
        case template

        var id: String { rawValue }
        var titleKey: String { "frame.tab.\(rawValue)" }
    }

    @Environment(EditorModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var activeTab: Tab = .model
    @State private var renderedPreview: CGImage?
    @State private var selectionFeedbackCount = 0

    private var previewAspect: CGFloat {
        let img = renderedPreview ?? model.preview
        guard img.height > 0 else { return 1 }
        return CGFloat(img.width) / CGFloat(img.height)
    }

    var body: some View {
        GeometryReader { proxy in
            let stageHeight = max(236, min(350, proxy.size.height * 0.42))

            VStack(spacing: 0) {
                let maxW = max(140, proxy.size.width - Metrics.pageInset * 2)
                let maxH = max(140, stageHeight - 36)
                let fitted = PictureFit.size(aspect: previewAspect, maxWidth: maxW, maxHeight: maxH)

                Color(colorScheme == .dark ? .secondarySystemBackground : .systemGroupedBackground)
                    .frame(maxWidth: .infinity)
                    .frame(height: stageHeight)
                    .overlay {
                        CoveredPicture(editor: model, size: fitted) { rendered in
                            renderedPreview = rendered
                        }
                        .padding(.vertical, 10)
                    }

                Divider()

                Picker("frame.sheetTitle", selection: $activeTab) {
                    ForEach(Tab.allCases) { tab in
                        Text(LocalizedStringKey(tab.titleKey)).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, Metrics.pageInset)
                .padding(.vertical, 10)
                .background(Theme.page)

                ScrollView {
                    VStack(spacing: 12) {
                        switch activeTab {
                        case .model:
                            StudioDeviceFramePanel(
                                onSelectionFeedback: { selectionFeedbackCount += 1 },
                                onJumpToBackdrop: { activeTab = .backdrop }
                            )
                        case .backdrop:
                            StudioBackdropPanel(
                                onSelectionFeedback: { selectionFeedbackCount += 1 },
                                showsAspectSection: false,
                                showsLayoutSection: false
                            )
                        case .template:
                            StudioLayoutPanel {
                                selectionFeedbackCount += 1
                            }
                        }
                    }
                    .padding(.horizontal, Metrics.pageInset)
                    .padding(.vertical, 12)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .background(Theme.page.ignoresSafeArea())
        }
        .navigationTitle("frame.sheetTitle")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if model.deviceFrame.isStudioCanvasActive {
                    Button("frame.clear") {
                        model.deviceFrame = .none
                        selectionFeedbackCount += 1
                    }
                    .tint(Theme.secondaryLabel)
                }
                Button("frame.done") {
                    dismiss()
                }
                .fontWeight(.semibold)
                .tint(Theme.accent)
            }
        }
        .sensoryFeedback(.selection, trigger: selectionFeedbackCount)
    }
}
