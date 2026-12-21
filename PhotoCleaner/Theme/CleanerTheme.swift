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
        case .pureLight: return Color(red: 0.955, green: 0.965, blue: 0.985)
        case .auroraGlass: return Color(red: 0.055, green: 0.072, blue: 0.130)
        case .dawnIvory: return Color(red: 0.976, green: 0.958, blue: 0.928)
        }
    }

    public var primaryAmbientColor: Color? {
        switch self {
        case .midnightDark, .pureLight: return nil
        case .auroraGlass: return Color(red: 0.10, green: 0.78, blue: 0.76)
        case .dawnIvory: return Color(red: 0.95, green: 0.62, blue: 0.30)
        }
    }

    public var secondaryAmbientColor: Color {
        switch self {
        case .midnightDark: return CleanerTheme.brandCyan
        case .pureLight: return CleanerTheme.brandCyan
        case .auroraGlass: return Color(red: 0.56, green: 0.34, blue: 0.96)
        case .dawnIvory: return Color(red: 0.92, green: 0.44, blue: 0.46)
        }
    }

    public var cardFillColor: Color {
        switch self {
        case .midnightDark: return Color(red: 0.13, green: 0.145, blue: 0.185).opacity(0.92)
        case .pureLight: return Color.white.opacity(0.92)
        case .auroraGlass: return Color(red: 0.11, green: 0.14, blue: 0.22).opacity(0.76)
        case .dawnIvory: return Color(red: 1.0, green: 0.988, blue: 0.968).opacity(0.90)
        }
    }

    public var cardBorderColor: Color {
        switch self {
        case .midnightDark: return Color.white.opacity(0.08)
        case .pureLight: return Color.black.opacity(0.06)
        case .auroraGlass: return Color(red: 0.48, green: 0.85, blue: 0.96).opacity(0.16)
        case .dawnIvory: return Color(red: 0.72, green: 0.54, blue: 0.34).opacity(0.14)
        }
    }

    public var previewColors: [Color] {
        switch self {
        case .midnightDark: return [Color(red: 0.085, green: 0.095, blue: 0.125), CleanerTheme.brandIndigo, CleanerTheme.brandCyan]
        case .pureLight: return [Color(red: 0.955, green: 0.965, blue: 0.985), CleanerTheme.brandBlue, CleanerTheme.brandCyan]
        case .auroraGlass: return [Color(red: 0.055, green: 0.072, blue: 0.130), Color(red: 0.10, green: 0.78, blue: 0.76), Color(red: 0.56, green: 0.34, blue: 0.96)]
        case .dawnIvory: return [Color(red: 0.976, green: 0.958, blue: 0.928), Color(red: 0.95, green: 0.62, blue: 0.30), Color(red: 0.92, green: 0.44, blue: 0.46)]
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

public struct CleanerAppearance: Equatable, Sendable {
    public var theme: AppThemePreset = .midnightDark
    public var accentChoice: AppAccentChoice = .dynamic
    public var enableLiquidGlass: Bool = true

    public init(
        theme: AppThemePreset = .midnightDark,
        accentChoice: AppAccentChoice = .dynamic,
        enableLiquidGlass: Bool = true
    ) {
        self.theme = theme
        self.accentChoice = accentChoice
        self.enableLiquidGlass = enableLiquidGlass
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
                color: Color.black.opacity(colorScheme == .dark ? 0.24 : 0.05),
                radius: isHighlighted ? 10 : 6,
                x: 0,
                y: isHighlighted ? 4 : 2
            )
    }
}

/// Restrained iOS 26+ Liquid Glass surface modifier for floating controls, bars & HUD toasts,
/// falling back cleanly to translucent material + specular edge on iOS 17–18 or when disabled.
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
        Group {
            if isCapsule {
                glassContainer(content, shape: Capsule())
            } else {
                glassContainer(content, shape: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
    }

    @ViewBuilder
    private func glassContainer<S: InsettableShape>(_ content: Content, shape: S) -> some View {
        #if compiler(>=6.2)
        if appearance.enableLiquidGlass, #available(iOS 26.0, *) {
            content
                .glassEffect(.regular.tint(tint.opacity(colorScheme == .dark ? 0.16 : 0.10)).interactive(), in: shape)
                .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.34 : 0.12), radius: 16, y: 8)
        } else {
            fallbackGlass(content, shape: shape)
        }
        #else
        fallbackGlass(content, shape: shape)
        #endif
    }

    private func fallbackGlass<S: InsettableShape>(_ content: Content, shape: S) -> some View {
        content
            .background {
                shape
                    .fill(.ultraThinMaterial)
                    .overlay(
                        shape.fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(colorScheme == .dark ? 0.16 : 0.45),
                                    tint.opacity(colorScheme == .dark ? 0.12 : 0.07),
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
                            Color.white.opacity(colorScheme == .dark ? 0.36 : 0.72),
                            tint.opacity(colorScheme == .dark ? 0.42 : 0.30),
                            Color.white.opacity(colorScheme == .dark ? 0.10 : 0.25)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
            )
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.38 : 0.14), radius: 16, y: 7)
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

struct AsyncPhotoThumbnail: View {
    let photo: PhotoItem
    let maxDimension: Int
    let loader: PhotoImageLoader

    @State private var uiImage: UIImage?
    @State private var isLoading = false

    var body: some View {
        Rectangle()
            .fill(Color(.secondarySystemFill))
            .overlay {
                if let uiImage {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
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
