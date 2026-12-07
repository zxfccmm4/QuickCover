import CoreGraphics
import CoreImage
import CoreText
import Foundation
import ImageIO
import UIKit

/// Top-level framing & presentation paradigm in the Export Studio.
enum FrameMode: String, CaseIterable, Identifiable, Codable, Sendable {
    /// Raw redacted image (or soft canvas cutout when studio backdrop is active).
    case none
    /// Automatically matches screenshot resolution & aspect ratio to the best frame or card.
    case smart
    /// Sleek Xnapper / CleanShot-inspired continuous-squircle glass card with specular inner rim & dual shadow.
    case glassCard
    /// Minimalist macOS / Safari browser window header that adapts losslessly to any width or scroll length.
    case windowChrome
    /// Explicit Apple hardware enclosure (iPhone, iPad, MacBook, iMac / Studio Display, Apple Watch).
    case hardware

    var id: String { rawValue }

    var titleKey: String { "frame.mode.\(rawValue)" }

    var systemImage: String {
        switch self {
        case .none: "photo"
        case .smart: "sparkles.rectangle.stack"
        case .glassCard: "rectangle.portrait.on.rectangle.portrait.angled"
        case .windowChrome: "macwindow"
        case .hardware: "iphone"
        }
    }
}

/// Window header style when `FrameMode.windowChrome` is selected.
enum WindowChromeStyle: String, CaseIterable, Identifiable, Codable, Sendable {
    case macosLight
    case macosDark
    case safariLight
    case safariDark

    var id: String { rawValue }

    var titleKey: String { "frame.win.\(rawValue)" }

    var isDark: Bool {
        switch self {
        case .macosDark, .safariDark: true
        case .macosLight, .safariLight: false
        }
    }

    var showsAddressPill: Bool {
        switch self {
        case .safariLight, .safariDark: true
        case .macosLight, .macosDark: false
        }
    }
}

/// Top-level Apple hardware categories when `FrameMode.hardware` is active.
enum DeviceCategory: String, CaseIterable, Identifiable, Codable, Sendable {
    case none
    case iPhone
    case iPad
    case macBook
    case desktop
    case appleWatch

    var id: String { rawValue }

    var titleKey: String { "frame.cat.\(rawValue)" }

    var systemImage: String {
        switch self {
        case .none: "photo"
        case .iPhone: "iphone"
        case .iPad: "ipad"
        case .macBook: "laptopcomputer"
        case .desktop: "desktopcomputer"
        case .appleWatch: "applewatch"
        }
    }

    var models: [AppleDeviceModel] {
        AppleDeviceModel.allCases.filter { $0.category == self }
    }
}

/// Authentic, timeless Apple hardware lineup rendered via resolution-independent 5-layer optical CoreGraphics paths.
enum AppleDeviceModel: String, CaseIterable, Identifiable, Codable, Sendable {
    case iPhoneProMax
    case iPhonePro
    case iPhone
    case iPadPro13
    case iPadPro11
    case iPadMini
    case macBookPro16
    case macBookPro14
    case macBookAir
    case iMac24
    case studioDisplay
    case watchUltra
    case watchSeries

    var id: String { rawValue }

    var category: DeviceCategory {
        switch self {
        case .iPhoneProMax, .iPhonePro, .iPhone:
            .iPhone
        case .iPadPro13, .iPadPro11, .iPadMini:
            .iPad
        case .macBookPro16, .macBookPro14, .macBookAir:
            .macBook
        case .iMac24, .studioDisplay:
            .desktop
        case .watchUltra, .watchSeries:
            .appleWatch
        }
    }

    var displayName: String {
        switch self {
        case .iPhoneProMax: "iPhone Pro Max"
        case .iPhonePro: "iPhone Pro"
        case .iPhone: "iPhone"
        case .iPadPro13: "iPad Pro 13\""
        case .iPadPro11: "iPad Pro 11\""
        case .iPadMini: "iPad mini"
        case .macBookPro16: "MacBook Pro 16\""
        case .macBookPro14: "MacBook Pro 14\""
        case .macBookAir: "MacBook Air"
        case .iMac24: "iMac 24\""
        case .studioDisplay: "Studio Display"
        case .watchUltra: "Apple Watch Ultra"
        case .watchSeries: "Apple Watch"
        }
    }

    var specTag: String {
        switch self {
        case .iPhoneProMax: "6.9\" · ProMotion"
        case .iPhonePro: "6.3\" · ProMotion"
        case .iPhone: "6.1\" · Super Retina"
        case .iPadPro13: "13\" · Ultra Retina XDR"
        case .iPadPro11: "11\" · Ultra Retina XDR"
        case .iPadMini: "8.3\" · Liquid Retina"
        case .macBookPro16: "16.2\" · Liquid Retina XDR"
        case .macBookPro14: "14.2\" · Liquid Retina XDR"
        case .macBookAir: "13.6\" · Liquid Retina"
        case .iMac24: "24\" · 4.5K Retina"
        case .studioDisplay: "27\" · 5K Retina"
        case .watchUltra: "49mm · Grade 5 Titanium"
        case .watchSeries: "46mm · Wide-Angle OLED"
        }
    }

    var systemImage: String { category.systemImage }

    var availableFinishes: [DeviceFinish] {
        switch self {
        case .iPhoneProMax, .iPhonePro:
            [.blackTitanium, .naturalTitanium, .desertTitanium, .silver]
        case .iPhone:
            [.spaceBlack, .silver, .skyBlue, .mint, .rose]
        case .iPadPro13, .iPadPro11:
            [.spaceBlack, .silver]
        case .iPadMini:
            [.spaceBlack, .starlight, .skyBlue, .purple]
        case .macBookPro16, .macBookPro14:
            [.spaceBlack, .silver]
        case .macBookAir:
            [.midnight, .starlight, .silver, .skyBlue]
        case .iMac24:
            [.silver, .blue, .mint, .rose, .yellow, .orange, .purple]
        case .studioDisplay:
            [.silver]
        case .watchUltra:
            [.naturalTitanium, .blackTitanium]
        case .watchSeries:
            [.spaceBlack, .silver, .gold, .rose]
        }
    }

    /// Standard portrait width-to-height screen aspect ratio for full-screen matching.
    var nativePortraitAspect: CGFloat {
        switch self {
        case .iPhoneProMax: 1320.0 / 2868.0
        case .iPhonePro: 1206.0 / 2622.0
        case .iPhone: 1179.0 / 2556.0
        case .iPadPro13: 2064.0 / 2752.0
        case .iPadPro11: 1668.0 / 2420.0
        case .iPadMini: 1488.0 / 2266.0
        case .macBookPro16: 16.0 / 10.35
        case .macBookPro14: 14.2 / 9.24
        case .macBookAir: 16.0 / 10.4
        case .iMac24, .studioDisplay: 16.0 / 9.0
        case .watchUltra: 422.0 / 514.0
        case .watchSeries: 416.0 / 496.0
        }
    }
}

/// Hardware enclosure finishes with multi-stop metallic highlight, body, and anodized shadow tones.
enum DeviceFinish: String, CaseIterable, Identifiable, Codable, Sendable {
    case blackTitanium
    case naturalTitanium
    case desertTitanium
    case spaceBlack
    case silver
    case midnight
    case starlight
    case skyBlue
    case gold
    case blue
    case mint
    case rose
    case yellow
    case orange
    case purple

    var id: String { rawValue }

    var titleKey: String { "frame.finish.\(rawValue)" }

    var primaryRGB: (CGFloat, CGFloat, CGFloat) {
        switch self {
        case .blackTitanium: (0.17, 0.17, 0.19)
        case .naturalTitanium: (0.67, 0.65, 0.61)
        case .desertTitanium: (0.76, 0.67, 0.58)
        case .spaceBlack: (0.16, 0.17, 0.19)
        case .silver: (0.85, 0.86, 0.88)
        case .midnight: (0.15, 0.19, 0.26)
        case .starlight: (0.89, 0.86, 0.81)
        case .skyBlue: (0.68, 0.79, 0.89)
        case .gold: (0.85, 0.76, 0.59)
        case .blue: (0.42, 0.60, 0.79)
        case .mint: (0.44, 0.70, 0.63)
        case .rose: (0.87, 0.56, 0.61)
        case .yellow: (0.91, 0.80, 0.44)
        case .orange: (0.91, 0.55, 0.37)
        case .purple: (0.59, 0.55, 0.79)
        }
    }

    var highlightRGB: (CGFloat, CGFloat, CGFloat) {
        let (r, g, b) = primaryRGB
        return (min(1, r + 0.16), min(1, g + 0.16), min(1, b + 0.16))
    }

    var shadowRGB: (CGFloat, CGFloat, CGFloat) {
        let (r, g, b) = primaryRGB
        return (max(0.04, r - 0.15), max(0.04, g - 0.15), max(0.05, b - 0.15))
    }

    var cgColor: CGColor {
        let (r, g, b) = primaryRGB
        return CGColor(
            colorSpace: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            components: [r, g, b, 1]
        )!
    }
}

/// Orientation behavior for rotatable mobile devices (iPhone & iPad).
enum DeviceOrientationMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case auto
    case portrait
    case landscape

    var id: String { rawValue }
    var titleKey: String { "frame.orient.\(rawValue)" }
}

/// Clean status bar synthesis for iPhone screenshots (inspired by Picsew / CleanShot).
enum StatusBarMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case original
    case clean941

    var id: String { rawValue }
    var titleKey: String { "frame.status.\(rawValue)" }
}

/// Dynamic Island visibility on framed iPhones.
enum DynamicIslandMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case auto
    case shown
    case hidden

    var id: String { rawValue }
    var titleKey: String { "frame.island.\(rawValue)" }
}

/// Dual-layer optical shadow presets.
enum ShadowIntensity: String, CaseIterable, Identifiable, Codable, Sendable {
    case off
    case subtle
    case studio
    case deep

    var id: String { rawValue }
    var titleKey: String { "frame.shadow.\(rawValue)" }
}

/// Showcase layout templates on the studio canvas.
enum DeviceShowcaseTemplate: String, CaseIterable, Identifiable, Codable, Sendable {
    case centered
    case tiltLeft
    case tiltRight
    case perspectiveLeft
    case perspectiveRight
    case heroTopTitle
    case bottomBleed
    case topBleed
    case duoFloat

    var id: String { rawValue }

    var titleKey: String { "frame.tpl.\(rawValue)" }

    var systemImage: String {
        switch self {
        case .centered: "rectangle.portrait"
        case .tiltLeft: "rotate.left"
        case .tiltRight: "rotate.right"
        case .perspectiveLeft: "cube"
        case .perspectiveRight: "cube.fill"
        case .heroTopTitle: "textformat.size"
        case .bottomBleed: "rectangle.bottomthird.inset.filled"
        case .topBleed: "rectangle.topthird.inset.filled"
        case .duoFloat: "rectangle.on.rectangle.angled"
        }
    }
}

/// Studio canvas background engines.
enum DeviceBackdropKind: String, CaseIterable, Identifiable, Codable, Sendable {
    /// Extracts harmonious dominant colors from the screenshot into a soft multi-stop mesh wash.
    case adaptiveColor
    /// Smooth CoreImage Gaussian ambient blur without pixelation or Mach bands.
    case adaptiveBlur
    /// Curated studio gradients or custom 2/3-stop gradient mixer.
    case gradient
    /// Flat studio swatch or custom RGB color.
    case solidColor
    /// User-picked photo with smooth Gaussian blur and dim controls.
    case customImage

    var id: String { rawValue }

    var titleKey: String { "frame.bgKind.\(rawValue)" }
}

/// Geometry for preset and custom background gradients.
enum GradientDirection: String, CaseIterable, Identifiable, Codable, Sendable {
    case diagonalDown
    case diagonalUp
    case vertical
    case horizontal
    case radial

    var id: String { rawValue }

    var titleKey: String { "frame.gradDir.\(rawValue)" }

    var systemImage: String {
        switch self {
        case .diagonalDown: "arrow.down.right"
        case .diagonalUp: "arrow.up.right"
        case .vertical: "arrow.down"
        case .horizontal: "arrow.right"
        case .radial: "circle.circle"
        }
    }
}

/// Equatable wrapper holding a user-selected custom backdrop `CGImage`.
struct CustomBackdropImage: Equatable, Sendable {
    let id: UUID
    let image: CGImage

    init(id: UUID = UUID(), image: CGImage) {
        self.id = id
        self.image = image
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id
    }
}

/// Curated studio gradients.
enum DeviceGradientPreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case mist
    case ocean
    case sunset
    case aurora
    case lavender
    case peach
    case emerald
    case obsidian

    var id: String { rawValue }

    var titleKey: String { "frame.grad.\(rawValue)" }

    var stops: [(CGFloat, CGFloat, CGFloat)] {
        switch self {
        case .mist:
            [(0.90, 0.93, 0.98), (0.96, 0.94, 0.99)]
        case .ocean:
            [(0.09, 0.34, 0.72), (0.14, 0.68, 0.87)]
        case .sunset:
            [(0.98, 0.55, 0.38), (0.86, 0.27, 0.54)]
        case .aurora:
            [(0.16, 0.13, 0.42), (0.11, 0.54, 0.64), (0.28, 0.80, 0.62)]
        case .lavender:
            [(0.74, 0.66, 0.96), (0.95, 0.74, 0.88)]
        case .peach:
            [(0.99, 0.84, 0.72), (0.97, 0.67, 0.64)]
        case .emerald:
            [(0.07, 0.40, 0.38), (0.22, 0.72, 0.58)]
        case .obsidian:
            [(0.07, 0.08, 0.11), (0.16, 0.18, 0.24)]
        }
    }

    var isDark: Bool {
        switch self {
        case .obsidian, .aurora, .ocean, .emerald: true
        case .mist, .sunset, .lavender, .peach: false
        }
    }
}

/// Legacy compatibility alias retained for Codable decoding; unified aspect ratio now lives on `ExportAspectRatio`.
enum DeviceCanvasAspect: String, CaseIterable, Identifiable, Codable, Sendable {
    case auto
    case square1x1
    case portrait4x5
    case portrait3x4
    case landscape16x9
    case story9x16

    var id: String { rawValue }
    var titleKey: String { "frame.aspect.\(rawValue)" }

    var ratio: CGFloat? {
        switch self {
        case .auto: nil
        case .square1x1: 1.0
        case .portrait4x5: 4.0 / 5.0
        case .portrait3x4: 3.0 / 4.0
        case .landscape16x9: 16.0 / 9.0
        case .story9x16: 9.0 / 16.0
        }
    }
}

///Resolved concrete framing action produced by `SmartFrameMatcher` when `FrameMode.smart` is active.
enum ResolvedFrameTarget: Equatable, Sendable {
    case none
    case glassCard
    case windowChrome(WindowChromeStyle)
    case hardware(AppleDeviceModel)
}

/// Complete post-redaction framing, card/window mockup, clean status bar, studio backdrop, and shadow configuration.
struct DeviceFrameOptions: Equatable, Sendable {
    var frameMode: FrameMode = .none
    var model: AppleDeviceModel? = nil {
        didSet {
            if model != nil && frameMode != .hardware {
                frameMode = .hardware
            } else if model == nil && frameMode == .hardware {
                frameMode = enableFramelessBackdrop ? .glassCard : .none
            }
        }
    }
    var finish: DeviceFinish = .blackTitanium
    var orientation: DeviceOrientationMode = .auto
    var statusBarMode: StatusBarMode = .original
    var dynamicIslandMode: DynamicIslandMode = .auto
    var windowStyle: WindowChromeStyle = .macosLight
    var windowTitle: String = ""

    var template: DeviceShowcaseTemplate = .centered
    var heroTitle: String = ""
    var heroSubtitle: String = ""

    /// When `false` while a frame/card is active, exports a tight transparent PNG cutout without background.
    var showsBackground: Bool = true
    var backdropKind: DeviceBackdropKind = .adaptiveColor
    var gradientPreset: DeviceGradientPreset = .mist
    var solidBackgroundColor: CustomColorRGB = CustomColorRGB(red: 0.95, green: 0.96, blue: 0.98)
    var canvasAspect: DeviceCanvasAspect = .auto

    /// Subject size inside the studio canvas (`0.55...0.96`); `1 - deviceScale` controls balanced margin padding.
    var deviceScale: Double = 0.85
    /// Final pixel scale (`0.40...1.00`). `1.0` keeps 1:1 native screen pixel resolution.
    var outputScale: Double = 1.0
    var shadowIntensity: ShadowIntensity = .studio
    var showsShadow: Bool {
        get { shadowIntensity != .off }
        set { shadowIntensity = newValue ? .studio : .off }
    }

    /// Enables studio background + rounded card even when `frameMode == .none`.
    var enableFramelessBackdrop: Bool = false
    /// Corner radius ratio (`0.00...0.14`) applied on `.glassCard` or frameless backdrop.
    var framelessCornerRadius: Double = 0.042

    var usesCustomGradient: Bool = false
    var customGradientStart: CustomColorRGB = CustomColorRGB(red: 0.24, green: 0.48, blue: 0.98)
    var customGradientMid: CustomColorRGB? = nil
    var customGradientEnd: CustomColorRGB = CustomColorRGB(red: 0.88, green: 0.34, blue: 0.72)
    var gradientDirection: GradientDirection = .diagonalDown

    var customBackgroundImage: CustomBackdropImage? = nil
    var customImageBlur: Double = 0.0
    var customImageDim: Double = 0.0

    init(
        frameMode: FrameMode = .none,
        model: AppleDeviceModel? = nil,
        finish: DeviceFinish = .blackTitanium,
        orientation: DeviceOrientationMode = .auto,
        statusBarMode: StatusBarMode = .original,
        dynamicIslandMode: DynamicIslandMode = .auto,
        windowStyle: WindowChromeStyle = .macosLight,
        windowTitle: String = "",
        template: DeviceShowcaseTemplate = .centered,
        heroTitle: String = "",
        heroSubtitle: String = "",
        showsBackground: Bool = true,
        backdropKind: DeviceBackdropKind = .adaptiveColor,
        gradientPreset: DeviceGradientPreset = .mist,
        solidBackgroundColor: CustomColorRGB = CustomColorRGB(red: 0.95, green: 0.96, blue: 0.98),
        canvasAspect: DeviceCanvasAspect = .auto,
        deviceScale: Double = 0.85,
        outputScale: Double = 1.0,
        shadowIntensity: ShadowIntensity = .studio,
        enableFramelessBackdrop: Bool = false,
        framelessCornerRadius: Double = 0.042
    ) {
        if let model {
            self.frameMode = .hardware
            self.model = model
        } else {
            self.frameMode = frameMode
            self.model = nil
        }
        self.finish = finish
        self.orientation = orientation
        self.statusBarMode = statusBarMode
        self.dynamicIslandMode = dynamicIslandMode
        self.windowStyle = windowStyle
        self.windowTitle = windowTitle
        self.template = template
        self.heroTitle = heroTitle
        self.heroSubtitle = heroSubtitle
        self.showsBackground = showsBackground
        self.backdropKind = backdropKind
        self.gradientPreset = gradientPreset
        self.solidBackgroundColor = solidBackgroundColor
        self.canvasAspect = canvasAspect
        self.deviceScale = deviceScale
        self.outputScale = outputScale
        self.shadowIntensity = shadowIntensity
        self.enableFramelessBackdrop = enableFramelessBackdrop
        self.framelessCornerRadius = framelessCornerRadius
    }

    /// True when any visible enclosure/card/window/smart mockup is active.
    var isActive: Bool {
        switch frameMode {
        case .smart, .glassCard, .windowChrome:
            true
        case .hardware:
            model != nil
        case .none:
            false
        }
    }

    /// True whenever any mockup OR studio backdrop is enabled.
    var isStudioCanvasActive: Bool {
        isActive || enableFramelessBackdrop
    }

    var category: DeviceCategory {
        guard frameMode == .hardware, let model else { return .none }
        return model.category
    }

    /// Transparent cutout without studio background requires PNG alpha preservation.
    var needsPNG: Bool {
        isStudioCanvasActive && !showsBackground
    }

    /// Resolves the concrete mockup target for a given input pixel size.
    func resolvedTarget(for screenSize: CGSize) -> ResolvedFrameTarget {
        switch frameMode {
        case .none:
            return enableFramelessBackdrop ? .glassCard : .none
        case .glassCard:
            return .glassCard
        case .windowChrome:
            return .windowChrome(windowStyle)
        case .hardware:
            if let model { return .hardware(model) }
            return enableFramelessBackdrop ? .glassCard : .none
        case .smart:
            return DeviceFrameRenderer.smartMatch(for: screenSize)
        }
    }

    /// Guarantees the chosen finish is valid for the active Apple device model.
    func resolvedFinish(for targetModel: AppleDeviceModel?) -> DeviceFinish {
        guard let targetModel else { return finish }
        let allowed = targetModel.availableFinishes
        if allowed.contains(finish) { return finish }
        return allowed.first ?? .silver
    }

    var resolvedFinish: DeviceFinish {
        resolvedFinish(for: model)
    }

    /// Active gradient RGB stops.
    var activeGradientStops: [(CGFloat, CGFloat, CGFloat)] {
        if usesCustomGradient {
            var stops: [(CGFloat, CGFloat, CGFloat)] = [customGradientStart.rgba]
            if let mid = customGradientMid {
                stops.append(mid.rgba)
            }
            stops.append(customGradientEnd.rgba)
            return stops
        }
        return gradientPreset.stops
    }

    /// Estimates whether the rendered background is dark so captions and badges choose high contrast.
    var hasDarkBackground: Bool {
        guard showsBackground else { return false }
        switch backdropKind {
        case .gradient:
            if usesCustomGradient {
                let stops = activeGradientStops
                let avgLuma = stops.reduce(0.0) {
                    $0 + (0.299 * Double($1.0) + 0.587 * Double($1.1) + 0.114 * Double($1.2))
                } / Double(max(stops.count, 1))
                return avgLuma < 0.50
            }
            return gradientPreset.isDark
        case .solidColor:
            let luma = 0.299 * solidBackgroundColor.red + 0.587 * solidBackgroundColor.green + 0.114 * solidBackgroundColor.blue
            return luma < 0.48
        case .customImage:
            if let img = customBackgroundImage?.image {
                return DeviceFrameRenderer.averageLuminance(of: img) * (1.0 - min(max(customImageDim, 0), 0.7)) < 0.48
            }
            return customImageDim >= 0.22
        case .adaptiveColor, .adaptiveBlur:
            return false
        }
    }

    static let none = DeviceFrameOptions()

    /// 18-swatch studio color palette across neutrals, soft pastels, and rich studio tones.
    static let solidSwatches: [CustomColorRGB] = [
        CustomColorRGB(red: 1.00, green: 1.00, blue: 1.00),
        CustomColorRGB(red: 0.95, green: 0.96, blue: 0.98),
        CustomColorRGB(red: 0.94, green: 0.91, blue: 0.86),
        CustomColorRGB(red: 0.85, green: 0.87, blue: 0.90),
        CustomColorRGB(red: 0.15, green: 0.16, blue: 0.19),
        CustomColorRGB(red: 0.05, green: 0.05, blue: 0.07),
        CustomColorRGB(red: 0.86, green: 0.93, blue: 1.00),
        CustomColorRGB(red: 0.91, green: 0.87, blue: 0.99),
        CustomColorRGB(red: 0.99, green: 0.88, blue: 0.91),
        CustomColorRGB(red: 0.99, green: 0.95, blue: 0.82),
        CustomColorRGB(red: 0.85, green: 0.95, blue: 0.88),
        CustomColorRGB(red: 0.83, green: 0.95, blue: 0.94),
        CustomColorRGB(red: 0.05, green: 0.48, blue: 0.98),
        CustomColorRGB(red: 0.35, green: 0.34, blue: 0.84),
        CustomColorRGB(red: 0.69, green: 0.32, blue: 0.87),
        CustomColorRGB(red: 0.96, green: 0.24, blue: 0.42),
        CustomColorRGB(red: 0.98, green: 0.47, blue: 0.22),
        CustomColorRGB(red: 0.11, green: 0.66, blue: 0.48),
    ]

    static let customGradientRecipes: [(CustomColorRGB, CustomColorRGB?, CustomColorRGB)] = [
        (CustomColorRGB(red: 0.24, green: 0.48, blue: 0.98), CustomColorRGB(red: 0.66, green: 0.38, blue: 0.95), CustomColorRGB(red: 0.97, green: 0.38, blue: 0.66)),
        (CustomColorRGB(red: 0.09, green: 0.72, blue: 0.68), nil, CustomColorRGB(red: 0.16, green: 0.35, blue: 0.88)),
        (CustomColorRGB(red: 0.99, green: 0.74, blue: 0.48), CustomColorRGB(red: 0.98, green: 0.45, blue: 0.56), CustomColorRGB(red: 0.64, green: 0.34, blue: 0.88)),
        (CustomColorRGB(red: 0.93, green: 0.95, blue: 1.00), nil, CustomColorRGB(red: 0.84, green: 0.89, blue: 0.98)),
        (CustomColorRGB(red: 0.07, green: 0.09, blue: 0.16), CustomColorRGB(red: 0.15, green: 0.24, blue: 0.46), CustomColorRGB(red: 0.09, green: 0.44, blue: 0.52)),
        (CustomColorRGB(red: 0.99, green: 0.89, blue: 0.92), CustomColorRGB(red: 0.95, green: 0.91, blue: 0.99), CustomColorRGB(red: 0.86, green: 0.95, blue: 0.99)),
    ]
}

extension DeviceFrameOptions: Codable {
    private enum CodingKeys: String, CodingKey {
        case frameMode, model, finish, orientation, statusBarMode, dynamicIslandMode
        case windowStyle, windowTitle
        case template, heroTitle, heroSubtitle
        case showsBackground, backdropKind, gradientPreset, solidBackgroundColor
        case canvasAspect, deviceScale, outputScale, shadowIntensity
        case enableFramelessBackdrop, framelessCornerRadius
        case usesCustomGradient, customGradientStart, customGradientMid, customGradientEnd, gradientDirection
        case customImageBlur, customImageDim
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let decodedModel = try c.decodeIfPresent(AppleDeviceModel.self, forKey: .model)
        let decodedMode = try c.decodeIfPresent(FrameMode.self, forKey: .frameMode)
        if let decodedModel {
            model = decodedModel
            frameMode = .hardware
        } else {
            model = nil
            frameMode = decodedMode ?? .none
        }
        finish = try c.decodeIfPresent(DeviceFinish.self, forKey: .finish) ?? .blackTitanium
        orientation = try c.decodeIfPresent(DeviceOrientationMode.self, forKey: .orientation) ?? .auto
        statusBarMode = try c.decodeIfPresent(StatusBarMode.self, forKey: .statusBarMode) ?? .original
        dynamicIslandMode = try c.decodeIfPresent(DynamicIslandMode.self, forKey: .dynamicIslandMode) ?? .auto
        windowStyle = try c.decodeIfPresent(WindowChromeStyle.self, forKey: .windowStyle) ?? .macosLight
        windowTitle = try c.decodeIfPresent(String.self, forKey: .windowTitle) ?? ""
        template = try c.decodeIfPresent(DeviceShowcaseTemplate.self, forKey: .template) ?? .centered
        heroTitle = try c.decodeIfPresent(String.self, forKey: .heroTitle) ?? ""
        heroSubtitle = try c.decodeIfPresent(String.self, forKey: .heroSubtitle) ?? ""
        showsBackground = try c.decodeIfPresent(Bool.self, forKey: .showsBackground) ?? true
        backdropKind = try c.decodeIfPresent(DeviceBackdropKind.self, forKey: .backdropKind) ?? .adaptiveColor
        gradientPreset = try c.decodeIfPresent(DeviceGradientPreset.self, forKey: .gradientPreset) ?? .mist
        solidBackgroundColor = try c.decodeIfPresent(CustomColorRGB.self, forKey: .solidBackgroundColor)
            ?? CustomColorRGB(red: 0.95, green: 0.96, blue: 0.98)
        canvasAspect = try c.decodeIfPresent(DeviceCanvasAspect.self, forKey: .canvasAspect) ?? .auto
        deviceScale = try c.decodeIfPresent(Double.self, forKey: .deviceScale) ?? 0.85
        outputScale = try c.decodeIfPresent(Double.self, forKey: .outputScale) ?? 1.0
        shadowIntensity = try c.decodeIfPresent(ShadowIntensity.self, forKey: .shadowIntensity) ?? .studio
        enableFramelessBackdrop = try c.decodeIfPresent(Bool.self, forKey: .enableFramelessBackdrop) ?? false
        framelessCornerRadius = try c.decodeIfPresent(Double.self, forKey: .framelessCornerRadius) ?? 0.042
        usesCustomGradient = try c.decodeIfPresent(Bool.self, forKey: .usesCustomGradient) ?? false
        customGradientStart = try c.decodeIfPresent(CustomColorRGB.self, forKey: .customGradientStart)
            ?? CustomColorRGB(red: 0.24, green: 0.48, blue: 0.98)
        customGradientMid = try c.decodeIfPresent(CustomColorRGB.self, forKey: .customGradientMid)
        customGradientEnd = try c.decodeIfPresent(CustomColorRGB.self, forKey: .customGradientEnd)
            ?? CustomColorRGB(red: 0.88, green: 0.34, blue: 0.72)
        gradientDirection = try c.decodeIfPresent(GradientDirection.self, forKey: .gradientDirection) ?? .diagonalDown
        customBackgroundImage = nil
        customImageBlur = try c.decodeIfPresent(Double.self, forKey: .customImageBlur) ?? 0.0
        customImageDim = try c.decodeIfPresent(Double.self, forKey: .customImageDim) ?? 0.0
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(frameMode, forKey: .frameMode)
        try c.encodeIfPresent(model, forKey: .model)
        try c.encode(finish, forKey: .finish)
        try c.encode(orientation, forKey: .orientation)
        try c.encode(statusBarMode, forKey: .statusBarMode)
        try c.encode(dynamicIslandMode, forKey: .dynamicIslandMode)
        try c.encode(windowStyle, forKey: .windowStyle)
        try c.encode(windowTitle, forKey: .windowTitle)
        try c.encode(template, forKey: .template)
        try c.encode(heroTitle, forKey: .heroTitle)
        try c.encode(heroSubtitle, forKey: .heroSubtitle)
        try c.encode(showsBackground, forKey: .showsBackground)
        try c.encode(backdropKind, forKey: .backdropKind)
        try c.encode(gradientPreset, forKey: .gradientPreset)
        try c.encode(solidBackgroundColor, forKey: .solidBackgroundColor)
        try c.encode(canvasAspect, forKey: .canvasAspect)
        try c.encode(deviceScale, forKey: .deviceScale)
        try c.encode(outputScale, forKey: .outputScale)
        try c.encode(shadowIntensity, forKey: .shadowIntensity)
        try c.encode(enableFramelessBackdrop, forKey: .enableFramelessBackdrop)
        try c.encode(framelessCornerRadius, forKey: .framelessCornerRadius)
        try c.encode(usesCustomGradient, forKey: .usesCustomGradient)
        try c.encode(customGradientStart, forKey: .customGradientStart)
        try c.encodeIfPresent(customGradientMid, forKey: .customGradientMid)
        try c.encode(customGradientEnd, forKey: .customGradientEnd)
        try c.encode(gradientDirection, forKey: .gradientDirection)
        try c.encode(customImageBlur, forKey: .customImageBlur)
        try c.encode(customImageDim, forKey: .customImageDim)
    }
}

/// Resolution-independent 1:1 optical mockup & studio backdrop compositor built on CoreGraphics + CoreImage.
/// Anchors enclosure dimensions strictly to the input screenshot's native pixels so Retina text and masks
/// never downscale or blur, while supporting continuous-squircle Apple hardware frames, Glass Cards,
/// macOS/Safari windows, `9:41` status bar normalization, lossless long-screenshot extension, and true Gaussian/Mesh backdrops.
enum DeviceFrameRenderer {

    private static let sRGB = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false, .workingColorSpace: sRGB])

    /// Safe upper hardware bitmap bounds preserving 1:1 width on long stitched screenshots.
    private static let maxCanvasDimension: CGFloat = 20_000
    private static let maxCanvasPixels: CGFloat = 36_000_000

    // MARK: - Smart Frame Matcher

    /// Inspects pixel dimensions & aspect ratio to pick the most natural mockup without distorting partial crops.
    static func smartMatch(for size: CGSize) -> ResolvedFrameTarget {
        let w = max(size.width, 1)
        let h = max(size.height, 1)
        let shortSide = min(w, h)
        let longSide = max(w, h)
        let portraitRatio = shortSide / longSide // in 0...1

        // 1. Apple Watch screenshots (strictly portrait OLED watch face sizes ~312×390 up to ~460×560)
        if h > w && (310...470).contains(w) && (380...580).contains(h) && (0.78...0.86).contains(portraitRatio) {
            return .hardware(h >= 500 ? .watchUltra : .watchSeries)
        }

        // 2. Full-screen iPhone screenshots (portrait or landscape, ratio ~0.45...0.475)
        if (0.445...0.480).contains(portraitRatio) {
            if shortSide >= 1260 {
                return .hardware(.iPhoneProMax)
            } else if shortSide >= 1195 {
                return .hardware(.iPhonePro)
            } else {
                return .hardware(.iPhone)
            }
        }

        // 3. Tall stitched long screenshots (height / width > 2.25)
        if h / w > 2.25 {
            // Standard mobile screenshot widths look great inside an extended iPhone Pro frame;
            // arbitrary narrow/cropped strips look cleaner as a sleek Glass Card.
            let commonPhoneWidths: [CGFloat] = [750, 828, 1080, 1125, 1170, 1179, 1206, 1242, 1284, 1290, 1320]
            let isPhoneWidth = commonPhoneWidths.contains { abs($0 - w) <= 18 }
            if isPhoneWidth {
                return .hardware(w >= 1260 ? .iPhoneProMax : .iPhonePro)
            }
            return .glassCard
        }

        // 4. Full-screen iPad screenshots (~3:4 or ~0.68...0.76, high resolution)
        if (0.68...0.765).contains(portraitRatio) && longSide >= 1800 {
            if longSide >= 2600 { return .hardware(.iPadPro13) }
            if longSide >= 2300 { return .hardware(.iPadPro11) }
            return .hardware(.iPadMini)
        }

        // 5. Desktop / MacBook wide full-screen captures (landscape ~16:10 or 16:9, >= 1440px wide)
        if w > h * 1.45 && w <= h * 1.85 && w >= 1440 {
            if abs((w / h) - 1.60) < 0.08 {
                return .hardware(w >= 3000 ? .macBookPro16 : .macBookPro14)
            }
            return .windowChrome(.macosLight)
        }

        // 6. Partial / cropped screenshots (chat snippets, order cards, receipts) -> Sleek Glass Card!
        return .glassCard
    }

    // MARK: - Main Entry Point

    static func render(
        screen: CGImage,
        options: DeviceFrameOptions,
        watermark: WatermarkOptions = .off,
        targetAspectOverride: CGFloat? = nil
    ) -> CGImage {
        let screenSize = CGSize(width: screen.width, height: screen.height)
        let target = options.resolvedTarget(for: screenSize)

        let cutout: CGImage
        let modelName: String?
        switch target {
        case .none:
            return options.outputScale < 0.995 ? scaleImage(screen, factor: options.outputScale) : screen
        case .glassCard:
            cutout = renderGlassCardCutout(
                screen: screen,
                cornerRatio: options.framelessCornerRadius,
                onDarkBackdrop: options.hasDarkBackground
            )
            modelName = nil
        case .windowChrome(let style):
            cutout = renderWindowChromeCutout(
                screen: screen,
                style: style,
                title: options.windowTitle
            )
            modelName = nil
        case .hardware(let hwModel):
            let finish = options.resolvedFinish(for: hwModel)
            cutout = renderHardwareCutout(
                screen: screen,
                model: hwModel,
                finish: finish,
                orientation: options.orientation,
                statusBarMode: options.statusBarMode,
                dynamicIslandMode: options.dynamicIslandMode
            )
            modelName = hwModel.displayName
        }

        return composeFinalCanvas(
            cutout: cutout,
            screen: screen,
            modelName: modelName,
            options: options,
            watermark: watermark,
            targetAspectOverride: targetAspectOverride
        )
    }

    // MARK: - Stage 1A: Sleek Glass Card & Window Chrome Cutouts (1:1 Native Fidelity)

    private static func renderGlassCardCutout(
        screen: CGImage,
        cornerRatio: Double,
        onDarkBackdrop: Bool
    ) -> CGImage {
        let (outW, outH) = clampedNativeSize(width: CGFloat(screen.width), height: CGFloat(screen.height), minShortSide: 0)
        guard let ctx = CGImage.rgbaContext(width: outW, height: outH) else { return screen }
        ctx.clear(CGRect(x: 0, y: 0, width: outW, height: outH))

        let rect = CGRect(x: 0, y: 0, width: CGFloat(outW), height: CGFloat(outH))
        let ratio = CGFloat(min(max(cornerRatio, 0.0), 0.14))
        let shortSide = min(rect.width, rect.height)
        let radius = ratio > 0.001 ? min(shortSide * ratio, max(18, shortSide * 0.14)) : 0
        let squircle = continuousRoundedPath(rect: rect, cornerRadius: radius)

        ctx.saveGState()
        ctx.addPath(squircle)
        ctx.clip()
        ctx.interpolationQuality = .high
        ctx.draw(screen, in: rect)

        // Subtle 1.5px glass inner specular highlight rim so card edges feel tactile on any backdrop.
        if radius > 1 {
            let rimWidth = max(1.5, min(3.0, shortSide * 0.0022))
            let insetRect = rect.insetBy(dx: rimWidth * 0.5, dy: rimWidth * 0.5)
            let rimPath = continuousRoundedPath(rect: insetRect, cornerRadius: max(0, radius - rimWidth * 0.5))
            ctx.addPath(rimPath)
            ctx.setLineWidth(rimWidth)
            let rimAlpha: CGFloat = onDarkBackdrop ? 0.24 : 0.42
            ctx.setStrokeColor(rgbColor((1, 1, 1), alpha: rimAlpha))
            ctx.strokePath()

            let outerStroke = continuousRoundedPath(rect: rect.insetBy(dx: 0.5, dy: 0.5), cornerRadius: max(0, radius - 0.5))
            ctx.addPath(outerStroke)
            ctx.setLineWidth(1.0)
            ctx.setStrokeColor(rgbColor((0, 0, 0), alpha: onDarkBackdrop ? 0.35 : 0.09))
            ctx.strokePath()
        }
        ctx.restoreGState()

        return ctx.makeImage() ?? screen
    }

    private static func renderWindowChromeCutout(
        screen: CGImage,
        style: WindowChromeStyle,
        title: String
    ) -> CGImage {
        let minW: CGFloat = screen.width < 720 ? 960 : CGFloat(screen.width)
        let scale0 = minW / max(CGFloat(screen.width), 1)
        let rawW = (CGFloat(screen.width) * scale0).rounded()
        let rawScreenH = (CGFloat(screen.height) * scale0).rounded()

        let barH = max(44, min(76, (min(rawW, 1600) * (style.showsAddressPill ? 0.056 : 0.044)).rounded()))
        let totalRawH = rawScreenH + barH
        let (outW, outH) = clampedNativeSize(width: rawW, height: totalRawH, minShortSide: 0)
        let finalScale = CGFloat(outW) / max(rawW, 1)
        let finalBarH = (barH * finalScale).rounded()
        let finalScreenH = max(16, CGFloat(outH) - finalBarH)

        guard let ctx = CGImage.rgbaContext(width: outW, height: outH) else { return screen }
        ctx.clear(CGRect(x: 0, y: 0, width: outW, height: outH))

        let fullRect = CGRect(x: 0, y: 0, width: CGFloat(outW), height: CGFloat(outH))
        let radius = max(14, min(28, min(fullRect.width, 1400) * 0.018))
        let outerPath = continuousRoundedPath(rect: fullRect, cornerRadius: radius)

        ctx.saveGState()
        ctx.addPath(outerPath)
        ctx.clip()

        // 1. Draw screenshot content in lower region (CG coordinates: y = 0..<finalScreenH)
        let contentRect = CGRect(x: 0, y: 0, width: CGFloat(outW), height: finalScreenH)
        ctx.interpolationQuality = .high
        ctx.draw(screen, in: contentRect)

        // 2. Draw macOS / Safari Window Titlebar at top (y = finalScreenH..<outH)
        let barRect = CGRect(x: 0, y: finalScreenH, width: CGFloat(outW), height: finalBarH)
        let barTopRGB: (CGFloat, CGFloat, CGFloat) = style.isDark ? (0.16, 0.17, 0.19) : (0.965, 0.968, 0.976)
        let barBotRGB: (CGFloat, CGFloat, CGFloat) = style.isDark ? (0.13, 0.14, 0.16) : (0.925, 0.930, 0.942)
        if let grad = CGGradient(
            colorsSpace: sRGB,
            colors: [rgbColor(barTopRGB), rgbColor(barBotRGB)] as CFArray,
            locations: [0.0, 1.0]
        ) {
            ctx.drawLinearGradient(
                grad,
                start: CGPoint(x: barRect.midX, y: barRect.maxY),
                end: CGPoint(x: barRect.midX, y: barRect.minY),
                options: []
            )
        }

        // Crisp 1px bottom hairline divider under window bar
        let sepH = max(1.0, finalBarH * 0.022)
        ctx.setFillColor(style.isDark ? rgbColor((1, 1, 1), alpha: 0.09) : rgbColor((0, 0, 0), alpha: 0.10))
        ctx.fill(CGRect(x: 0, y: finalScreenH, width: CGFloat(outW), height: sepH))

        // Standard macOS traffic lights (#FF5F56, #FFBD2E, #27C93F)
        let dotD = max(11, (finalBarH * 0.27).rounded())
        let dotGap = (dotD * 0.68).rounded()
        let startX = (finalBarH * 0.42).rounded()
        let dotY = barRect.midY - dotD / 2
        let lights: [((CGFloat, CGFloat, CGFloat), (CGFloat, CGFloat, CGFloat))] = [
            ((1.00, 0.373, 0.337), (0.88, 0.26, 0.23)),
            ((1.00, 0.741, 0.180), (0.87, 0.61, 0.10)),
            ((0.153, 0.788, 0.247), (0.10, 0.65, 0.17)),
        ]
        for (idx, pair) in lights.enumerated() {
            let x = startX + CGFloat(idx) * (dotD + dotGap)
            let r = CGRect(x: x, y: dotY, width: dotD, height: dotD)
            ctx.setFillColor(rgbColor(pair.0))
            ctx.fillEllipse(in: r)
            ctx.setStrokeColor(rgbColor(pair.1, alpha: 0.65))
            ctx.setLineWidth(max(1.0, dotD * 0.07))
            ctx.strokeEllipse(in: r.insetBy(dx: 0.5, dy: 0.5))
        }

        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if style.showsAddressPill {
            let pillW = min(CGFloat(outW) * 0.46, max(finalBarH * 4.5, CGFloat(outW) * 0.34))
            let pillH = (finalBarH * 0.58).rounded()
            let pillRect = CGRect(x: barRect.midX - pillW / 2, y: barRect.midY - pillH / 2, width: pillW, height: pillH)
            let pillPath = continuousRoundedPath(rect: pillRect, cornerRadius: pillH * 0.34)
            ctx.saveGState()
            ctx.addPath(pillPath)
            ctx.setFillColor(style.isDark ? rgbColor((0.08, 0.09, 0.11), alpha: 0.85) : rgbColor((1, 1, 1), alpha: 0.92))
            ctx.fillPath()
            ctx.addPath(pillPath)
            ctx.setStrokeColor(style.isDark ? rgbColor((1, 1, 1), alpha: 0.10) : rgbColor((0, 0, 0), alpha: 0.08))
            ctx.setLineWidth(1.0)
            ctx.strokePath()
            ctx.restoreGState()

            let displayLabel = cleanTitle.isEmpty ? "quickcover.local" : cleanTitle
            drawCenteredSingleLine(
                displayLabel,
                in: ctx,
                center: CGPoint(x: pillRect.midX, y: pillRect.midY),
                fontSize: max(11, pillH * 0.46),
                weight: .medium,
                color: style.isDark ? UIColor.white.withAlphaComponent(0.75) : UIColor(white: 0.25, alpha: 0.85)
            )
        } else if !cleanTitle.isEmpty {
            drawCenteredSingleLine(
                cleanTitle,
                in: ctx,
                center: CGPoint(x: barRect.midX, y: barRect.midY),
                fontSize: max(12, finalBarH * 0.33),
                weight: .semibold,
                color: style.isDark ? UIColor.white.withAlphaComponent(0.82) : UIColor(white: 0.20, alpha: 0.85)
            )
        }

        // Window outer border highlight
        let borderRect = fullRect.insetBy(dx: 0.75, dy: 0.75)
        ctx.addPath(continuousRoundedPath(rect: borderRect, cornerRadius: max(0, radius - 0.75)))
        ctx.setLineWidth(1.5)
        ctx.setStrokeColor(style.isDark ? rgbColor((1, 1, 1), alpha: 0.18) : rgbColor((0, 0, 0), alpha: 0.11))
        ctx.strokePath()
        ctx.restoreGState()

        return ctx.makeImage() ?? screen
    }

    // MARK: - Stage 1B: 5-Layer Continuous-Squircle Apple Hardware Enclosures

    private static func renderHardwareCutout(
        screen: CGImage,
        model: AppleDeviceModel,
        finish: DeviceFinish,
        orientation: DeviceOrientationMode,
        statusBarMode: StatusBarMode,
        dynamicIslandMode: DynamicIslandMode
    ) -> CGImage {
        let isLandscape: Bool = switch orientation {
        case .portrait: false
        case .landscape: true
        case .auto: screen.width > Int(Double(screen.height) * 1.06)
        }

        switch model {
        case .iPhoneProMax:
            return renderOpticalIPhone(
                screen: screen, finish: finish, isLandscape: isLandscape,
                bezelRatio: 0.025, rimRatio: 0.0115, cornerRatio: 0.156,
                islandWidthRatio: 0.285, statusBarMode: statusBarMode, dynamicIslandMode: dynamicIslandMode
            )
        case .iPhonePro:
            return renderOpticalIPhone(
                screen: screen, finish: finish, isLandscape: isLandscape,
                bezelRatio: 0.027, rimRatio: 0.012, cornerRatio: 0.158,
                islandWidthRatio: 0.295, statusBarMode: statusBarMode, dynamicIslandMode: dynamicIslandMode
            )
        case .iPhone:
            return renderOpticalIPhone(
                screen: screen, finish: finish, isLandscape: isLandscape,
                bezelRatio: 0.034, rimRatio: 0.013, cornerRatio: 0.155,
                islandWidthRatio: 0.305, statusBarMode: statusBarMode, dynamicIslandMode: dynamicIslandMode
            )
        case .iPadPro13:
            return renderOpticalIPad(
                screen: screen, finish: finish, isLandscape: isLandscape,
                portraitAspect: model.nativePortraitAspect, bezelRatio: 0.034, cornerRatio: 0.056
            )
        case .iPadPro11:
            return renderOpticalIPad(
                screen: screen, finish: finish, isLandscape: isLandscape,
                portraitAspect: model.nativePortraitAspect, bezelRatio: 0.038, cornerRatio: 0.060
            )
        case .iPadMini:
            return renderOpticalIPad(
                screen: screen, finish: finish, isLandscape: isLandscape,
                portraitAspect: model.nativePortraitAspect, bezelRatio: 0.050, cornerRatio: 0.076
            )
        case .macBookPro16:
            return renderOpticalMacBook(screen: screen, finish: finish, aspect: 16.0 / 10.35, hasNotch: true, isThinAir: false)
        case .macBookPro14:
            return renderOpticalMacBook(screen: screen, finish: finish, aspect: 14.2 / 9.24, hasNotch: true, isThinAir: false)
        case .macBookAir:
            return renderOpticalMacBook(screen: screen, finish: finish, aspect: 16.0 / 10.4, hasNotch: true, isThinAir: true)
        case .iMac24:
            return renderOpticalIMac24(screen: screen, finish: finish)
        case .studioDisplay:
            return renderOpticalStudioDisplay(screen: screen)
        case .watchUltra:
            return renderOpticalWatchUltra(screen: screen, finish: finish)
        case .watchSeries:
            return renderOpticalWatchSeries(screen: screen, finish: finish)
        }
    }

    private static func renderOpticalIPhone(
        screen: CGImage,
        finish: DeviceFinish,
        isLandscape: Bool,
        bezelRatio: CGFloat,
        rimRatio: CGFloat,
        cornerRatio: CGFloat,
        islandWidthRatio: CGFloat,
        statusBarMode: StatusBarMode,
        dynamicIslandMode: DynamicIslandMode
    ) -> CGImage {
        let sW = CGFloat(max(screen.width, 1))
        let sH = CGFloat(max(screen.height, 1))

        // Preserve 1:1 native pixel width (upscaling small thumbnails cleanly to >= 1080px short side so bezels stay razor-sharp).
        let rawShort = isLandscape ? sH : sW
        let minShort: CGFloat = 1080
        var scale: CGFloat = rawShort < minShort ? (minShort / rawShort) : 1.0

        // Determine screen aperture dimensions:
        // - Standard or tall stitched screenshots adapt height seamlessly without cropping a single pixel.
        // - Extremely short cropped snippets inside an iPhone frame maintain at least a realistic 1.55x phone body
        //   with seamless edge-sampled background extension instead of ugly fake wallpaper!
        var dispW = sW * scale
        var dispH = sH * scale
        if !isLandscape {
            let minPhoneH = dispW * 1.95
            if dispH < minPhoneH {
                dispH = minPhoneH
            }
        } else {
            let minPhoneW = dispH * 1.95
            if dispW < minPhoneW {
                dispW = minPhoneW
            }
        }

        // Add clean safe-area status bar extension when `clean941` is requested on a tight-cropped or long screenshot
        // whose top strip already contains dense foreground content, preventing Dynamic Island from covering text!
        let wantsCleanStatusBar = !isLandscape && statusBarMode == .clean941
        let statusStripRatio: CGFloat = 0.052
        let needsTopBarExtension = wantsCleanStatusBar && topStripHasDenseContent(screen)
        if needsTopBarExtension {
            dispH += (dispW * statusStripRatio).rounded()
        }

        let refShort = min(dispW, dispH)
        let bezel = max(14, (refShort * bezelRatio).rounded())
        let rim = max(8, (refShort * rimRatio).rounded())
        let chamfer = max(2, (rim * 0.24).rounded())

        let maxAllowedLong = maxCanvasDimension - (bezel + rim) * 2 - 40
        if max(dispW, dispH) > maxAllowedLong {
            let shrink = maxAllowedLong / max(dispW, dispH)
            dispW = (dispW * shrink).rounded()
            dispH = (dispH * shrink).rounded()
            scale *= shrink
        }
        if dispW * dispH > maxCanvasPixels * 0.85 {
            let shrink = sqrt((maxCanvasPixels * 0.85) / (dispW * dispH))
            dispW = (dispW * shrink).rounded()
            dispH = (dispH * shrink).rounded()
            scale *= shrink
        }

        dispW = max(64, dispW.rounded())
        dispH = max(64, dispH.rounded())

        let finalRefShort = min(dispW, dispH)
        let finalBezel = max(12, (finalRefShort * bezelRatio).rounded())
        let finalRim = max(6, (finalRefShort * rimRatio).rounded())
        let bodyW = dispW + (finalBezel + finalRim) * 2
        let bodyH = dispH + (finalBezel + finalRim) * 2

        let btnThickness = max(5, (finalRim * 0.58).rounded())
        let padX: CGFloat = isLandscape ? 12 : (btnThickness + 8)
        let padY: CGFloat = isLandscape ? (btnThickness + 8) : 12

        let canvasW = Int(bodyW + padX * 2)
        let canvasH = Int(bodyH + padY * 2)
        guard let ctx = CGImage.rgbaContext(width: canvasW, height: canvasH) else { return screen }
        ctx.clear(CGRect(x: 0, y: 0, width: canvasW, height: canvasH))

        let bodyRect = CGRect(x: padX, y: padY, width: bodyW, height: bodyH)
        let outerRadius = finalRefShort * cornerRatio
        let innerBezelRect = bodyRect.insetBy(dx: finalRim, dy: finalRim)
        let innerBezelRadius = max(20, outerRadius - finalRim)
        let screenRect = innerBezelRect.insetBy(dx: finalBezel, dy: finalBezel)
        let screenRadius = max(16, innerBezelRadius - finalBezel)

        // Layer 1: Physical Side Buttons anchored strictly to `finalRefShort` from the top/left corner
        // so even a 10,000px long screenshot keeps realistic un-stretched titanium buttons at the top!
        if !isLandscape {
            let actionTop = bodyRect.maxY - finalRefShort * 0.36
            let vol1Top = bodyRect.maxY - finalRefShort * 0.52
            let vol2Top = bodyRect.maxY - finalRefShort * 0.69
            let powerTop = bodyRect.maxY - finalRefShort * 0.60
            drawMachinedSideButton(
                in: ctx,
                rect: CGRect(x: bodyRect.minX - btnThickness * 0.78, y: actionTop, width: btnThickness * 1.2, height: finalRefShort * 0.072),
                finish: finish, vertical: true
            )
            drawMachinedSideButton(
                in: ctx,
                rect: CGRect(x: bodyRect.minX - btnThickness * 0.78, y: vol1Top, width: btnThickness * 1.2, height: finalRefShort * 0.132),
                finish: finish, vertical: true
            )
            drawMachinedSideButton(
                in: ctx,
                rect: CGRect(x: bodyRect.minX - btnThickness * 0.78, y: vol2Top, width: btnThickness * 1.2, height: finalRefShort * 0.132),
                finish: finish, vertical: true
            )
            drawMachinedSideButton(
                in: ctx,
                rect: CGRect(x: bodyRect.maxX - btnThickness * 0.42, y: powerTop, width: btnThickness * 1.2, height: finalRefShort * 0.195),
                finish: finish, vertical: true
            )
        } else {
            // Landscape with top of phone on the left: volume/action along top rail, power along bottom rail.
            drawMachinedSideButton(
                in: ctx,
                rect: CGRect(x: bodyRect.minX + finalRefShort * 0.29, y: bodyRect.maxY - btnThickness * 0.42, width: finalRefShort * 0.072, height: btnThickness * 1.2),
                finish: finish, vertical: false
            )
            drawMachinedSideButton(
                in: ctx,
                rect: CGRect(x: bodyRect.minX + finalRefShort * 0.40, y: bodyRect.maxY - btnThickness * 0.42, width: finalRefShort * 0.132, height: btnThickness * 1.2),
                finish: finish, vertical: false
            )
            drawMachinedSideButton(
                in: ctx,
                rect: CGRect(x: bodyRect.minX + finalRefShort * 0.56, y: bodyRect.maxY - btnThickness * 0.42, width: finalRefShort * 0.132, height: btnThickness * 1.2),
                finish: finish, vertical: false
            )
            drawMachinedSideButton(
                in: ctx,
                rect: CGRect(x: bodyRect.minX + finalRefShort * 0.42, y: bodyRect.minY - btnThickness * 0.78, width: finalRefShort * 0.195, height: btnThickness * 1.2),
                finish: finish, vertical: false
            )
        }

        // Layer 2 & 3: Continuous-Squircle Multi-Stop Anodized/Titanium Chassis + Diamond-Cut Chamfer Step
        drawOpticalChassis(in: ctx, rect: bodyRect, cornerRadius: outerRadius, rimWidth: finalRim, chamferWidth: chamfer, finish: finish, drawAntennaSplits: true)

        // Layer 4: Anti-Reflective Obsidian Display Masking Glass
        drawObsidianBezelGlass(in: ctx, bezelRect: innerBezelRect, bezelRadius: innerBezelRadius, screenRect: screenRect, screenRadius: screenRadius)

        // Layer 5: 1:1 Screen Content + Optional Clean 9:41 Status Bar + Optical Dynamic Island
        let topBarBg = sampledEdgeStripColor(of: screen, topEdge: true)
        let botBarBg = sampledEdgeStripColor(of: screen, topEdge: false)

        ctx.saveGState()
        ctx.addPath(continuousRoundedPath(rect: screenRect, cornerRadius: screenRadius))
        ctx.clip()

        // Fill top/bottom seamless edge colors in case a cropped snippet is shorter than `minPhoneH`
        ctx.setFillColor(botBarBg)
        ctx.fill(CGRect(x: screenRect.minX, y: screenRect.minY, width: screenRect.width, height: screenRect.height * 0.5))
        ctx.setFillColor(topBarBg)
        ctx.fill(CGRect(x: screenRect.minX, y: screenRect.midY, width: screenRect.width, height: screenRect.height * 0.5))

        let statusBarH = (finalRefShort * statusStripRatio).rounded()
        let contentArea: CGRect = if needsTopBarExtension {
            CGRect(x: screenRect.minX, y: screenRect.minY, width: screenRect.width, height: max(16, screenRect.height - statusBarH))
        } else {
            screenRect
        }
        drawFittedPhoneScreen(screen, in: ctx, rect: contentArea, isLandscape: isLandscape)

        if wantsCleanStatusBar {
            let sbRect = CGRect(x: screenRect.minX, y: screenRect.maxY - statusBarH, width: screenRect.width, height: statusBarH)
            drawCleanIOSStatusBar(in: ctx, rect: sbRect, backgroundColor: topBarBg)
        }
        ctx.restoreGState()

        // Aperture inner 1px glass edge catchlight
        ctx.saveGState()
        ctx.addPath(continuousRoundedPath(rect: screenRect.insetBy(dx: 0.5, dy: 0.5), cornerRadius: max(0, screenRadius - 0.5)))
        ctx.setStrokeColor(rgbColor((1, 1, 1), alpha: 0.11))
        ctx.setLineWidth(1.0)
        ctx.strokePath()
        ctx.restoreGState()

        // Optical Dynamic Island
        let shouldShowIsland: Bool = switch dynamicIslandMode {
        case .shown: true
        case .hidden: false
        case .auto:
            wantsCleanStatusBar || !topCenterHasContentConflict(screen)
        }

        if shouldShowIsland {
            let islandLong = (finalRefShort * islandWidthRatio).rounded()
            let islandShort = (finalRefShort * 0.082).rounded()
            let islandInset = (finalRefShort * 0.026).rounded()
            let islandRect: CGRect = if !isLandscape {
                CGRect(
                    x: screenRect.midX - islandLong / 2,
                    y: screenRect.maxY - islandShort - islandInset,
                    width: islandLong,
                    height: islandShort
                )
            } else {
                CGRect(
                    x: screenRect.minX + islandInset,
                    y: screenRect.midY - islandLong / 2,
                    width: islandShort,
                    height: islandLong
                )
            }
            drawOpticalDynamicIsland(in: ctx, rect: islandRect, isLandscape: isLandscape)
        }

        return ctx.makeImage() ?? screen
    }

    private static func renderOpticalIPad(
        screen: CGImage,
        finish: DeviceFinish,
        isLandscape: Bool,
        portraitAspect: CGFloat,
        bezelRatio: CGFloat,
        cornerRatio: CGFloat
    ) -> CGImage {
        let sW = CGFloat(max(screen.width, 1))
        let sH = CGFloat(max(screen.height, 1))
        let minShort: CGFloat = 1120
        let rawShort = min(sW, sH)
        let baseScale: CGFloat = rawShort < minShort ? (minShort / rawShort) : 1.0

        // Allow vertical stitched long-iPad documents to extend naturally without cropping!
        let isLongVertical = !isLandscape && (sH / sW > 1.65)
        var dispW: CGFloat
        var dispH: CGFloat
        if isLongVertical {
            dispW = sW * baseScale
            dispH = sH * baseScale
        } else {
            let targetRatio = isLandscape ? (1.0 / portraitAspect) : portraitAspect
            let srcRatio = sW / sH
            if abs(srcRatio - targetRatio) / targetRatio < 0.22 {
                dispW = sW * baseScale
                dispH = sH * baseScale
            } else {
                let refLong = max(1480, max(sW, sH) * baseScale)
                dispW = isLandscape ? refLong : (refLong * portraitAspect).rounded()
                dispH = isLandscape ? (refLong * portraitAspect).rounded() : refLong
            }
        }

        let (clampedW, clampedH) = clampedNativeSize(width: dispW, height: dispH, minShortSide: 0)
        dispW = CGFloat(clampedW)
        dispH = CGFloat(clampedH)

        let refShort = min(dispW, dispH)
        let bezel = max(24, (refShort * bezelRatio).rounded())
        let rim = max(7, (refShort * 0.010).rounded())
        let bodyW = dispW + (bezel + rim) * 2
        let bodyH = dispH + (bezel + rim) * 2
        let pad: CGFloat = 12

        let canvasW = Int(bodyW + pad * 2)
        let canvasH = Int(bodyH + pad * 2)
        guard let ctx = CGImage.rgbaContext(width: canvasW, height: canvasH) else { return screen }
        ctx.clear(CGRect(x: 0, y: 0, width: canvasW, height: canvasH))

        let bodyRect = CGRect(x: pad, y: pad, width: bodyW, height: bodyH)
        let outerRadius = refShort * cornerRatio
        let innerBezelRect = bodyRect.insetBy(dx: rim, dy: rim)
        let innerBezelRadius = max(16, outerRadius - rim)
        let screenRect = innerBezelRect.insetBy(dx: bezel, dy: bezel)
        let screenRadius = max(12, innerBezelRadius - bezel * 0.58)

        drawOpticalChassis(in: ctx, rect: bodyRect, cornerRadius: outerRadius, rimWidth: rim, chamferWidth: 2, finish: finish, drawAntennaSplits: false)
        drawObsidianBezelGlass(in: ctx, bezelRect: innerBezelRect, bezelRadius: innerBezelRadius, screenRect: screenRect, screenRadius: screenRadius)
        drawAdaptiveDisplayContent(screen, in: ctx, rect: screenRect, cornerRadius: screenRadius)

        // Landscape-centered front camera lens on modern iPads
        let camD = max(8, bezel * 0.24)
        let camCenter = isLandscape
            ? CGPoint(x: bodyRect.midX, y: screenRect.maxY + bezel / 2)
            : CGPoint(x: screenRect.maxX + bezel / 2, y: bodyRect.midY)
        drawCameraSapphireLens(in: ctx, center: camCenter, diameter: camD)

        return ctx.makeImage() ?? screen
    }

    private static func renderOpticalMacBook(
        screen: CGImage,
        finish: DeviceFinish,
        aspect: CGFloat,
        hasNotch: Bool,
        isThinAir: Bool
    ) -> CGImage {
        let sW = CGFloat(max(screen.width, 1))
        let sH = CGFloat(max(screen.height, 1))
        let srcRatio = sW / sH

        let baseW = max(1440, min(sW, 2880))
        let dispW = baseW.rounded()
        let dispH: CGFloat = if abs(srcRatio - aspect) / aspect < 0.16 {
            (dispW / srcRatio).rounded()
        } else {
            (dispW / aspect).rounded()
        }

        let lidBezel = (dispW * (isThinAir ? 0.019 : 0.015)).rounded()
        let bezelBottom = (dispW * 0.028).rounded()
        let lidRim: CGFloat = max(6, (dispW * 0.0045).rounded())
        let deckH = (dispW * (isThinAir ? 0.018 : 0.024)).rounded()
        let footH = max(5, (deckH * 0.24).rounded())

        let lidW = dispW + (lidBezel + lidRim) * 2
        let lidH = dispH + lidBezel + bezelBottom + lidRim * 2
        let baseDeckW = (lidW * (isThinAir ? 1.125 : 1.14)).rounded()
        let pad: CGFloat = 14

        let canvasW = Int(baseDeckW + pad * 2)
        let canvasH = Int(lidH + deckH + footH + pad * 2)
        guard let ctx = CGImage.rgbaContext(width: canvasW, height: canvasH) else { return screen }
        ctx.clear(CGRect(x: 0, y: 0, width: canvasW, height: canvasH))

        let baseRect = CGRect(x: pad, y: pad + footH, width: baseDeckW, height: deckH)
        let lidRect = CGRect(x: baseRect.midX - lidW / 2, y: baseRect.maxY - 2, width: lidW, height: lidH)
        let lidRadius = dispW * 0.020

        // Rubberized machined feet
        ctx.setFillColor(rgbColor((0.08, 0.08, 0.10)))
        let footW = (dispW * 0.042).rounded()
        ctx.fill(CGRect(x: baseRect.minX + baseDeckW * 0.045, y: pad, width: footW, height: footH + 3))
        ctx.fill(CGRect(x: baseRect.maxX - baseDeckW * 0.045 - footW, y: pad, width: footW, height: footH + 3))

        // Lid chassis + obsidian display glass
        drawOpticalChassis(in: ctx, rect: lidRect, cornerRadius: lidRadius, rimWidth: lidRim, chamferWidth: 2, finish: finish, drawAntennaSplits: false)
        let innerLid = lidRect.insetBy(dx: lidRim, dy: lidRim)
        let screenRect = CGRect(x: innerLid.minX + lidBezel, y: innerLid.minY + bezelBottom, width: dispW, height: dispH)
        drawObsidianBezelGlass(in: ctx, bezelRect: innerLid, bezelRadius: max(8, lidRadius - lidRim), screenRect: screenRect, screenRadius: max(8, dispW * 0.007))

        drawAdaptiveDisplayContent(screen, in: ctx, rect: screenRect, cornerRadius: max(8, dispW * 0.007))

        if hasNotch {
            let notchW = (dispW * 0.112).rounded()
            let notchH = (dispW * 0.019).rounded()
            let notchRect = CGRect(x: screenRect.midX - notchW / 2, y: screenRect.maxY - notchH + 2, width: notchW, height: notchH)
            ctx.saveGState()
            ctx.addPath(continuousRoundedPath(rect: notchRect, cornerRadius: notchH * 0.36))
            ctx.setFillColor(rgbColor((0.03, 0.03, 0.04)))
            ctx.fillPath()
            drawCameraSapphireLens(in: ctx, center: CGPoint(x: notchRect.midX, y: notchRect.midY - 1), diameter: max(7, notchH * 0.34))
            ctx.restoreGState()
        }

        // Precision cylindrical aluminum unibody base deck with center thumb scoop
        let deckRadius = isThinAir ? deckH * 0.42 : deckH * 0.38
        let basePath = continuousRoundedPath(rect: baseRect, cornerRadius: deckRadius)
        ctx.saveGState()
        ctx.addPath(basePath)
        ctx.clip()
        if let grad = CGGradient(
            colorsSpace: sRGB,
            colors: [
                rgbColor(finish.shadowRGB),
                rgbColor(finish.highlightRGB),
                rgbColor(finish.primaryRGB),
                rgbColor(finish.highlightRGB),
                rgbColor(finish.shadowRGB),
            ] as CFArray,
            locations: [0.0, 0.09, 0.50, 0.91, 1.0]
        ) {
            ctx.drawLinearGradient(
                grad,
                start: CGPoint(x: baseRect.minX, y: baseRect.midY),
                end: CGPoint(x: baseRect.maxX, y: baseRect.midY),
                options: []
            )
        }
        // Top specular edge & lower bevel shadow
        ctx.setFillColor(rgbColor((1, 1, 1), alpha: 0.42))
        ctx.fill(CGRect(x: baseRect.minX, y: baseRect.maxY - 2, width: baseDeckW, height: 2))
        ctx.setFillColor(rgbColor((0, 0, 0), alpha: 0.24))
        ctx.fill(CGRect(x: baseRect.minX, y: baseRect.minY, width: baseDeckW, height: deckH * 0.28))

        let scoopW = (dispW * 0.135).rounded()
        let scoopH = (deckH * 0.44).rounded()
        let scoopRect = CGRect(x: baseRect.midX - scoopW / 2, y: baseRect.maxY - scoopH + 2, width: scoopW, height: scoopH)
        ctx.addPath(continuousRoundedPath(rect: scoopRect, cornerRadius: scoopH / 2))
        ctx.setFillColor(rgbColor(finish.shadowRGB, alpha: 0.78))
        ctx.fillPath()
        ctx.restoreGState()

        return ctx.makeImage() ?? screen
    }

    private static func renderOpticalIMac24(screen: CGImage, finish: DeviceFinish) -> CGImage {
        let sW = CGFloat(max(screen.width, 1))
        let dispW = max(1520, min(sW, 2560)).rounded()
        let dispH = (dispW * 9.0 / 16.0).rounded()
        let bezel = (dispW * 0.029).rounded()
        let chinH = (dispW * 0.088).rounded()
        let standNeckW = (dispW * 0.148).rounded()
        let standNeckH = (dispW * 0.122).rounded()
        let standFootW = (dispW * 0.215).rounded()
        let standFootH = max(12, (dispW * 0.010).rounded())

        let bodyW = dispW + bezel * 2
        let bodyH = dispH + bezel + chinH
        let pad: CGFloat = 14

        let canvasW = Int(bodyW + pad * 2)
        let canvasH = Int(bodyH + standNeckH + standFootH + pad * 2)
        guard let ctx = CGImage.rgbaContext(width: canvasW, height: canvasH) else { return screen }
        ctx.clear(CGRect(x: 0, y: 0, width: canvasW, height: canvasH))

        let centerX = CGFloat(canvasW) / 2
        let footRect = CGRect(x: centerX - standFootW / 2, y: pad, width: standFootW, height: standFootH)
        let neckRect = CGRect(x: centerX - standNeckW / 2, y: footRect.maxY - 2, width: standNeckW, height: standNeckH + 10)
        let bodyRect = CGRect(x: pad, y: footRect.maxY + standNeckH, width: bodyW, height: bodyH)
        let outerRadius = dispW * 0.016

        drawCylindricalStand(in: ctx, neckRect: neckRect, footRect: footRect, finish: finish)

        let bodyPath = continuousRoundedPath(rect: bodyRect, cornerRadius: outerRadius)
        ctx.saveGState()
        ctx.addPath(bodyPath)
        ctx.clip()

        // Signature off-white ceramic glass bezel of iMac 24"
        ctx.setFillColor(rgbColor((0.955, 0.960, 0.968)))
        ctx.fill(bodyRect)

        // Pastel anodized aluminum chin
        let chinRect = CGRect(x: bodyRect.minX, y: bodyRect.minY, width: bodyW, height: chinH)
        if let chinGrad = CGGradient(
            colorsSpace: sRGB,
            colors: [rgbColor(finish.highlightRGB), rgbColor(finish.primaryRGB), rgbColor(finish.shadowRGB)] as CFArray,
            locations: [0.0, 0.55, 1.0]
        ) {
            ctx.drawLinearGradient(
                chinGrad,
                start: CGPoint(x: chinRect.midX, y: chinRect.maxY),
                end: CGPoint(x: chinRect.midX, y: chinRect.minY),
                options: []
            )
        }
        ctx.setFillColor(rgbColor((1, 1, 1), alpha: 0.35))
        ctx.fill(CGRect(x: chinRect.minX, y: chinRect.maxY - 1.5, width: bodyW, height: 1.5))
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(bodyPath)
        ctx.setStrokeColor(rgbColor(finish.shadowRGB, alpha: 0.38))
        ctx.setLineWidth(2.0)
        ctx.strokePath()
        ctx.restoreGState()

        let screenRect = CGRect(x: bodyRect.minX + bezel, y: bodyRect.minY + chinH, width: dispW, height: dispH)
        drawAdaptiveDisplayContent(screen, in: ctx, rect: screenRect, cornerRadius: 4)
        drawCameraSapphireLens(in: ctx, center: CGPoint(x: bodyRect.midX, y: screenRect.maxY + bezel / 2), diameter: max(8, bezel * 0.22))

        return ctx.makeImage() ?? screen
    }

    private static func renderOpticalStudioDisplay(screen: CGImage) -> CGImage {
        let sW = CGFloat(max(screen.width, 1))
        let dispW = max(1560, min(sW, 2880)).rounded()
        let dispH = (dispW * 9.0 / 16.0).rounded()
        let bezel = (dispW * 0.021).rounded()
        let rim = max(6, (dispW * 0.0045).rounded())
        let displayW = dispW + (bezel + rim) * 2
        let displayH = dispH + (bezel + rim) * 2

        let standNeckW = (dispW * 0.132).rounded()
        let standNeckH = (dispW * 0.145).rounded()
        let standFootW = (dispW * 0.212).rounded()
        let standFootH = max(12, (dispW * 0.009).rounded())
        let pad: CGFloat = 14

        let canvasW = Int(displayW + pad * 2)
        let canvasH = Int(displayH + standNeckH + standFootH + pad * 2)
        guard let ctx = CGImage.rgbaContext(width: canvasW, height: canvasH) else { return screen }
        ctx.clear(CGRect(x: 0, y: 0, width: canvasW, height: canvasH))

        let centerX = CGFloat(canvasW) / 2
        let footRect = CGRect(x: centerX - standFootW / 2, y: pad, width: standFootW, height: standFootH)
        let neckRect = CGRect(x: centerX - standNeckW / 2, y: footRect.maxY - 2, width: standNeckW, height: standNeckH + 12)
        let displayRect = CGRect(x: pad, y: footRect.maxY + standNeckH, width: displayW, height: displayH)
        let outerR = dispW * 0.011

        drawCylindricalStand(in: ctx, neckRect: neckRect, footRect: footRect, finish: .silver)
        drawOpticalChassis(in: ctx, rect: displayRect, cornerRadius: outerR, rimWidth: rim, chamferWidth: 2, finish: .silver, drawAntennaSplits: false)

        let glassRect = displayRect.insetBy(dx: rim, dy: rim)
        let screenRect = glassRect.insetBy(dx: bezel, dy: bezel)
        drawObsidianBezelGlass(in: ctx, bezelRect: glassRect, bezelRadius: max(4, outerR - rim), screenRect: screenRect, screenRadius: 4)
        drawAdaptiveDisplayContent(screen, in: ctx, rect: screenRect, cornerRadius: 4)
        drawCameraSapphireLens(in: ctx, center: CGPoint(x: displayRect.midX, y: screenRect.maxY + bezel / 2), diameter: max(8, bezel * 0.24))

        return ctx.makeImage() ?? screen
    }

    private static func renderOpticalWatchUltra(screen: CGImage, finish: DeviceFinish) -> CGImage {
        let dispW: CGFloat = max(720, min(CGFloat(screen.width) * 1.6, 1080)).rounded()
        let dispH = (dispW * (514.0 / 422.0)).rounded()
        let bezel = (dispW * 0.078).rounded()
        let titaniumLip = (dispW * 0.044).rounded()
        let bodyW = dispW + (bezel + titaniumLip) * 2
        let bodyH = dispH + (bezel + titaniumLip) * 2
        let lugH = (dispW * 0.145).rounded()
        let leftActionW = (dispW * 0.030).rounded()
        let rightGuardW = (dispW * 0.072).rounded()
        let pad: CGFloat = 18

        let canvasW = Int(bodyW + leftActionW + rightGuardW + pad * 2)
        let canvasH = Int(bodyH + lugH * 2 + pad * 2)
        guard let ctx = CGImage.rgbaContext(width: canvasW, height: canvasH) else { return screen }
        ctx.clear(CGRect(x: 0, y: 0, width: canvasW, height: canvasH))

        let bodyRect = CGRect(x: pad + leftActionW, y: pad + lugH, width: bodyW, height: bodyH)
        let outerRadius = bodyW * 0.242

        drawWatchStraps(in: ctx, bodyRect: bodyRect, lugH: lugH, pad: pad, isDark: finish == .blackTitanium, ribbed: true)

        // International Orange Action Button + Crown Guard + Digital Crown
        let actionRect = CGRect(x: bodyRect.minX - leftActionW + 4, y: bodyRect.midY - dispH * 0.11, width: leftActionW + 8, height: dispH * 0.20)
        ctx.saveGState()
        ctx.addPath(continuousRoundedPath(rect: actionRect, cornerRadius: leftActionW * 0.45))
        ctx.setFillColor(rgbColor((0.96, 0.35, 0.10)))
        ctx.fillPath()
        ctx.restoreGState()

        let guardRect = CGRect(x: bodyRect.maxX - rightGuardW * 0.55, y: bodyRect.minY + bodyH * 0.21, width: rightGuardW * 1.15, height: bodyH * 0.56)
        drawOpticalChassis(in: ctx, rect: guardRect, cornerRadius: rightGuardW * 0.45, rimWidth: 4, chamferWidth: 1.5, finish: finish, drawAntennaSplits: false)

        let crownRect = CGRect(x: guardRect.maxX - rightGuardW * 0.28, y: bodyRect.maxY - bodyH * 0.42, width: rightGuardW * 0.56, height: dispH * 0.175)
        drawWatchCrown(in: ctx, rect: crownRect, finish: finish, orangeRing: true)

        drawOpticalChassis(in: ctx, rect: bodyRect, cornerRadius: outerRadius, rimWidth: titaniumLip, chamferWidth: 3, finish: finish, drawAntennaSplits: false)
        let innerGlass = bodyRect.insetBy(dx: titaniumLip, dy: titaniumLip)
        let screenRect = innerGlass.insetBy(dx: bezel, dy: bezel)
        let screenRadius = max(44, outerRadius - titaniumLip - bezel)
        drawObsidianBezelGlass(in: ctx, bezelRect: innerGlass, bezelRadius: max(56, outerRadius - titaniumLip), screenRect: screenRect, screenRadius: screenRadius)
        drawAdaptiveDisplayContent(screen, in: ctx, rect: screenRect, cornerRadius: screenRadius)

        return ctx.makeImage() ?? screen
    }

    private static func renderOpticalWatchSeries(screen: CGImage, finish: DeviceFinish) -> CGImage {
        let dispW: CGFloat = max(680, min(CGFloat(screen.width) * 1.6, 1020)).rounded()
        let dispH = (dispW * (496.0 / 416.0)).rounded()
        let bezel = (dispW * 0.068).rounded()
        let caseRim = (dispW * 0.032).rounded()
        let bodyW = dispW + (bezel + caseRim) * 2
        let bodyH = dispH + (bezel + caseRim) * 2
        let lugH = (dispW * 0.14).rounded()
        let crownExtra = (dispW * 0.055).rounded()
        let pad: CGFloat = 16

        let canvasW = Int(bodyW + crownExtra + pad * 2)
        let canvasH = Int(bodyH + lugH * 2 + pad * 2)
        guard let ctx = CGImage.rgbaContext(width: canvasW, height: canvasH) else { return screen }
        ctx.clear(CGRect(x: 0, y: 0, width: canvasW, height: canvasH))

        let bodyRect = CGRect(x: pad, y: pad + lugH, width: bodyW, height: bodyH)
        let outerRadius = bodyW * 0.238

        let lightStrap = finish == .silver || finish == .starlight || finish == .gold || finish == .rose
        drawWatchStraps(in: ctx, bodyRect: bodyRect, lugH: lugH, pad: pad, isDark: !lightStrap, ribbed: false)

        let crownRect = CGRect(x: bodyRect.maxX - crownExtra * 0.25, y: bodyRect.maxY - bodyH * 0.40, width: crownExtra * 0.85, height: dispH * 0.16)
        drawWatchCrown(in: ctx, rect: crownRect, finish: finish, orangeRing: false)

        drawOpticalChassis(in: ctx, rect: bodyRect, cornerRadius: outerRadius, rimWidth: caseRim, chamferWidth: 2, finish: finish, drawAntennaSplits: false)
        let glassRect = bodyRect.insetBy(dx: caseRim, dy: caseRim)
        let screenRect = glassRect.insetBy(dx: bezel, dy: bezel)
        let screenRadius = max(36, outerRadius - caseRim - bezel * 0.85)
        drawObsidianBezelGlass(in: ctx, bezelRect: glassRect, bezelRadius: max(48, outerRadius - caseRim), screenRect: screenRect, screenRadius: screenRadius)
        drawAdaptiveDisplayContent(screen, in: ctx, rect: screenRect, cornerRadius: screenRadius)

        return ctx.makeImage() ?? screen
    }

    // MARK: - Stage 2: Studio Canvas, Optical Shadows, True Gaussian/Mesh Backdrops & Typography

    private static func composeFinalCanvas(
        cutout: CGImage,
        screen: CGImage,
        modelName: String?,
        options: DeviceFrameOptions,
        watermark: WatermarkOptions,
        targetAspectOverride: CGFloat? = nil
    ) -> CGImage {
        let primaryCutout: CGImage = switch options.template {
        case .tiltLeft:
            rotateImage(cutout, radians: .pi * -9.5 / 180)
        case .tiltRight:
            rotateImage(cutout, radians: .pi * 9.5 / 180)
        case .perspectiveLeft:
            applyPerspective(cutout: cutout, leanLeft: true)
        case .perspectiveRight:
            applyPerspective(cutout: cutout, leanLeft: false)
        default:
            cutout
        }

        let cutW = CGFloat(primaryCutout.width)
        let cutH = CGFloat(primaryCutout.height)
        let wantsBadge = watermark.isActive && watermark.placement == .bottomBadge
        let wantsFullTiled = watermark.isActive && watermark.placement == .fullCanvasTiled

        let composed: CGImage
        if !options.showsBackground {
            if options.template == .duoFloat {
                composed = composeTransparentDuo(cutout: cutout, watermark: watermark, modelName: modelName)
            } else {
                let extraBottom: CGFloat = wantsBadge ? max(78, (min(cutW, cutH) * 0.095).rounded()) : 0
                let outW = Int(cutW)
                let outH = Int(cutH + extraBottom)
                if extraBottom == 0 && !wantsFullTiled {
                    composed = primaryCutout
                } else if let ctx = CGImage.rgbaContext(width: outW, height: outH) {
                    ctx.clear(CGRect(x: 0, y: 0, width: outW, height: outH))
                    ctx.interpolationQuality = .high
                    ctx.draw(primaryCutout, in: CGRect(x: 0, y: extraBottom, width: cutW, height: cutH))
                    if wantsFullTiled {
                        MaskRenderer.drawWatermark(in: ctx, size: CGSize(width: outW, height: outH), options: watermark)
                    }
                    if wantsBadge {
                        drawBottomBadge(
                            in: ctx,
                            canvasSize: CGSize(width: outW, height: outH),
                            bandHeight: extraBottom,
                            watermark: watermark,
                            modelName: modelName,
                            onDarkBackground: false,
                            usePillBacking: true
                        )
                    }
                    composed = ctx.makeImage() ?? primaryCutout
                } else {
                    composed = primaryCutout
                }
            }
        } else {
            // Balanced studio padding anchored to `min(cutW, cutH)` so tall long screenshots get
            // crisp, uniform borders instead of giant vertical blank bands!
            let clampedScale = CGFloat(min(max(options.deviceScale, 0.50), 0.98))
            let marginRatio = max(0.04, (1.0 - clampedScale) * 0.88 + 0.04)
            let shortSide = min(cutW, cutH)
            let basePad = max(48, (shortSide * marginRatio).rounded())

            var canvasW = cutW + basePad * 2
            var canvasH = cutH + basePad * 2 + (wantsBadge ? max(68, shortSide * 0.075) : 0)

            if options.template == .heroTopTitle {
                canvasH += max(180, shortSide * 0.30)
            } else if options.template == .duoFloat {
                canvasW += cutW * 0.24
            }

            if let targetRatio = targetAspectOverride ?? options.canvasAspect.ratio {
                let currentRatio = canvasW / max(canvasH, 1)
                if currentRatio < targetRatio {
                    canvasW = (canvasH * targetRatio).rounded()
                } else {
                    canvasH = (canvasW / targetRatio).rounded()
                }
            } else if options.template == .heroTopTitle && canvasW > canvasH * 0.85 {
                canvasH = max(canvasH, (canvasW * 1.30).rounded())
            }

            let (cW, cH) = clampedNativeSize(width: canvasW, height: canvasH, minShortSide: 64)
            guard let ctx = CGImage.rgbaContext(width: cW, height: cH) else {
                return scaleImage(primaryCutout, factor: options.outputScale)
            }

            let canvasRect = CGRect(x: 0, y: 0, width: cW, height: cH)
            let backdropIsDark = drawStudioBackdrop(in: ctx, rect: canvasRect, options: options, screen: screen)

            let badgeBandH: CGFloat = wantsBadge ? max(68, (min(CGFloat(cW), CGFloat(cH)) * 0.072).rounded()) : 0
            let isExplicitAspect = (targetAspectOverride ?? options.canvasAspect.ratio) != nil

            switch options.template {
            case .heroTopTitle:
                let titleBandH = min(CGFloat(cH) * 0.23, max(160, min(CGFloat(cW), CGFloat(cH)) * 0.26))
                let heroText = options.heroTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                let resolvedTitle = heroText.isEmpty ? (modelName ?? "QuickCover") : heroText
                let heroSub = options.heroSubtitle.trimmingCharacters(in: .whitespacesAndNewlines)
                drawAppStoreHeroHeader(
                    in: ctx,
                    canvasSize: canvasRect.size,
                    bandHeight: titleBandH,
                    title: resolvedTitle,
                    subtitle: heroSub,
                    onDarkBackground: backdropIsDark
                )
                let availH = max(64, CGFloat(cH) - titleBandH - badgeBandH * 0.82)
                let fitRatio = min((CGFloat(cW) * 0.90) / cutW, (availH * 1.06) / cutH)
                let applied = isExplicitAspect ? fitRatio * clampedScale : min(1.0, fitRatio)
                let drawW = (cutW * applied).rounded()
                let drawH = (cutH * applied).rounded()
                let bleedOffset = drawH * 0.08
                let drawRect = CGRect(
                    x: (CGFloat(cW) - drawW) / 2,
                    y: badgeBandH * 0.82 - bleedOffset,
                    width: drawW,
                    height: drawH
                )
                drawOpticalShadowedCutout(primaryCutout, in: ctx, rect: drawRect, intensity: options.shadowIntensity, onDark: backdropIsDark)

            case .bottomBleed:
                let availH = max(64, CGFloat(cH) - badgeBandH * 0.82)
                let fitRatio = min((CGFloat(cW) * 0.92) / cutW, (availH * 1.12) / cutH)
                let applied = fitRatio * clampedScale
                let drawW = (cutW * applied).rounded()
                let drawH = (cutH * applied).rounded()
                let bleedOffset = drawH * 0.14
                let drawRect = CGRect(
                    x: (CGFloat(cW) - drawW) / 2,
                    y: badgeBandH * 0.82 - bleedOffset,
                    width: drawW,
                    height: drawH
                )
                drawOpticalShadowedCutout(primaryCutout, in: ctx, rect: drawRect, intensity: options.shadowIntensity, onDark: backdropIsDark)

            case .topBleed:
                let fitRatio = min((CGFloat(cW) * 0.92) / cutW, (CGFloat(cH) * 1.12) / cutH)
                let applied = fitRatio * clampedScale
                let drawW = (cutW * applied).rounded()
                let drawH = (cutH * applied).rounded()
                let bleedOffset = drawH * 0.14
                let drawRect = CGRect(
                    x: (CGFloat(cW) - drawW) / 2,
                    y: CGFloat(cH) - drawH + bleedOffset,
                    width: drawW,
                    height: drawH
                )
                drawOpticalShadowedCutout(primaryCutout, in: ctx, rect: drawRect, intensity: options.shadowIntensity, onDark: backdropIsDark)

            case .duoFloat:
                let safeH = max(64, CGFloat(cH) - badgeBandH * 0.82)
                let leftTilt = rotateImage(cutout, radians: .pi * -11 / 180)
                let rightTilt = rotateImage(cutout, radians: .pi * 5 / 180)
                let baseFit = min((CGFloat(cW) * 0.72) / CGFloat(cutout.width), (safeH * 0.84) / CGFloat(cutout.height)) * clampedScale

                let backScale = baseFit * 0.86
                let backW = CGFloat(leftTilt.width) * backScale
                let backH = CGFloat(leftTilt.height) * backScale
                let backRect = CGRect(
                    x: CGFloat(cW) * 0.36 - backW / 2,
                    y: badgeBandH * 0.82 + safeH * 0.44 - backH / 2,
                    width: backW,
                    height: backH
                )
                drawOpticalShadowedCutout(leftTilt, in: ctx, rect: backRect, intensity: options.shadowIntensity, onDark: backdropIsDark, extraAlpha: 0.92)

                let frontScale = baseFit * 0.96
                let frontW = CGFloat(rightTilt.width) * frontScale
                let frontH = CGFloat(rightTilt.height) * frontScale
                let frontRect = CGRect(
                    x: CGFloat(cW) * 0.62 - frontW / 2,
                    y: badgeBandH * 0.82 + safeH * 0.54 - frontH / 2,
                    width: frontW,
                    height: frontH
                )
                drawOpticalShadowedCutout(rightTilt, in: ctx, rect: frontRect, intensity: options.shadowIntensity, onDark: backdropIsDark)

            default:
                let safeArea = CGRect(
                    x: 0,
                    y: badgeBandH * 0.82,
                    width: CGFloat(cW),
                    height: max(64, CGFloat(cH) - badgeBandH * 0.82)
                )
                let appliedScale: CGFloat
                if isExplicitAspect {
                    let fitRatio = min((safeArea.width * 0.94) / cutW, (safeArea.height * 0.94) / cutH)
                    appliedScale = fitRatio * clampedScale
                } else {
                    // Auto aspect already sized `canvasW/canvasH` from `cutW + basePad * 2`, so draw 1:1!
                    appliedScale = min(1.0, min((safeArea.width - 24) / cutW, (safeArea.height - 24) / cutH))
                }
                let drawW = max(16, (cutW * appliedScale).rounded())
                let drawH = max(16, (cutH * appliedScale).rounded())
                let drawRect = CGRect(
                    x: (safeArea.midX - drawW / 2).rounded(),
                    y: (safeArea.midY - drawH / 2).rounded(),
                    width: drawW,
                    height: drawH
                )
                drawOpticalShadowedCutout(primaryCutout, in: ctx, rect: drawRect, intensity: options.shadowIntensity, onDark: backdropIsDark)
            }

            if wantsFullTiled {
                MaskRenderer.drawWatermark(in: ctx, size: canvasRect.size, options: watermark)
            }
            if wantsBadge {
                drawBottomBadge(
                    in: ctx,
                    canvasSize: canvasRect.size,
                    bandHeight: badgeBandH,
                    watermark: watermark,
                    modelName: modelName,
                    onDarkBackground: backdropIsDark,
                    usePillBacking: false
                )
            }

            composed = ctx.makeImage() ?? primaryCutout
        }

        return scaleImage(composed, factor: options.outputScale)
    }

    // MARK: - Dual-Layer Optical Shadow & Studio Backdrops

    /// Renders a photorealistic 2-layer studio shadow (tight contact occlusion + wide soft ambient diffusion).
    private static func drawOpticalShadowedCutout(
        _ image: CGImage,
        in ctx: CGContext,
        rect: CGRect,
        intensity: ShadowIntensity,
        onDark: Bool,
        extraAlpha: CGFloat = 1.0
    ) {
        guard intensity != .off else {
            ctx.saveGState()
            ctx.setAlpha(extraAlpha)
            ctx.interpolationQuality = .high
            ctx.draw(image, in: rect)
            ctx.restoreGState()
            return
        }

        let shortRef = min(rect.width, rect.height)
        let (ambientBlurFactor, ambientYFactor, ambientAlpha, contactBlurFactor, contactAlpha): (CGFloat, CGFloat, CGFloat, CGFloat, CGFloat) = switch intensity {
        case .off: (0, 0, 0, 0, 0)
        case .subtle: (0.045, 0.016, onDark ? 0.42 : 0.16, 0.010, onDark ? 0.25 : 0.10)
        case .studio: (0.078, 0.028, onDark ? 0.58 : 0.25, 0.015, onDark ? 0.34 : 0.14)
        case .deep: (0.115, 0.042, onDark ? 0.72 : 0.36, 0.020, onDark ? 0.44 : 0.20)
        }

        // Pass 1: Wide soft ambient diffusion shadow
        ctx.saveGState()
        ctx.setAlpha(extraAlpha)
        ctx.setShadow(
            offset: CGSize(width: 0, height: -max(8, shortRef * ambientYFactor)),
            blur: max(20, shortRef * ambientBlurFactor),
            color: rgbColor((0, 0, 0), alpha: ambientAlpha)
        )
        ctx.interpolationQuality = .high
        ctx.draw(image, in: rect)
        ctx.restoreGState()

        // Pass 2: Crisp contact shadow + clean final crisp foreground draw
        ctx.saveGState()
        ctx.setAlpha(extraAlpha)
        ctx.setShadow(
            offset: CGSize(width: 0, height: -max(3, shortRef * 0.007)),
            blur: max(6, shortRef * contactBlurFactor),
            color: rgbColor((0, 0, 0), alpha: contactAlpha)
        )
        ctx.interpolationQuality = .high
        ctx.draw(image, in: rect)
        ctx.restoreGState()
    }

    /// Draws true CoreImage Gaussian ambient blur without 16x16 Mach-band pixelation.
    static func drawAdaptiveBlurBackdrop(screen: CGImage, in ctx: CGContext, rect: CGRect) {
        let thumbW = 240
        let thumbH = max(64, Int((CGFloat(thumbW) * CGFloat(screen.height) / max(CGFloat(screen.width), 1)).rounded()))
        let clampedThumbH = min(thumbH, 480)
        if let thumbCtx = CGImage.rgbaContext(width: thumbW, height: clampedThumbH) {
            thumbCtx.interpolationQuality = .high
            thumbCtx.draw(screen, in: CGRect(x: 0, y: 0, width: thumbW, height: clampedThumbH))
            if let thumbCG = thumbCtx.makeImage() {
                let ciInput = CIImage(cgImage: thumbCG)
                let blurred = ciInput
                    .clampedToExtent()
                    .applyingGaussianBlur(sigma: 34)
                    .cropped(to: ciInput.extent)
                if let smoothCG = ciContext.createCGImage(blurred, from: ciInput.extent, format: .RGBA8, colorSpace: sRGB) {
                    ctx.saveGState()
                    ctx.interpolationQuality = .high
                    ctx.draw(smoothCG, in: rect)
                    let luma = averageLuminance(of: thumbCG)
                    if luma > 0.55 {
                        ctx.setFillColor(rgbColor((1, 1, 1), alpha: 0.26))
                    } else {
                        ctx.setFillColor(rgbColor((0.06, 0.07, 0.10), alpha: 0.24))
                    }
                    ctx.fill(rect)
                    ctx.restoreGState()
                    return
                }
            }
        }
        ctx.setFillColor(rgbColor((0.93, 0.94, 0.96)))
        ctx.fill(rect)
    }

    /// Extracts dominant accent tones from `screen` and renders a silky multi-radial mesh studio gradient.
    static func drawAdaptiveColorMeshBackdrop(screen: CGImage, in ctx: CGContext, rect: CGRect) -> Bool {
        let palette = extractHarmoniousPalette(from: screen)
        if let baseGrad = CGGradient(
            colorsSpace: sRGB,
            colors: [rgbColor(palette.topLeft), rgbColor(palette.bottomRight)] as CFArray,
            locations: [0.0, 1.0]
        ) {
            ctx.drawLinearGradient(
                baseGrad,
                start: CGPoint(x: rect.minX, y: rect.maxY),
                end: CGPoint(x: rect.maxX, y: rect.minY),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }
        if let accentOrb = CGGradient(
            colorsSpace: sRGB,
            colors: [rgbColor(palette.accent, alpha: 0.58), rgbColor(palette.accent, alpha: 0.0)] as CFArray,
            locations: [0.0, 1.0]
        ) {
            let center = CGPoint(x: rect.minX + rect.width * 0.78, y: rect.minY + rect.height * 0.74)
            let radius = hypot(rect.width, rect.height) * 0.58
            ctx.drawRadialGradient(accentOrb, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
        }
        return palette.isDark
    }

    /// Returns whether the painted backdrop is visually dark for contrast-aware badges/headers.
    @discardableResult
    private static func drawStudioBackdrop(
        in ctx: CGContext,
        rect: CGRect,
        options: DeviceFrameOptions,
        screen: CGImage
    ) -> Bool {
        switch options.backdropKind {
        case .adaptiveColor:
            return drawAdaptiveColorMeshBackdrop(screen: screen, in: ctx, rect: rect)

        case .adaptiveBlur:
            drawAdaptiveBlurBackdrop(screen: screen, in: ctx, rect: rect)
            return averageLuminance(of: screen) < 0.42

        case .gradient:
            let stops = options.activeGradientStops
            let colors = stops.map { rgbColor($0) }
            let locations: [CGFloat] = stops.count == 3 ? [0.0, 0.50, 1.0] : [0.0, 1.0]
            if let grad = CGGradient(colorsSpace: sRGB, colors: colors as CFArray, locations: locations) {
                switch options.gradientDirection {
                case .diagonalDown:
                    ctx.drawLinearGradient(grad, start: CGPoint(x: rect.minX, y: rect.maxY), end: CGPoint(x: rect.maxX, y: rect.minY), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                case .diagonalUp:
                    ctx.drawLinearGradient(grad, start: CGPoint(x: rect.minX, y: rect.minY), end: CGPoint(x: rect.maxX, y: rect.maxY), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                case .vertical:
                    ctx.drawLinearGradient(grad, start: CGPoint(x: rect.midX, y: rect.maxY), end: CGPoint(x: rect.midX, y: rect.minY), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                case .horizontal:
                    ctx.drawLinearGradient(grad, start: CGPoint(x: rect.minX, y: rect.midY), end: CGPoint(x: rect.maxX, y: rect.midY), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                case .radial:
                    let center = CGPoint(x: rect.midX, y: rect.midY)
                    ctx.drawRadialGradient(grad, startCenter: center, startRadius: 0, endCenter: center, endRadius: hypot(rect.width, rect.height) * 0.55, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                }
            }
            return options.hasDarkBackground

        case .solidColor:
            ctx.setFillColor(options.solidBackgroundColor.cgColor)
            ctx.fill(rect)
            return options.hasDarkBackground

        case .customImage:
            if let bgImage = options.customBackgroundImage?.image {
                let sourceImage: CGImage
                if options.customImageBlur > 0.01 {
                    let ciInput = CIImage(cgImage: bgImage)
                    let sigma = min(52.0, max(0.0, options.customImageBlur * 46.0))
                    let blurred = ciInput.clampedToExtent().applyingGaussianBlur(sigma: sigma).cropped(to: ciInput.extent)
                    sourceImage = ciContext.createCGImage(blurred, from: ciInput.extent, format: .RGBA8, colorSpace: sRGB) ?? bgImage
                } else {
                    sourceImage = bgImage
                }
                let srcW = CGFloat(max(sourceImage.width, 1))
                let srcH = CGFloat(max(sourceImage.height, 1))
                let scale = max(rect.width / srcW, rect.height / srcH)
                let drawW = srcW * scale
                let drawH = srcH * scale
                let drawRect = CGRect(x: rect.midX - drawW / 2, y: rect.midY - drawH / 2, width: drawW, height: drawH)
                ctx.saveGState()
                ctx.clip(to: rect)
                ctx.interpolationQuality = .high
                ctx.draw(sourceImage, in: drawRect)
                if options.customImageDim > 0.005 {
                    let dimAlpha = CGFloat(min(0.65, max(0.0, options.customImageDim)))
                    ctx.setFillColor(rgbColor((0, 0, 0), alpha: dimAlpha))
                    ctx.fill(rect)
                }
                ctx.restoreGState()
                return options.hasDarkBackground
            } else {
                return drawAdaptiveColorMeshBackdrop(screen: screen, in: ctx, rect: rect)
            }
        }
    }

    // MARK: - Optical Hardware Primitives (Continuous Squircle, Titanium Bezel, Status Bar `9:41`, Dynamic Island)

    private static func continuousRoundedPath(rect: CGRect, cornerRadius: CGFloat) -> CGPath {
        guard cornerRadius > 0.5 else { return CGPath(rect: rect, transform: nil) }
        let clamped = min(cornerRadius, min(rect.width, rect.height) / 2)
        return UIBezierPath(roundedRect: rect, cornerRadius: clamped).cgPath
    }

    private static func drawOpticalChassis(
        in ctx: CGContext,
        rect: CGRect,
        cornerRadius: CGFloat,
        rimWidth: CGFloat,
        chamferWidth: CGFloat,
        finish: DeviceFinish,
        drawAntennaSplits: Bool
    ) {
        let outerPath = continuousRoundedPath(rect: rect, cornerRadius: cornerRadius)

        // 1. Multi-stop brushed titanium / anodized aluminum reflection across outer chassis
        ctx.saveGState()
        ctx.addPath(outerPath)
        ctx.clip()
        let hi = finish.highlightRGB
        let pri = finish.primaryRGB
        let sh = finish.shadowRGB
        let spec = (min(1, hi.0 + 0.08), min(1, hi.1 + 0.08), min(1, hi.2 + 0.08))
        if let grad = CGGradient(
            colorsSpace: sRGB,
            colors: [
                rgbColor(spec),
                rgbColor(pri),
                rgbColor(hi),
                rgbColor(sh),
                rgbColor(pri),
            ] as CFArray,
            locations: [0.0, 0.24, 0.52, 0.82, 1.0]
        ) {
            ctx.drawLinearGradient(
                grad,
                start: CGPoint(x: rect.minX, y: rect.maxY),
                end: CGPoint(x: rect.maxX, y: rect.minY),
                options: []
            )
        }

        // Subtle antenna dielectric splits near corners on iPhone metal bands
        if drawAntennaSplits {
            let splitW = max(3, rimWidth * 0.42)
            let offset = cornerRadius + max(18, rimWidth * 2.2)
            ctx.setFillColor(rgbColor(sh, alpha: 0.55))
            ctx.fill(CGRect(x: rect.minX, y: rect.maxY - offset, width: rimWidth * 1.4, height: splitW))
            ctx.fill(CGRect(x: rect.maxX - rimWidth * 1.4, y: rect.maxY - offset, width: rimWidth * 1.4, height: splitW))
            ctx.fill(CGRect(x: rect.minX, y: rect.minY + offset, width: rimWidth * 1.4, height: splitW))
            ctx.fill(CGRect(x: rect.maxX - rimWidth * 1.4, y: rect.minY + offset, width: rimWidth * 1.4, height: splitW))
        }
        ctx.restoreGState()

        // 2. Outer contour definition + top-left specular catchlight
        ctx.saveGState()
        ctx.addPath(continuousRoundedPath(rect: rect.insetBy(dx: 0.75, dy: 0.75), cornerRadius: max(0, cornerRadius - 0.75)))
        ctx.setStrokeColor(rgbColor(spec, alpha: 0.62))
        ctx.setLineWidth(1.5)
        ctx.strokePath()

        ctx.addPath(outerPath)
        ctx.setStrokeColor(rgbColor((0, 0, 0), alpha: 0.24))
        ctx.setLineWidth(1.0)
        ctx.strokePath()

        // 3. Inner diamond-cut chamfer groove between metal chassis and Ceramic Shield glass
        let stepRect = rect.insetBy(dx: rimWidth - chamferWidth * 0.5, dy: rimWidth - chamferWidth * 0.5)
        let stepRadius = max(4, cornerRadius - (rimWidth - chamferWidth * 0.5))
        ctx.addPath(continuousRoundedPath(rect: stepRect, cornerRadius: stepRadius))
        ctx.setStrokeColor(rgbColor(sh, alpha: 0.85))
        ctx.setLineWidth(max(1.5, chamferWidth))
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawObsidianBezelGlass(
        in ctx: CGContext,
        bezelRect: CGRect,
        bezelRadius: CGFloat,
        screenRect: CGRect,
        screenRadius: CGFloat
    ) {
        let glassPath = continuousRoundedPath(rect: bezelRect, cornerRadius: bezelRadius)
        ctx.saveGState()
        ctx.addPath(glassPath)
        ctx.clip()
        ctx.setFillColor(rgbColor((0.032, 0.033, 0.040)))
        ctx.fill(bezelRect)

        // Subtle top-edge ceramic glass specular sheen
        if let glassSheen = CGGradient(
            colorsSpace: sRGB,
            colors: [rgbColor((1, 1, 1), alpha: 0.09), rgbColor((1, 1, 1), alpha: 0.0)] as CFArray,
            locations: [0.0, 1.0]
        ) {
            ctx.drawLinearGradient(
                glassSheen,
                start: CGPoint(x: bezelRect.midX, y: bezelRect.maxY),
                end: CGPoint(x: bezelRect.midX, y: bezelRect.maxY - max(24, (bezelRect.maxY - screenRect.maxY) * 2.5)),
                options: []
            )
        }
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(continuousRoundedPath(rect: bezelRect.insetBy(dx: 0.6, dy: 0.6), cornerRadius: max(0, bezelRadius - 0.6)))
        ctx.setStrokeColor(rgbColor((1, 1, 1), alpha: 0.14))
        ctx.setLineWidth(1.2)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawOpticalDynamicIsland(in ctx: CGContext, rect: CGRect, isLandscape: Bool) {
        let pillRadius = min(rect.width, rect.height) / 2
        let path = continuousRoundedPath(rect: rect, cornerRadius: pillRadius)
        ctx.saveGState()
        ctx.addPath(path)
        ctx.setFillColor(rgbColor((0.018, 0.018, 0.024)))
        ctx.fillPath()

        // Hairline rim so Dynamic Island remains crisply delineated even on pure black OLED screenshots
        ctx.addPath(path)
        ctx.setStrokeColor(rgbColor((1, 1, 1), alpha: 0.10))
        ctx.setLineWidth(max(1.0, pillRadius * 0.05))
        ctx.strokePath()

        let lensD = min(rect.width, rect.height) * 0.44
        let lensCenter: CGPoint = if !isLandscape {
            CGPoint(x: rect.maxX - min(rect.width, rect.height) * 0.52, y: rect.midY)
        } else {
            CGPoint(x: rect.midX, y: rect.minY + min(rect.width, rect.height) * 0.52)
        }
        drawCameraSapphireLens(in: ctx, center: lensCenter, diameter: lensD)
        ctx.restoreGState()
    }

    private static func drawCameraSapphireLens(in ctx: CGContext, center: CGPoint, diameter: CGFloat) {
        let housing = CGRect(x: center.x - diameter / 2, y: center.y - diameter / 2, width: diameter, height: diameter)
        ctx.saveGState()
        ctx.setFillColor(rgbColor((0.07, 0.09, 0.15)))
        ctx.fillEllipse(in: housing)
        let inner = housing.insetBy(dx: diameter * 0.18, dy: diameter * 0.18)
        ctx.setFillColor(rgbColor((0.11, 0.22, 0.44), alpha: 0.85))
        ctx.fillEllipse(in: inner)
        let glintD = max(1.5, diameter * 0.22)
        ctx.setFillColor(rgbColor((0.52, 0.76, 1.0), alpha: 0.78))
        ctx.fillEllipse(in: CGRect(x: inner.minX + inner.width * 0.22, y: inner.maxY - inner.height * 0.45, width: glintD, height: glintD))
        ctx.restoreGState()
    }

    /// Synthesizes a clean Picsew-style iOS status bar (`9:41`, 4-bar cellular, Wi-Fi arcs, full battery)
    /// matched to the screenshot's exact top background color & luminance contrast.
    private static func drawCleanIOSStatusBar(in ctx: CGContext, rect: CGRect, backgroundColor: CGColor) {
        ctx.saveGState()
        ctx.setFillColor(backgroundColor)
        ctx.fill(rect)

        let comps = backgroundColor.components ?? [1, 1, 1, 1]
        let luma = comps.count >= 3 ? (0.299 * comps[0] + 0.587 * comps[1] + 0.114 * comps[2]) : 1.0
        let fgUIColor = luma < 0.46 ? UIColor.white : UIColor(red: 0.06, green: 0.06, blue: 0.08, alpha: 1)
        let fgCG = fgUIColor.cgColor

        let fontSize = (rect.height * 0.34).rounded()
        let centerY = rect.minY + rect.height * 0.44

        // Left: Crisp "9:41"
        drawCenteredSingleLine(
            "9:41",
            in: ctx,
            center: CGPoint(x: rect.minX + rect.width * 0.145, y: centerY),
            fontSize: fontSize,
            weight: .semibold,
            color: fgUIColor
        )

        // Right cluster: Cellular 4 bars + Wi-Fi + Battery
        let iconH = fontSize * 0.76
        let rightEdge = rect.maxX - rect.width * 0.072

        // 1. Battery icon
        let batW = iconH * 1.95
        let batH = iconH * 0.92
        let capW = max(2, iconH * 0.14)
        let batRect = CGRect(x: rightEdge - batW - capW, y: centerY - batH / 2, width: batW, height: batH)
        ctx.saveGState()
        ctx.addPath(continuousRoundedPath(rect: batRect, cornerRadius: batH * 0.28))
        ctx.setStrokeColor(fgUIColor.withAlphaComponent(0.42).cgColor)
        ctx.setLineWidth(max(1.5, iconH * 0.09))
        ctx.strokePath()

        let fillRect = batRect.insetBy(dx: max(2, iconH * 0.15), dy: max(2, iconH * 0.15))
        ctx.addPath(continuousRoundedPath(rect: fillRect, cornerRadius: fillRect.height * 0.22))
        ctx.setFillColor(fgCG)
        ctx.fillPath()

        let capH = batH * 0.38
        let capRect = CGRect(x: batRect.maxX + max(1.5, iconH * 0.07), y: centerY - capH / 2, width: capW, height: capH)
        ctx.addPath(continuousRoundedPath(rect: capRect, cornerRadius: capW / 2))
        ctx.setFillColor(fgUIColor.withAlphaComponent(0.42).cgColor)
        ctx.fillPath()
        ctx.restoreGState()

        // 2. Wi-Fi 3 concentric arcs
        let wifiCenterX = batRect.minX - iconH * 1.05
        let wifiBaseY = centerY - iconH * 0.36
        ctx.saveGState()
        ctx.setFillColor(fgCG)
        let dotR = max(1.8, iconH * 0.13)
        ctx.fillEllipse(in: CGRect(x: wifiCenterX - dotR, y: wifiBaseY - dotR * 0.5, width: dotR * 2, height: dotR * 2))
        ctx.setStrokeColor(fgCG)
        ctx.setLineWidth(max(1.8, iconH * 0.13))
        ctx.setLineCap(.round)
        for ring in [0.42, 0.72] as [CGFloat] {
            let r = iconH * ring
            ctx.beginPath()
            ctx.addArc(center: CGPoint(x: wifiCenterX, y: wifiBaseY), radius: r, startAngle: .pi * 0.26, endAngle: .pi * 0.74, clockwise: false)
            ctx.strokePath()
        }
        ctx.restoreGState()

        // 3. Cellular 4 ascending bars
        let cellRightX = wifiCenterX - iconH * 0.95
        let barW = max(2.2, iconH * 0.19)
        let barGap = max(1.8, iconH * 0.13)
        let totalCellW = barW * 4 + barGap * 3
        let cellStartX = cellRightX - totalCellW
        let barBottomY = centerY - iconH * 0.42
        ctx.saveGState()
        ctx.setFillColor(fgCG)
        for i in 0..<4 {
            let bh = iconH * (0.36 + CGFloat(i) * 0.19)
            let bx = cellStartX + CGFloat(i) * (barW + barGap)
            let br = CGRect(x: bx, y: barBottomY, width: barW, height: bh)
            ctx.addPath(continuousRoundedPath(rect: br, cornerRadius: barW * 0.42))
            ctx.fillPath()
        }
        ctx.restoreGState()

        ctx.restoreGState()
    }

    private static func drawFittedPhoneScreen(_ screen: CGImage, in ctx: CGContext, rect: CGRect, isLandscape: Bool) {
        let sW = CGFloat(max(screen.width, 1))
        let sH = CGFloat(max(screen.height, 1))
        ctx.interpolationQuality = .high
        if !isLandscape {
            let drawW = rect.width
            let drawH = (drawW * sH / sW).rounded()
            if drawH <= rect.height * 1.02 {
                // Center or top-align cleanly without distorting aspect ratio
                let y = abs(drawH - rect.height) < rect.height * 0.08 ? (rect.midY - drawH / 2) : (rect.midY - drawH / 2)
                ctx.draw(screen, in: CGRect(x: rect.minX, y: y, width: drawW, height: drawH))
            } else {
                ctx.draw(screen, in: rect)
            }
        } else {
            let drawH = rect.height
            let drawW = (drawH * sW / sH).rounded()
            let x = rect.midX - drawW / 2
            ctx.draw(screen, in: CGRect(x: x, y: rect.minY, width: drawW, height: drawH))
        }
    }

    /// Draws content onto iPad / Mac / Watch screens: exact fill when aspect matches, or over a smooth
    /// CoreImage Gaussian ambient desktop wallpaper (never 12x12 pixel blocks!) when aspect differs.
    private static func drawAdaptiveDisplayContent(_ screen: CGImage, in ctx: CGContext, rect: CGRect, cornerRadius: CGFloat) {
        ctx.saveGState()
        ctx.addPath(continuousRoundedPath(rect: rect, cornerRadius: cornerRadius))
        ctx.clip()

        let sW = CGFloat(max(screen.width, 1))
        let sH = CGFloat(max(screen.height, 1))
        let srcAspect = sW / sH
        let dstAspect = rect.width / rect.height

        if abs(srcAspect - dstAspect) / max(dstAspect, 0.01) < 0.20 {
            let scale = max(rect.width / sW, rect.height / sH)
            let w = sW * scale
            let h = sH * scale
            ctx.interpolationQuality = .high
            ctx.draw(screen, in: CGRect(x: rect.midX - w / 2, y: rect.midY - h / 2, width: w, height: h))
        } else {
            drawAdaptiveBlurBackdrop(screen: screen, in: ctx, rect: rect)
            let inset = rect.insetBy(dx: rect.width * 0.045, dy: rect.height * 0.055)
            let scale = min(inset.width / sW, inset.height / sH)
            let w = (sW * scale).rounded()
            let h = (sH * scale).rounded()
            let cardRect = CGRect(x: rect.midX - w / 2, y: rect.midY - h / 2, width: w, height: h)
            let cardR = min(20, min(w, h) * 0.032)

            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 26, color: rgbColor((0, 0, 0), alpha: 0.32))
            ctx.addPath(continuousRoundedPath(rect: cardRect, cornerRadius: cardR))
            ctx.setFillColor(rgbColor((0, 0, 0), alpha: 0.9))
            ctx.fillPath()
            ctx.restoreGState()

            ctx.saveGState()
            ctx.addPath(continuousRoundedPath(rect: cardRect, cornerRadius: cardR))
            ctx.clip()
            ctx.interpolationQuality = .high
            ctx.draw(screen, in: cardRect)
            ctx.restoreGState()
        }
        ctx.restoreGState()
    }

    private static func drawMachinedSideButton(in ctx: CGContext, rect: CGRect, finish: DeviceFinish, vertical: Bool) {
        let r = min(rect.width, rect.height) * 0.42
        let path = continuousRoundedPath(rect: rect, cornerRadius: r)
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        if let grad = CGGradient(
            colorsSpace: sRGB,
            colors: [rgbColor(finish.shadowRGB), rgbColor(finish.highlightRGB), rgbColor(finish.primaryRGB), rgbColor(finish.shadowRGB)] as CFArray,
            locations: [0.0, 0.25, 0.72, 1.0]
        ) {
            let start = vertical ? CGPoint(x: rect.midX, y: rect.maxY) : CGPoint(x: rect.minX, y: rect.midY)
            let end = vertical ? CGPoint(x: rect.midX, y: rect.minY) : CGPoint(x: rect.maxX, y: rect.midY)
            ctx.drawLinearGradient(grad, start: start, end: end, options: [])
        }
        ctx.restoreGState()
    }

    private static func drawCylindricalStand(in ctx: CGContext, neckRect: CGRect, footRect: CGRect, finish: DeviceFinish) {
        for part in [(neckRect, CGFloat(4)), (footRect, CGFloat(6))] {
            let p = continuousRoundedPath(rect: part.0, cornerRadius: part.1)
            ctx.saveGState()
            ctx.addPath(p)
            ctx.clip()
            if let grad = CGGradient(
                colorsSpace: sRGB,
                colors: [rgbColor(finish.shadowRGB), rgbColor(finish.highlightRGB), rgbColor(finish.primaryRGB), rgbColor(finish.highlightRGB), rgbColor(finish.shadowRGB)] as CFArray,
                locations: [0.0, 0.18, 0.50, 0.82, 1.0]
            ) {
                ctx.drawLinearGradient(grad, start: CGPoint(x: part.0.minX, y: part.0.midY), end: CGPoint(x: part.0.maxX, y: part.0.midY), options: [])
            }
            ctx.restoreGState()
        }
        ctx.setFillColor(rgbColor((0, 0, 0), alpha: 0.16))
        ctx.fill(CGRect(x: neckRect.minX, y: neckRect.maxY - 34, width: neckRect.width, height: 34))
    }

    private static func drawWatchStraps(in ctx: CGContext, bodyRect: CGRect, lugH: CGFloat, pad: CGFloat, isDark: Bool, ribbed: Bool) {
        let strapW = bodyRect.width * 0.60
        let baseTone: (CGFloat, CGFloat, CGFloat) = isDark ? (0.16, 0.17, 0.20) : (0.86, 0.87, 0.89)
        let edgeTone: (CGFloat, CGFloat, CGFloat) = isDark ? (0.11, 0.12, 0.14) : (0.76, 0.78, 0.81)
        let topStrap = CGRect(x: bodyRect.midX - strapW / 2, y: bodyRect.maxY - 24, width: strapW, height: lugH + 24)
        let botStrap = CGRect(x: bodyRect.midX - strapW / 2, y: pad, width: strapW, height: lugH + 24)
        for strap in [topStrap, botStrap] {
            let p = continuousRoundedPath(rect: strap, cornerRadius: 28)
            ctx.saveGState()
            ctx.addPath(p)
            ctx.clip()
            if let grad = CGGradient(
                colorsSpace: sRGB,
                colors: [rgbColor(edgeTone), rgbColor(baseTone), rgbColor(edgeTone)] as CFArray,
                locations: [0.0, 0.5, 1.0]
            ) {
                ctx.drawLinearGradient(grad, start: CGPoint(x: strap.minX, y: strap.midY), end: CGPoint(x: strap.maxX, y: strap.midY), options: [])
            }
            if ribbed {
                ctx.setStrokeColor(rgbColor((0, 0, 0), alpha: 0.14))
                ctx.setLineWidth(3)
                var y = strap.minY + 14
                while y < strap.maxY - 8 {
                    ctx.move(to: CGPoint(x: strap.minX + 10, y: y))
                    ctx.addLine(to: CGPoint(x: strap.maxX - 10, y: y))
                    y += 16
                }
                ctx.strokePath()
            }
            ctx.restoreGState()
        }
    }

    private static func drawWatchCrown(in ctx: CGContext, rect: CGRect, finish: DeviceFinish, orangeRing: Bool) {
        drawOpticalChassis(in: ctx, rect: rect, cornerRadius: rect.width * 0.38, rimWidth: 3, chamferWidth: 1, finish: finish, drawAntennaSplits: false)
        ctx.saveGState()
        ctx.setStrokeColor(rgbColor(finish.shadowRGB, alpha: 0.65))
        ctx.setLineWidth(2.5)
        var gy = rect.minY + 12
        while gy < rect.maxY - 10 {
            ctx.move(to: CGPoint(x: rect.minX + 5, y: gy))
            ctx.addLine(to: CGPoint(x: rect.maxX - 4, y: gy))
            gy += 11
        }
        ctx.strokePath()
        if orangeRing {
            ctx.setFillColor(rgbColor((0.96, 0.35, 0.10)))
            ctx.fill(CGRect(x: rect.minX + 3, y: rect.minY + rect.height * 0.18, width: 4, height: rect.height * 0.64))
        }
        ctx.restoreGState()
    }

    // MARK: - Image Analysis & Sampling Helpers

    static func averageLuminance(of image: CGImage) -> Double {
        guard let tiny = CGImage.rgbaContext(width: 8, height: 8), let ptr = tiny.data else { return 0.5 }
        tiny.interpolationQuality = .low
        tiny.draw(image, in: CGRect(x: 0, y: 0, width: 8, height: 8))
        let bytes = ptr.assumingMemoryBound(to: UInt8.self)
        var sum = 0.0
        for idx in 0..<64 {
            let p = idx * 4
            sum += (0.299 * Double(bytes[p]) + 0.587 * Double(bytes[p + 1]) + 0.114 * Double(bytes[p + 2])) / 255.0
        }
        return sum / 64.0
    }

    private static func sampledEdgeStripColor(of image: CGImage, topEdge: Bool) -> CGColor {
        let stripH = max(1, min(12, image.height / 32))
        let cropY = topEdge ? 0 : max(0, image.height - stripH)
        guard let cropped = image.cropping(to: CGRect(x: 0, y: cropY, width: image.width, height: stripH)),
              let tiny = CGImage.rgbaContext(width: 16, height: 1),
              let ptr = tiny.data else {
            return rgbColor((1, 1, 1))
        }
        tiny.interpolationQuality = .medium
        tiny.draw(cropped, in: CGRect(x: 0, y: 0, width: 16, height: 1))
        let b = ptr.assumingMemoryBound(to: UInt8.self)
        var rs: [UInt8] = [], gs: [UInt8] = [], bs: [UInt8] = []
        for i in 0..<16 {
            rs.append(b[i * 4]); gs.append(b[i * 4 + 1]); bs.append(b[i * 4 + 2])
        }
        rs.sort(); gs.sort(); bs.sort()
        return rgbColor((CGFloat(rs[8]) / 255.0, CGFloat(gs[8]) / 255.0, CGFloat(bs[8]) / 255.0))
    }

    /// Checks whether the top center Dynamic Island zone contains high-variance UI/text strokes.
    private static func topCenterHasContentConflict(_ image: CGImage) -> Bool {
        let aspect = CGFloat(image.height) / max(CGFloat(image.width), 1)
        // Standard full-screen iPhone screenshots (~2.1...2.22) naturally reserve the Dynamic Island safe area.
        if (2.05...2.24).contains(aspect) { return false }
        return topStripHasDenseContent(image)
    }

    private static func topStripHasDenseContent(_ image: CGImage) -> Bool {
        let checkW = max(8, image.width / 3)
        let checkX = (image.width - checkW) / 2
        let checkH = max(2, Int(CGFloat(image.width) * 0.045))
        guard checkH < image.height,
              let sub = image.cropping(to: CGRect(x: checkX, y: 0, width: checkW, height: checkH)),
              let tiny = CGImage.rgbaContext(width: 24, height: 6),
              let ptr = tiny.data else {
            return false
        }
        tiny.draw(sub, in: CGRect(x: 0, y: 0, width: 24, height: 6))
        let b = ptr.assumingMemoryBound(to: UInt8.self)
        var lumas: [Double] = []
        lumas.reserveCapacity(144)
        for i in 0..<144 {
            let p = i * 4
            lumas.append(0.299 * Double(b[p]) + 0.587 * Double(b[p + 1]) + 0.114 * Double(b[p + 2]))
        }
        let sorted = lumas.sorted()
        let bgLuma = sorted[sorted.count / 2]
        let contrastPixels = lumas.filter { abs($0 - bgLuma) > 38 }.count
        return contrastPixels > 22
    }

    private static func extractHarmoniousPalette(
        from image: CGImage
    ) -> (topLeft: (CGFloat, CGFloat, CGFloat), bottomRight: (CGFloat, CGFloat, CGFloat), accent: (CGFloat, CGFloat, CGFloat), isDark: Bool) {
        guard let tiny = CGImage.rgbaContext(width: 6, height: 6), let ptr = tiny.data else {
            return ((0.90, 0.93, 0.98), (0.95, 0.92, 0.98), (0.82, 0.88, 0.99), false)
        }
        tiny.interpolationQuality = .medium
        tiny.draw(image, in: CGRect(x: 0, y: 0, width: 6, height: 6))
        let b = ptr.assumingMemoryBound(to: UInt8.self)

        func sampleAt(_ x: Int, _ y: Int) -> (CGFloat, CGFloat, CGFloat) {
            let p = (y * 6 + x) * 4
            return (CGFloat(b[p]) / 255.0, CGFloat(b[p + 1]) / 255.0, CGFloat(b[p + 2]) / 255.0)
        }

        // Look for the most colorful sample across the grid, plus overall luminance
        var totalLuma: CGFloat = 0
        var bestSat: CGFloat = -1
        var bestAccent: (CGFloat, CGFloat, CGFloat) = (0.38, 0.56, 0.94)
        for y in 0..<6 {
            for x in 0..<6 {
                let c = sampleAt(x, y)
                let luma = 0.299 * c.0 + 0.587 * c.1 + 0.114 * c.2
                totalLuma += luma
                let maxC = max(c.0, c.1, c.2)
                let minC = min(c.0, c.1, c.2)
                let sat = maxC > 0.05 ? (maxC - minC) / maxC : 0
                if sat > bestSat && luma > 0.10 && luma < 0.94 {
                    bestSat = sat
                    bestAccent = c
                }
            }
        }
        let avgLuma = totalLuma / 36.0
        let cA = sampleAt(1, 1)
        let cB = sampleAt(4, 4)

        // Stylize into tasteful studio tones: soft airy pastel wash for light screenshots, deep rich studio slate for dark UIs
        if avgLuma < 0.30 {
            func studioDark(_ c: (CGFloat, CGFloat, CGFloat), lift: CGFloat) -> (CGFloat, CGFloat, CGFloat) {
                (min(0.28, c.0 * 0.45 + lift), min(0.30, c.1 * 0.45 + lift), min(0.36, c.2 * 0.50 + lift + 0.02))
            }
            return (
                studioDark(cA, lift: 0.08),
                studioDark(cB, lift: 0.05),
                (min(0.45, bestAccent.0 * 0.65 + 0.08), min(0.45, bestAccent.1 * 0.65 + 0.08), min(0.52, bestAccent.2 * 0.65 + 0.10)),
                true
            )
        } else {
            func studioPastel(_ c: (CGFloat, CGFloat, CGFloat), mixWhite: CGFloat) -> (CGFloat, CGFloat, CGFloat) {
                (c.0 * (1 - mixWhite) + mixWhite * 0.95, c.1 * (1 - mixWhite) + mixWhite * 0.96, c.2 * (1 - mixWhite) + mixWhite * 0.99)
            }
            let baseA = bestSat > 0.15 ? bestAccent : (0.58, 0.70, 0.94)
            let shifted = (min(1, baseA.2 * 0.35 + cB.0 * 0.65), min(1, baseA.0 * 0.25 + cB.1 * 0.75), min(1, baseA.1 * 0.35 + cB.2 * 0.65))
            return (
                studioPastel(baseA, mixWhite: 0.76),
                studioPastel(shifted, mixWhite: 0.80),
                studioPastel(bestAccent, mixWhite: 0.64),
                false
            )
        }
    }

    // MARK: - Typography, Transforms & Scaling Helpers

    private static func clampedNativeSize(width: CGFloat, height: CGFloat, minShortSide: CGFloat) -> (Int, Int) {
        var w = max(16, width)
        var h = max(16, height)
        if minShortSide > 0 && min(w, h) < minShortSide {
            let up = minShortSide / min(w, h)
            w *= up
            h *= up
        }
        var shrink: CGFloat = 1.0
        if w > maxCanvasDimension { shrink = min(shrink, maxCanvasDimension / w) }
        if h > maxCanvasDimension { shrink = min(shrink, maxCanvasDimension / h) }
        let area = (w * shrink) * (h * shrink)
        if area > maxCanvasPixels { shrink *= sqrt(maxCanvasPixels / area) }
        return (max(32, Int((w * shrink).rounded())), max(32, Int((h * shrink).rounded())))
    }

    static func scaleImage(_ image: CGImage, factor: Double) -> CGImage {
        let clamped = min(max(factor, 0.2), 1.0)
        guard clamped < 0.995 else { return image }
        let w = max(32, Int((Double(image.width) * clamped).rounded()))
        let h = max(32, Int((Double(image.height) * clamped).rounded()))
        guard let ctx = CGImage.rgbaContext(width: w, height: h) else { return image }
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return ctx.makeImage() ?? image
    }

    private static func composeTransparentDuo(
        cutout: CGImage,
        watermark: WatermarkOptions,
        modelName: String?
    ) -> CGImage {
        let leftTilt = rotateImage(cutout, radians: .pi * -10 / 180)
        let rightTilt = rotateImage(cutout, radians: .pi * 5 / 180)
        let rawW = CGFloat(max(leftTilt.width, rightTilt.width)) * 1.48
        let extraBottom: CGFloat = (watermark.isActive && watermark.placement == .bottomBadge)
            ? max(78, (rawW * 0.08).rounded()) : 0
        let rawH = CGFloat(max(leftTilt.height, rightTilt.height)) * 1.15 + extraBottom
        let (outW, outH) = clampedNativeSize(width: rawW, height: rawH, minShortSide: 64)
        let s = CGFloat(outW) / max(rawW, 1)
        let scaledExtra = extraBottom * s

        guard let ctx = CGImage.rgbaContext(width: outW, height: outH) else { return cutout }
        ctx.clear(CGRect(x: 0, y: 0, width: outW, height: outH))

        let backW = CGFloat(leftTilt.width) * 0.85 * s
        let backH = CGFloat(leftTilt.height) * 0.85 * s
        let backRect = CGRect(x: CGFloat(outW) * 0.34 - backW / 2, y: scaledExtra + (CGFloat(outH) - scaledExtra) * 0.44 - backH / 2, width: backW, height: backH)
        ctx.saveGState()
        ctx.setAlpha(0.92)
        ctx.interpolationQuality = .high
        ctx.draw(leftTilt, in: backRect)
        ctx.restoreGState()

        let frontW = CGFloat(rightTilt.width) * 0.95 * s
        let frontH = CGFloat(rightTilt.height) * 0.95 * s
        let frontRect = CGRect(x: CGFloat(outW) * 0.64 - frontW / 2, y: scaledExtra + (CGFloat(outH) - scaledExtra) * 0.54 - frontH / 2, width: frontW, height: frontH)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: -10 * s, height: -8 * s), blur: 32 * s, color: rgbColor((0, 0, 0), alpha: 0.25))
        ctx.interpolationQuality = .high
        ctx.draw(rightTilt, in: frontRect)
        ctx.restoreGState()

        if watermark.isActive && watermark.placement == .fullCanvasTiled {
            MaskRenderer.drawWatermark(in: ctx, size: CGSize(width: outW, height: outH), options: watermark)
        } else if scaledExtra > 0 {
            drawBottomBadge(
                in: ctx,
                canvasSize: CGSize(width: outW, height: outH),
                bandHeight: scaledExtra,
                watermark: watermark,
                modelName: modelName,
                onDarkBackground: false,
                usePillBacking: true
            )
        }
        return ctx.makeImage() ?? cutout
    }

    private static func drawAppStoreHeroHeader(
        in ctx: CGContext,
        canvasSize: CGSize,
        bandHeight: CGFloat,
        title: String,
        subtitle: String,
        onDarkBackground: Bool
    ) {
        let shortSide = min(canvasSize.width, canvasSize.height)
        let titleSize = max(36, min(96, (shortSide * 0.056).rounded()))
        let subSize = max(20, (titleSize * 0.50).rounded())
        let titleColor = onDarkBackground ? UIColor.white : UIColor(red: 0.08, green: 0.09, blue: 0.12, alpha: 1)
        let subColor = titleColor.withAlphaComponent(0.72)

        let titleAttr = NSAttributedString(
            string: title,
            attributes: [
                .font: UIFont.systemFont(ofSize: titleSize, weight: .bold),
                .foregroundColor: titleColor,
                .kern: -titleSize * 0.02,
            ]
        )
        let titleLine = CTLineCreateWithAttributedString(titleAttr)
        let titleBounds = CTLineGetBoundsWithOptions(titleLine, .useOpticalBounds)

        let centerBandY = canvasSize.height - bandHeight * 0.52
        let hasSub = !subtitle.isEmpty
        let titleY = hasSub ? centerBandY + subSize * 0.35 : centerBandY - titleBounds.height / 2 - titleBounds.origin.y

        ctx.saveGState()
        ctx.textPosition = CGPoint(
            x: canvasSize.width / 2 - titleBounds.width / 2 - titleBounds.origin.x,
            y: titleY
        )
        CTLineDraw(titleLine, ctx)

        if hasSub {
            let subAttr = NSAttributedString(
                string: subtitle,
                attributes: [
                    .font: UIFont.systemFont(ofSize: subSize, weight: .medium),
                    .foregroundColor: subColor,
                ]
            )
            let subLine = CTLineCreateWithAttributedString(subAttr)
            let subBounds = CTLineGetBoundsWithOptions(subLine, .useOpticalBounds)
            ctx.textPosition = CGPoint(
                x: canvasSize.width / 2 - subBounds.width / 2 - subBounds.origin.x,
                y: titleY - subBounds.height - subSize * 0.45
            )
            CTLineDraw(subLine, ctx)
        }
        ctx.restoreGState()
    }

    private static func drawCenteredSingleLine(
        _ string: String,
        in ctx: CGContext,
        center: CGPoint,
        fontSize: CGFloat,
        weight: UIFont.Weight,
        color: UIColor
    ) {
        let attr = NSAttributedString(
            string: string,
            attributes: [
                .font: UIFont.systemFont(ofSize: fontSize, weight: weight),
                .foregroundColor: color,
            ]
        )
        let line = CTLineCreateWithAttributedString(attr)
        let bounds = CTLineGetBoundsWithOptions(line, .useOpticalBounds)
        ctx.saveGState()
        ctx.textPosition = CGPoint(
            x: center.x - bounds.width / 2 - bounds.origin.x,
            y: center.y - bounds.height / 2 - bounds.origin.y
        )
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }

    private static func rotateImage(_ image: CGImage, radians: CGFloat) -> CGImage {
        let w = CGFloat(image.width)
        let h = CGFloat(image.height)
        guard w > 0, h > 0 else { return image }
        let cosA = abs(cos(radians))
        let sinA = abs(sin(radians))
        let rawW = (w * cosA + h * sinA).rounded(.up)
        let rawH = (w * sinA + h * cosA).rounded(.up)
        let (newW, newH) = clampedNativeSize(width: rawW, height: rawH, minShortSide: 16)
        let s = CGFloat(newW) / max(rawW, 1)
        guard let ctx = CGImage.rgbaContext(width: newW, height: newH) else { return image }
        ctx.clear(CGRect(x: 0, y: 0, width: newW, height: newH))
        ctx.interpolationQuality = .high
        ctx.translateBy(x: CGFloat(newW) / 2, y: CGFloat(newH) / 2)
        ctx.rotate(by: radians)
        ctx.draw(image, in: CGRect(x: -w * s / 2, y: -h * s / 2, width: w * s, height: h * s))
        return ctx.makeImage() ?? image
    }

    private static func applyPerspective(cutout: CGImage, leanLeft: Bool) -> CGImage {
        let w = CGFloat(cutout.width)
        let h = CGFloat(cutout.height)
        guard w > 16, h > 16 else { return cutout }

        let ciInput = CIImage(cgImage: cutout)
        guard let filter = CIFilter(name: "CIPerspectiveTransform") else { return cutout }
        filter.setValue(ciInput, forKey: kCIInputImageKey)

        let topLeft: CGPoint
        let topRight: CGPoint
        let botRight: CGPoint
        let botLeft: CGPoint
        if leanLeft {
            topLeft = CGPoint(x: w * 0.03, y: h * 0.99)
            topRight = CGPoint(x: w * 0.94, y: h * 0.91)
            botRight = CGPoint(x: w * 0.96, y: h * 0.07)
            botLeft = CGPoint(x: w * 0.03, y: h * 0.01)
        } else {
            topLeft = CGPoint(x: w * 0.06, y: h * 0.91)
            topRight = CGPoint(x: w * 0.97, y: h * 0.99)
            botRight = CGPoint(x: w * 0.97, y: h * 0.01)
            botLeft = CGPoint(x: w * 0.04, y: h * 0.07)
        }
        filter.setValue(CIVector(cgPoint: topLeft), forKey: "inputTopLeft")
        filter.setValue(CIVector(cgPoint: topRight), forKey: "inputTopRight")
        filter.setValue(CIVector(cgPoint: botRight), forKey: "inputBottomRight")
        filter.setValue(CIVector(cgPoint: botLeft), forKey: "inputBottomLeft")

        guard let output = filter.outputImage else { return cutout }
        let extent = output.extent.integral
        guard extent.width >= 16, extent.height >= 16 else { return cutout }
        return ciContext.createCGImage(output, from: extent, format: .RGBA8, colorSpace: sRGB) ?? cutout
    }

    static func drawBottomBadge(
        in ctx: CGContext,
        canvasSize: CGSize,
        bandHeight: CGFloat,
        watermark: WatermarkOptions,
        modelName: String?,
        onDarkBackground: Bool,
        usePillBacking: Bool
    ) {
        let baseText = watermark.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let fullText: String
        if watermark.showsDeviceModel, let modelName, !modelName.isEmpty {
            fullText = baseText.isEmpty ? modelName : "\(baseText)  ·  \(modelName)"
        } else {
            fullText = baseText
        }
        guard !fullText.isEmpty else { return }

        let shortSide = min(canvasSize.width, canvasSize.height)
        let fontSize = max(16, min(38, (shortSide * 0.025).rounded()))
        let font = UIFont.systemFont(ofSize: fontSize, weight: .semibold)
        let alpha = CGFloat(min(max(watermark.opacity * 2.1, 0.45), 0.96))
        let textColor: UIColor = switch watermark.tint {
        case .white:
            UIColor.white.withAlphaComponent(alpha)
        case .red:
            UIColor(red: 0.88, green: 0.20, blue: 0.22, alpha: alpha)
        case .slate:
            onDarkBackground
                ? UIColor.white.withAlphaComponent(alpha)
                : UIColor(red: 0.14, green: 0.15, blue: 0.18, alpha: alpha)
        }

        let attr = NSAttributedString(
            string: fullText,
            attributes: [
                .font: font,
                .foregroundColor: textColor,
                .kern: fontSize * 0.04,
            ]
        )
        let line = CTLineCreateWithAttributedString(attr)
        let bounds = CTLineGetBoundsWithOptions(line, .useOpticalBounds)
        let centerY = max(bandHeight * 0.52, bounds.height * 0.9)

        if usePillBacking {
            let padX = fontSize * 1.0
            let padY = fontSize * 0.48
            let pillW = bounds.width + padX * 2
            let pillH = bounds.height + padY * 2
            let pillRect = CGRect(
                x: canvasSize.width / 2 - pillW / 2,
                y: centerY - pillH / 2,
                width: pillW,
                height: pillH
            )
            let pillPath = continuousRoundedPath(rect: pillRect, cornerRadius: pillH / 2)
            ctx.saveGState()
            ctx.addPath(pillPath)
            let bgTone: (CGFloat, CGFloat, CGFloat) = (watermark.tint == .white) ? (0.10, 0.10, 0.12) : (0.96, 0.96, 0.98)
            ctx.setFillColor(rgbColor(bgTone, alpha: 0.88))
            ctx.fillPath()
            ctx.addPath(pillPath)
            ctx.setStrokeColor(rgbColor((0.5, 0.5, 0.55), alpha: 0.28))
            ctx.setLineWidth(1.5)
            ctx.strokePath()
            ctx.restoreGState()
        }

        ctx.saveGState()
        ctx.textPosition = CGPoint(
            x: canvasSize.width / 2 - bounds.width / 2 - bounds.origin.x,
            y: centerY - bounds.height / 2 - bounds.origin.y
        )
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }

    private static func rgbColor(_ rgb: (CGFloat, CGFloat, CGFloat), alpha: CGFloat = 1) -> CGColor {
        CGColor(colorSpace: sRGB, components: [rgb.0, rgb.1, rgb.2, alpha])!
    }
}
