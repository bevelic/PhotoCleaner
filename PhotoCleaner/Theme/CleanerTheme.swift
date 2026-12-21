import SwiftUI

public enum AppThemePreset: String, CaseIterable, Identifiable, Sendable {
    case midnightDark
    case pureLight
    case auroraGlass
    case dawnIvory

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .midnightDark: return L10n.t("默认暗黑", "Midnight Dark")
        case .pureLight: return L10n.t("默认亮色", "Pure Light")
        case .auroraGlass: return L10n.t("极光玻璃", "Aurora Glass")
        case .dawnIvory: return L10n.t("晨曦暖玉", "Dawn Ivory")
        }
    }

    public var subtitle: String {
        switch self {
        case .midnightDark: return L10n.t("深邃午夜蓝黑，经典护眼高对比", "Deep midnight slate with crisp contrast")
        case .pureLight: return L10n.t("通透洁净浅色，贴合原生浅色体验", "Clean native light canvas and airy cards")
        case .auroraGlass: return L10n.t("深海靛紫极光光晕与冷调通透玻璃", "Deep indigo-teal aurora with cool translucent glass")
        case .dawnIvory: return L10n.t("温润米白象牙底色与柔光晨曦暖调", "Warm ivory canvas with soft amber sunlight glow")
        }
    }

    public var colorScheme: ColorScheme {
        switch self {
        case .midnightDark, .auroraGlass: return .dark
        case .pureLight, .dawnIvory: return .light
        }
    }

    public var isDark: Bool {
        colorScheme == .dark
    }

    public var canvasBaseColor: Color {
        switch self {
        case .midnightDark: return Color(red: 0.085, green: 0.095, blue: 0.125)
        case .pureLight: return Color(red: 0.935, green: 0.948, blue: 0.972)
        case .auroraGlass: return Color(red: 0.055, green: 0.072, blue: 0.130)
        case .dawnIvory: return Color(red: 0.956, green: 0.934, blue: 0.898)
        }
    }

    public var primaryAmbientColor: Color? {
        switch self {
        case .midnightDark, .pureLight: return nil
        case .auroraGlass: return Color(red: 0.10, green: 0.78, blue: 0.76)
        case .dawnIvory: return Color(red: 0.94, green: 0.60, blue: 0.28)
        }
    }

    public var secondaryAmbientColor: Color {
        switch self {
        case .midnightDark: return CleanerTheme.brandCyan
        case .pureLight: return CleanerTheme.brandCyan
        case .auroraGlass: return Color(red: 0.56, green: 0.34, blue: 0.96)
        case .dawnIvory: return Color(red: 0.90, green: 0.42, blue: 0.44)
        }
    }

    public var cardFillColor: Color {
        switch self {
        case .midnightDark: return Color(red: 0.13, green: 0.145, blue: 0.185).opacity(0.92)
        case .pureLight: return Color.white.opacity(0.94)
        case .auroraGlass: return Color(red: 0.11, green: 0.14, blue: 0.22).opacity(0.76)
        case .dawnIvory: return Color(red: 0.996, green: 0.986, blue: 0.970).opacity(0.95)
        }
    }

    public var cardBorderColor: Color {
        switch self {
        case .midnightDark: return Color.white.opacity(0.08)
        case .pureLight: return Color.black.opacity(0.09)
        case .auroraGlass: return Color(red: 0.48, green: 0.85, blue: 0.96).opacity(0.18)
        case .dawnIvory: return Color(red: 0.58, green: 0.44, blue: 0.28).opacity(0.16)
        }
    }

    public var controlFillColor: Color {
        switch self {
        case .midnightDark: return Color.white.opacity(0.085)
        case .pureLight: return Color(red: 0.895, green: 0.912, blue: 0.945).opacity(0.92)
        case .auroraGlass: return Color(red: 0.16, green: 0.21, blue: 0.32).opacity(0.78)
        case .dawnIvory: return Color(red: 0.912, green: 0.878, blue: 0.830).opacity(0.92)
        }
    }

    public var controlBorderColor: Color {
        switch self {
        case .midnightDark: return Color.white.opacity(0.14)
        case .pureLight: return Color.black.opacity(0.15)
        case .auroraGlass: return Color(red: 0.52, green: 0.86, blue: 0.98).opacity(0.24)
        case .dawnIvory: return Color(red: 0.46, green: 0.34, blue: 0.20).opacity(0.22)
        }
    }

    public var previewColors: [Color] {
        switch self {
        case .midnightDark: return [Color(red: 0.085, green: 0.095, blue: 0.125), CleanerTheme.brandIndigo, CleanerTheme.brandCyan]
        case .pureLight: return [Color(red: 0.935, green: 0.948, blue: 0.972), CleanerTheme.brandBlue, CleanerTheme.brandCyan]
        case .auroraGlass: return [Color(red: 0.055, green: 0.072, blue: 0.130), Color(red: 0.10, green: 0.78, blue: 0.76), Color(red: 0.56, green: 0.34, blue: 0.96)]
        case .dawnIvory: return [Color(red: 0.956, green: 0.934, blue: 0.898), Color(red: 0.94, green: 0.60, blue: 0.28), Color(red: 0.90, green: 0.42, blue: 0.44)]
        }
    }
}

public enum AppAccentChoice: String, CaseIterable, Identifiable, Sendable {
    case dynamic
    case indigo
    case cyan
    case emerald
    case amber
    case rose

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .dynamic: return L10n.t("招牌紫粉", "Signature")
        case .indigo: return L10n.t("经典靛蓝", "Indigo")
        case .cyan: return L10n.t("极光青", "Cyan")
        case .emerald: return L10n.t("翡翠绿", "Emerald")
        case .amber: return L10n.t("琥珀金", "Amber")
        case .rose: return L10n.t("珊瑚粉", "Rose")
        }
    }

    public var color: Color {
        switch self {
        case .dynamic: return CleanerTheme.brandAccent
        case .indigo: return CleanerTheme.brandIndigo
        case .cyan: return CleanerTheme.brandCyan
        case .emerald: return CleanerTheme.brandEmerald
        case .amber: return CleanerTheme.brandAmber
        case .rose: return CleanerTheme.brandRose
        }
    }
}

public enum ToastStylePreset: String, CaseIterable, Identifiable, Sendable {
    case liquidGlass
    case tintedPill
    case elevatedCard
    case minimal

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .liquidGlass: return L10n.t("液态柔光", "Liquid Glow")
        case .tintedPill: return L10n.t("语义微彩", "Tinted Pill")
        case .elevatedCard: return L10n.t("高对比悬浮", "Elevated Card")
        case .minimal: return L10n.t("极简轻盈", "Minimal")
        }
    }

    public var subtitle: String {
        switch self {
        case .liquidGlass: return L10n.t("通透液态玻璃配柔和光晕，兼顾灵动与醒目", "Translucent liquid glass with balanced luminous presence")
        case .tintedPill: return L10n.t("轻盈语义微彩胶囊，清晰区分提示类型", "Soft semantic color tint for instant visual clarity")
        case .elevatedCard: return L10n.t("原生浮层质感配左侧色条，稳重高对比", "Crisp floating card with left semantic accent bar")
        case .minimal: return L10n.t("低调纯净半透明胶囊，最小化视觉打扰", "Subtle, clean frosted pill with minimal distraction")
        }
    }
}

public struct CleanerAppearance: Equatable, Sendable {
    public var theme: AppThemePreset = .midnightDark
    public var accentChoice: AppAccentChoice = .dynamic
    public var enableLiquidGlass: Bool = true
    public var toastStyle: ToastStylePreset = .liquidGlass
    public var toastDuration: Double = 3.0

    public init(
        theme: AppThemePreset = .midnightDark,
        accentChoice: AppAccentChoice = .dynamic,
        enableLiquidGlass: Bool = true,
        toastStyle: ToastStylePreset = .liquidGlass,
        toastDuration: Double = 3.0
    ) {
        self.theme = theme
        self.accentChoice = accentChoice
        self.enableLiquidGlass = enableLiquidGlass
        self.toastStyle = toastStyle
        self.toastDuration = toastDuration
    }

    public var resolvedAccent: Color {
        accentChoice.color
    }

    public var heroGradient: LinearGradient {
        switch accentChoice {
        case .dynamic:
            return LinearGradient(
                colors: [CleanerTheme.brandIndigo, CleanerTheme.brandAccent],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .indigo:
            return LinearGradient(
                colors: [CleanerTheme.brandIndigo, CleanerTheme.brandBlue],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .cyan:
            return LinearGradient(
                colors: [CleanerTheme.brandBlue, CleanerTheme.brandCyan],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .emerald:
            return LinearGradient(
                colors: [CleanerTheme.brandEmerald, CleanerTheme.brandCyan],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .amber:
            return LinearGradient(
                colors: [CleanerTheme.brandAmber, Color(red: 0.94, green: 0.45, blue: 0.16)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .rose:
            return LinearGradient(
                colors: [CleanerTheme.brandRose, CleanerTheme.brandAccent],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
}

private struct CleanerAppearanceKey: EnvironmentKey {
    static let defaultValue = CleanerAppearance()
}

extension EnvironmentValues {
    public var cleanerAppearance: CleanerAppearance {
        get { self[CleanerAppearanceKey.self] }
        set { self[CleanerAppearanceKey.self] = newValue }
    }
}

enum CleanerTheme {
    static let brandAccent = Color(red: 0.72, green: 0.34, blue: 0.96)
    static let brandIndigo = Color(red: 0.38, green: 0.42, blue: 0.98)
    static let brandCyan = Color(red: 0.06, green: 0.68, blue: 0.90)
    static let brandEmerald = Color(red: 0.16, green: 0.78, blue: 0.56)
    static let brandAmber = Color(red: 0.96, green: 0.66, blue: 0.18)
    static let brandCoral = Color(red: 0.95, green: 0.34, blue: 0.38)
    static let brandRose = Color(red: 0.94, green: 0.28, blue: 0.48)
    static let brandBlue = Color(red: 0.25, green: 0.58, blue: 0.98)

    static let heroGradient = LinearGradient(
        colors: [brandIndigo, brandAccent],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let aiGradient = LinearGradient(
        colors: [Color(red: 0.26, green: 0.54, blue: 0.98), brandAccent],
        startPoint: .leading,
        endPoint: .trailing
    )

    static let destructiveGradient = LinearGradient(
        colors: [Color(red: 0.95, green: 0.32, blue: 0.36), Color(red: 0.86, green: 0.18, blue: 0.34)],
        startPoint: .leading,
        endPoint: .trailing
    )
}

// MARK: - Ambient Canvas Background

struct CleanerCanvasBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.cleanerAppearance) private var appearance

    var body: some View {
        let primaryGlow = appearance.theme.primaryAmbientColor ?? appearance.resolvedAccent
        let secondaryGlow = appearance.theme.secondaryAmbientColor
        let isSpecial = appearance.theme == .auroraGlass || appearance.theme == .dawnIvory

        ZStack {
            appearance.theme.canvasBaseColor

            RadialGradient(
                colors: [
                    primaryGlow.opacity(isSpecial ? (colorScheme == .dark ? 0.24 : 0.16) : (colorScheme == .dark ? 0.15 : 0.08)),
                    Color.clear
                ],
                center: .topTrailing,
                startRadius: 15,
                endRadius: 420
            )

            RadialGradient(
                colors: [
                    secondaryGlow.opacity(isSpecial ? (colorScheme == .dark ? 0.17 : 0.11) : (colorScheme == .dark ? 0.09 : 0.05)),
                    Color.clear
                ],
                center: .bottomLeading,
                startRadius: 10,
                endRadius: 380
            )
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.4), value: primaryGlow)
        .animation(.easeInOut(duration: 0.4), value: appearance.theme)
    }
}

// MARK: - Themed Card & Liquid Glass Modifiers

struct CleanerCardStyle: ViewModifier {
    var cornerRadius: CGFloat = 16
    var isHighlighted: Bool = false
    var highlightColor: Color? = nil

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.cleanerAppearance) private var appearance

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let borderHighlight = highlightColor ?? appearance.resolvedAccent

        content
            .background {
                if appearance.enableLiquidGlass && appearance.theme == .auroraGlass {
                    shape
                        .fill(.ultraThinMaterial)
                        .overlay(shape.fill(appearance.theme.cardFillColor))
                } else {
                    shape.fill(appearance.theme.cardFillColor)
                }
            }
            .overlay(
                shape.strokeBorder(
                    isHighlighted
                        ? AnyShapeStyle(borderHighlight.opacity(0.6))
                        : (appearance.enableLiquidGlass
                           ? AnyShapeStyle(LinearGradient(
                               colors: [
                                   Color.white.opacity(colorScheme == .dark ? 0.16 : 0.65),
                                   appearance.theme.cardBorderColor
                               ],
                               startPoint: .top,
                               endPoint: .bottom
                           ))
                           : AnyShapeStyle(appearance.theme.cardBorderColor)),
                    lineWidth: isHighlighted ? 1.5 : 1
                )
            )
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.24 : 0.055),
                radius: isHighlighted ? 10 : 6,
                x: 0,
                y: isHighlighted ? 4 : 2
            )
    }
}

struct CleanerLiquidGlassModifier<S: InsettableShape>: ViewModifier {
    let shape: S
    var tint: Color = .clear
    var interactive: Bool = false

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.cleanerAppearance) private var appearance

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if appearance.enableLiquidGlass, #available(iOS 26.0, *) {
            if interactive {
                content.glassEffect(.regular.tint(tint).interactive(), in: shape)
            } else {
                content.glassEffect(.regular.tint(tint), in: shape)
            }
        } else {
            fallbackSurface(content)
        }
        #else
        fallbackSurface(content)
        #endif
    }

    private func fallbackSurface(_ content: Content) -> some View {
        content
            .background {
                shape
                    .fill(.ultraThinMaterial)
                    .overlay(
                        shape.fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(colorScheme == .dark ? 0.14 : 0.42),
                                    tint,
                                    Color.clear
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    )
            }
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(colorScheme == .dark ? 0.30 : 0.72),
                            Color.white.opacity(colorScheme == .dark ? 0.08 : 0.20)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.9
                )
            )
    }
}

struct LiquidGlassToastModifier: ViewModifier {
    var tint: Color = CleanerTheme.brandCyan
    var isCapsule: Bool = false

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.cleanerAppearance) private var appearance

    func body(content: Content) -> some View {
        let style = appearance.toastStyle
        let effectiveCapsule = isCapsule && style != .elevatedCard

        Group {
            if effectiveCapsule {
                styledContainer(content, shape: Capsule(), style: style)
            } else {
                styledContainer(
                    content,
                    shape: RoundedRectangle(cornerRadius: style == .elevatedCard ? 14 : 20, style: .continuous),
                    style: style
                )
            }
        }
    }

    @ViewBuilder
    private func styledContainer<S: InsettableShape>(_ content: Content, shape: S, style: ToastStylePreset) -> some View {
        switch style {
        case .liquidGlass:
            liquidGlowSurface(content, shape: shape)
        case .tintedPill:
            tintedPillSurface(content, shape: shape)
        case .elevatedCard:
            elevatedCardSurface(content, shape: shape)
        case .minimal:
            minimalSurface(content, shape: shape)
        }
    }

    @ViewBuilder
    private func liquidGlowSurface<S: InsettableShape>(_ content: Content, shape: S) -> some View {
        let luminousOverlay = LinearGradient(
            colors: [
                Color.white.opacity(colorScheme == .dark ? 0.14 : 0.65),
                tint.opacity(colorScheme == .dark ? 0.16 : 0.10)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        #if compiler(>=6.2)
        if appearance.enableLiquidGlass, #available(iOS 26.0, *) {
            content
                .background(shape.fill(luminousOverlay))
                .glassEffect(.regular.tint(tint.opacity(colorScheme == .dark ? 0.24 : 0.14)).interactive(), in: shape)
                .overlay(
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(colorScheme == .dark ? 0.42 : 0.85),
                                tint.opacity(colorScheme == .dark ? 0.48 : 0.34)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.9
                    )
                )
                .shadow(color: tint.opacity(colorScheme == .dark ? 0.24 : 0.14), radius: 14, y: 6)
                .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.36 : 0.12), radius: 18, y: 8)
        } else {
            fallbackGlass(content, shape: shape, tintStrength: colorScheme == .dark ? 0.18 : 0.11, borderBoost: true)
        }
        #else
        fallbackGlass(content, shape: shape, tintStrength: colorScheme == .dark ? 0.18 : 0.11, borderBoost: true)
        #endif
    }

    @ViewBuilder
    private func tintedPillSurface<S: InsettableShape>(_ content: Content, shape: S) -> some View {
        let fill = shape
            .fill(.regularMaterial)
            .overlay(shape.fill(tint.opacity(colorScheme == .dark ? 0.24 : 0.15)))
        content
            .background(fill)
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            tint.opacity(colorScheme == .dark ? 0.62 : 0.48),
                            Color.white.opacity(colorScheme == .dark ? 0.22 : 0.60)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.1
                )
            )
            .shadow(color: tint.opacity(colorScheme == .dark ? 0.28 : 0.16), radius: 14, y: 6)
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.34 : 0.10), radius: 14, y: 6)
    }

    @ViewBuilder
    private func elevatedCardSurface<S: InsettableShape>(_ content: Content, shape: S) -> some View {
        content
            .padding(.leading, 8)
            .background {
                shape
                    .fill(colorScheme == .dark
                          ? Color(red: 0.16, green: 0.18, blue: 0.23).opacity(0.96)
                          : Color.white.opacity(0.97))
            }
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(tint)
                    .frame(width: 3.5)
                    .padding(.vertical, 8)
                    .padding(.leading, 6)
            }
            .overlay(
                shape.strokeBorder(
                    colorScheme == .dark ? Color.white.opacity(0.16) : Color.black.opacity(0.09),
                    lineWidth: 1
                )
            )
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.46 : 0.16), radius: 18, y: 8)
    }

    @ViewBuilder
    private func minimalSurface<S: InsettableShape>(_ content: Content, shape: S) -> some View {
        #if compiler(>=6.2)
        if appearance.enableLiquidGlass, #available(iOS 26.0, *) {
            content
                .glassEffect(.regular, in: shape)
                .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.26 : 0.08), radius: 12, y: 5)
        } else {
            fallbackGlass(content, shape: shape, tintStrength: 0.03, borderBoost: false)
        }
        #else
        fallbackGlass(content, shape: shape, tintStrength: 0.03, borderBoost: false)
        #endif
    }

    private func fallbackGlass<S: InsettableShape>(
        _ content: Content,
        shape: S,
        tintStrength: Double,
        borderBoost: Bool
    ) -> some View {
        content
            .background {
                shape
                    .fill(.ultraThinMaterial)
                    .overlay(
                        shape.fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(colorScheme == .dark ? (borderBoost ? 0.18 : 0.10) : 0.52),
                                    tint.opacity(tintStrength),
                                    Color.clear
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    )
            }
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(colorScheme == .dark ? (borderBoost ? 0.38 : 0.22) : 0.78),
                            tint.opacity(borderBoost ? (colorScheme == .dark ? 0.44 : 0.32) : 0.14),
                            Color.white.opacity(colorScheme == .dark ? 0.10 : 0.25)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
            )
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.40 : 0.14), radius: 16, y: 7)
    }
}

extension View {
    func cleanerCard(cornerRadius: CGFloat = 16, isHighlighted: Bool = false, highlightColor: Color? = nil) -> some View {
        modifier(CleanerCardStyle(cornerRadius: cornerRadius, isHighlighted: isHighlighted, highlightColor: highlightColor))
    }

    func cleanerLiquidGlass<S: InsettableShape>(
        in shape: S,
        tint: Color = .clear,
        interactive: Bool = false
    ) -> some View {
        modifier(CleanerLiquidGlassModifier(shape: shape, tint: tint, interactive: interactive))
    }

    func liquidGlassToast(tint: Color = CleanerTheme.brandCyan, isCapsule: Bool = false) -> some View {
        modifier(LiquidGlassToastModifier(tint: tint, isCapsule: isCapsule))
    }
}

struct ToastCloseButton: View {
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(colorScheme == .dark ? Color.white.opacity(0.13) : Color.black.opacity(0.07))
                Circle()
                    .strokeBorder(
                        colorScheme == .dark ? Color.white.opacity(0.20) : Color.black.opacity(0.10),
                        lineWidth: 0.75
                    )
                Image(systemName: "xmark")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .frame(width: 22, height: 22)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
    }
}

struct BadgePill: View {
    let text: String
    let color: Color
    var icon: String? = nil

    var body: some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon)
                    .font(.caption2.weight(.semibold))
            }
            Text(text)
                .font(.caption2.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(color.opacity(0.14), in: Capsule())
    }
}

/// Unified aspect-fit thumbnail view preserving original photo framing (never crops faces or tops of portraits).
struct AsyncPhotoThumbnail: View {
    let photo: PhotoItem
    let maxDimension: Int
    let loader: PhotoImageLoader

    @State private var uiImage: UIImage?
    @State private var isLoading = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Rectangle()
            .fill(colorScheme == .dark ? Color.black.opacity(0.28) : Color.black.opacity(0.055))
            .overlay {
                if let uiImage {
                    Image(uiImage: uiImage)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                } else if isLoading {
                    ProgressView()
                } else {
                    Image(systemName: photo.isVideo ? "video" : "photo")
                        .foregroundStyle(.tertiary)
                }
            }
            .clipped()
            .contentShape(Rectangle())
            .task(id: "\(photo.id)-\(maxDimension)") {
                isLoading = true
                uiImage = await loader.loadUIImage(for: photo, maxPixelDimension: maxDimension, allowNetwork: true)
                isLoading = false
            }
    }
}

/// Loads an aspect-fit thumbnail directly from an opaque photo ID (e.g. `"ph://<localID>"`) for the Ignored subpage.
struct AsyncPhotoIDThumbnail: View {
    let photoID: String
    let maxDimension: Int
    let loader: PhotoImageLoader

    @State private var uiImage: UIImage?
    @State private var isLoading = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Rectangle()
            .fill(colorScheme == .dark ? Color.black.opacity(0.28) : Color.black.opacity(0.055))
            .overlay {
                if let uiImage {
                    Image(uiImage: uiImage)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                } else if isLoading {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: "photo")
                        .foregroundStyle(.tertiary)
                }
            }
            .clipped()
            .contentShape(Rectangle())
            .task(id: "\(photoID)-\(maxDimension)") {
                isLoading = true
                uiImage = await loader.loadUIImage(forPhotoID: photoID, maxPixelDimension: maxDimension, allowNetwork: true)
                isLoading = false
            }
    }
}
