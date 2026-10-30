import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

public enum BrandTheme {
    // MARK: - Semantic Color Tokens (Section 02)

    /// Canvas / Midnight: #090B0D in dark mode, high-contrast warm alabaster #F5F7F8 in light mode
    public static let canvasMidnight = dynamicColor(
        darkHex: 0x090B0D,
        darkHighContrastHex: 0x050608,
        lightHex: 0xF5F7F8,
        lightHighContrastHex: 0xFFFFFF
    )

    /// Surface / Graphite: #14181B in dark mode, #FFFFFF in light mode
    public static let surfaceGraphite = dynamicColor(
        darkHex: 0x14181B,
        darkHighContrastHex: 0x181D21,
        lightHex: 0xFFFFFF,
        lightHighContrastHex: 0xF4F6F7
    )

    /// Raised Surface: #1B2024 in dark mode, #EBEEF0 in light mode
    public static let raisedSurface = dynamicColor(
        darkHex: 0x1B2024,
        darkHighContrastHex: 0x242A30,
        lightHex: 0xEBEEF0,
        lightHighContrastHex: 0xDDE2E6
    )

    /// Work Green: #38D98A in dark mode, high-contrast #0E8A4D in light mode
    public static let workGreen = dynamicColor(
        darkHex: 0x38D98A,
        darkHighContrastHex: 0x52F2A2,
        lightHex: 0x0E8A4D,
        lightHighContrastHex: 0x086B3A
    )

    /// Relax Neutral: #AAB2B8 in dark mode, #525C65 in light mode
    public static let relaxNeutral = dynamicColor(
        darkHex: 0xAAB2B8,
        darkHighContrastHex: 0xC6CFD6,
        lightHex: 0x525C65,
        lightHighContrastHex: 0x384047
    )

    /// Text Primary: #F4F6F7 in dark mode, #0D1114 in light mode
    public static let textPrimary = dynamicColor(
        darkHex: 0xF4F6F7,
        darkHighContrastHex: 0xFFFFFF,
        lightHex: 0x0D1114,
        lightHighContrastHex: 0x000000
    )

    /// Text Secondary: #98A1A8 in dark mode, #4E5861 in light mode
    public static let textSecondary = dynamicColor(
        darkHex: 0x98A1A8,
        darkHighContrastHex: 0xBFC8CF,
        lightHex: 0x4E5861,
        lightHighContrastHex: 0x2F363C
    )

    /// Divider: #293035 in dark mode, #D5DCE0 in light mode
    public static let divider = dynamicColor(
        darkHex: 0x293035,
        darkHighContrastHex: 0x434E57,
        lightHex: 0xD5DCE0,
        lightHighContrastHex: 0x9AA5AE
    )

    /// Alert Red: #FF5A5F in dark mode, #C92A2F in light mode
    public static let alertRed = dynamicColor(
        darkHex: 0xFF5A5F,
        darkHighContrastHex: 0xFF7A7E,
        lightHex: 0xC92A2F,
        lightHighContrastHex: 0xA3191E
    )

    // MARK: - Explicit Dark Tokens for Widgets & Fixed Midnight Contexts

    public static let midnightFixed = Color(red: 9.0 / 255.0, green: 11.0 / 255.0, blue: 13.0 / 255.0)
    public static let graphiteFixed = Color(red: 20.0 / 255.0, green: 24.0 / 255.0, blue: 27.0 / 255.0)
    public static let raisedFixed = Color(red: 27.0 / 255.0, green: 32.0 / 255.0, blue: 36.0 / 255.0)
    public static let workGreenFixed = Color(red: 56.0 / 255.0, green: 217.0 / 255.0, blue: 138.0 / 255.0)
    public static let relaxNeutralFixed = Color(red: 170.0 / 255.0, green: 178.0 / 255.0, blue: 184.0 / 255.0)
    public static let textPrimaryFixed = Color(red: 244.0 / 255.0, green: 246.0 / 255.0, blue: 247.0 / 255.0)
    public static let textSecondaryFixed = Color(red: 152.0 / 255.0, green: 161.0 / 255.0, blue: 168.0 / 255.0)
    public static let dividerFixed = Color(red: 41.0 / 255.0, green: 48.0 / 255.0, blue: 53.0 / 255.0)
    public static let alertRedFixed = Color(red: 255.0 / 255.0, green: 90.0 / 255.0, blue: 95.0 / 255.0)

    // MARK: - Spacing & Radii Constants (Base 4pt Grid)

    public static let screenGutter: CGFloat = 20
    public static let cardPadding: CGFloat = 18
    public static let cardCornerRadius: CGFloat = 20
    public static let controlCornerRadius: CGFloat = 14
    public static let spacingXS: CGFloat = 4
    public static let spacingSM: CGFloat = 8
    public static let spacingMD: CGFloat = 12
    public static let spacingLG: CGFloat = 16
    public static let spacingXL: CGFloat = 24
    public static let spacingXXL: CGFloat = 32

    public static func color(for category: AppCategoryClass) -> Color {
        switch category {
        case .work: return workGreen
        case .relax: return relaxNeutral
        case .unclassified: return textSecondary
        case .excluded: return divider
        }
    }

    private static func dynamicColor(
        darkHex: UInt32,
        darkHighContrastHex: UInt32,
        lightHex: UInt32,
        lightHighContrastHex: UInt32
    ) -> Color {
        #if canImport(UIKit)
        return Color(UIColor { traits in
            let isDark = traits.userInterfaceStyle != .light
            let isHighContrast = traits.accessibilityContrast == .high
            let hex: UInt32
            if isDark {
                hex = isHighContrast ? darkHighContrastHex : darkHex
            } else {
                hex = isHighContrast ? lightHighContrastHex : lightHex
            }
            let r = CGFloat((hex >> 16) & 0xFF) / 255.0
            let g = CGFloat((hex >> 8) & 0xFF) / 255.0
            let b = CGFloat(hex & 0xFF) / 255.0
            return UIColor(red: r, green: g, blue: b, alpha: 1.0)
        })
        #else
        let r = Double((darkHex >> 16) & 0xFF) / 255.0
        let g = Double((darkHex >> 8) & 0xFF) / 255.0
        return Color(red: r, green: g, blue: b)
        #endif
    }

    // MARK: - Sophisticated Typography Helpers
    
    public static func displayFont(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    public static func roundedMetricFont(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded).monospacedDigit()
    }

    public static func captionFont(size: CGFloat = 11, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .default)
    }
}

// MARK: - Opaque Graphite Card Modifier (For Data Cards & Chart Surfaces)

public struct GraphiteCardModifier: ViewModifier {
    @Environment(\.colorSchemeContrast) private var contrast
    public var padding: CGFloat
    public var cornerRadius: CGFloat
    public var isRaised: Bool

    public init(
        padding: CGFloat = BrandTheme.cardPadding,
        cornerRadius: CGFloat = BrandTheme.cardCornerRadius,
        isRaised: Bool = false
    ) {
        self.padding = padding
        self.cornerRadius = cornerRadius
        self.isRaised = isRaised
    }

    public func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(isRaised ? BrandTheme.raisedSurface : BrandTheme.surfaceGraphite)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                    BrandTheme.divider.opacity(0.8),
                    lineWidth: contrast == .increased ? 1.5 : 1.0
                )
            )
    }
}

// MARK: - Selective Liquid Glass Modifier (Translucent glass with specular highlight and depth shadow)

public struct SelectiveGlassModifier<S: InsettableShape>: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    public let shape: S

    public init(shape: S) {
        self.shape = shape
    }

    public func body(content: Content) -> some View {
        if reduceTransparency || contrast == .increased {
            content
                .background(
                    shape.fill(BrandTheme.raisedSurface)
                )
                .overlay(
                    shape.strokeBorder(BrandTheme.divider, lineWidth: contrast == .increased ? 2.0 : 1.0)
                )
        } else {
            content
                .background {
                    ZStack {
                        shape
                            .fill(.ultraThinMaterial)
                        shape
                            .fill(Color(white: 0.16).opacity(0.42))
                        shape
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.12),
                                        Color.clear,
                                        Color.black.opacity(0.15)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
                }
                .overlay {
                    // Specular glass highlight bevel on top-leading edge
                    shape
                        .strokeBorder(
                            LinearGradient(
                                stops: [
                                    .init(color: Color.white.opacity(0.65), location: 0.0),
                                    .init(color: Color.white.opacity(0.20), location: 0.35),
                                    .init(color: Color.white.opacity(0.04), location: 0.80),
                                    .init(color: Color.black.opacity(0.30), location: 1.0)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.2
                        )
                }
                .shadow(color: Color.black.opacity(0.45), radius: 24, x: 0, y: 12)
                .shadow(color: Color.black.opacity(0.25), radius: 6, x: 0, y: 2)
        }
    }
}

public extension View {
    func graphiteCard(
        padding: CGFloat = BrandTheme.cardPadding,
        cornerRadius: CGFloat = BrandTheme.cardCornerRadius,
        isRaised: Bool = false
    ) -> some View {
        modifier(GraphiteCardModifier(padding: padding, cornerRadius: cornerRadius, isRaised: isRaised))
    }

    func selectiveGlass<S: InsettableShape>(in shape: S) -> some View {
        modifier(SelectiveGlassModifier(shape: shape))
    }
}
