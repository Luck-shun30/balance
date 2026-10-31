import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

public enum BrandTheme {
    // MARK: - Light Theme & Neo-Brutalist Colors

    /// Canvas Background: Crisp white in light mode; Midnight deep black in dark mode
    public static let canvasMidnight = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 14.0 / 255.0, green: 14.0 / 255.0, blue: 16.0 / 255.0, alpha: 1.0) // #0E0E10
            : UIColor(red: 255.0 / 255.0, green: 255.0 / 255.0, blue: 255.0 / 255.0, alpha: 1.0) // #FFFFFF
    })
    public static let canvasWhite = Color.white
    public static let canvasPaper = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 20.0 / 255.0, green: 20.0 / 255.0, blue: 24.0 / 255.0, alpha: 1.0)
            : UIColor(red: 250.0 / 255.0, green: 250.0 / 255.0, blue: 248.0 / 255.0, alpha: 1.0)
    })

    /// Foreground Card Surface: Pure white in light; Dark graphite in dark mode
    public static let surfaceGraphite = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 26.0 / 255.0, green: 26.0 / 255.0, blue: 30.0 / 255.0, alpha: 1.0) // #1A1A1E
            : UIColor(red: 255.0 / 255.0, green: 255.0 / 255.0, blue: 255.0 / 255.0, alpha: 1.0) // #FFFFFF
    })
    public static let raisedSurface = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 39.0 / 255.0, green: 39.0 / 255.0, blue: 42.0 / 255.0, alpha: 1.0) // #27272A
            : UIColor(red: 245.0 / 255.0, green: 245.0 / 255.0, blue: 242.0 / 255.0, alpha: 1.0) // #F5F5F2
    })

    /// Neo-Brutal Solid Ink Black in light mode / Pure White in dark mode
    public static let inkBlack = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 255.0 / 255.0, green: 255.0 / 255.0, blue: 255.0 / 255.0, alpha: 1.0)
            : UIColor(red: 16.0 / 255.0, green: 16.0 / 255.0, blue: 18.0 / 255.0, alpha: 1.0)
    })
    public static let textPrimary = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 255.0 / 255.0, green: 255.0 / 255.0, blue: 255.0 / 255.0, alpha: 1.0)
            : UIColor(red: 16.0 / 255.0, green: 16.0 / 255.0, blue: 18.0 / 255.0, alpha: 1.0)
    })
    public static let textSecondary = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 156.0 / 255.0, green: 163.0 / 255.0, blue: 175.0 / 255.0, alpha: 1.0) // #9CA3AF
            : UIColor(red: 90.0 / 255.0, green: 94.0 / 255.0, blue: 102.0 / 255.0, alpha: 1.0) // #5A5E66
    })
    public static let divider = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 45.0 / 255.0, green: 45.0 / 255.0, blue: 53.0 / 255.0, alpha: 1.0)
            : UIColor(red: 228.0 / 255.0, green: 231.0 / 255.0, blue: 236.0 / 255.0, alpha: 1.0)
    })
    public static let cardBorder = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 65.0 / 255.0, green: 65.0 / 255.0, blue: 72.0 / 255.0, alpha: 1.0)
            : UIColor(red: 0.0, green: 0.0, blue: 0.0, alpha: 1.0)
    })

    /// Neo-Brutal Accent Colors
    public static let workGreen = Color(red: 22.0 / 255.0, green: 163.0 / 255.0, blue: 74.0 / 255.0) // Accent green #16A34A
    public static let relaxNeutral = Color(red: 100.0 / 255.0, green: 116.0 / 255.0, blue: 139.0 / 255.0) // Comic slate #64748B
    public static let alertRed = Color(red: 239.0 / 255.0, green: 68.0 / 255.0, blue: 68.0 / 255.0)

    /// Neo-Brutalist Offset Shadow Pastels (from image copy 2 and image copy 4)
    public static let shadowPeach = Color(red: 254.0 / 255.0, green: 237.0 / 255.0, blue: 218.0 / 255.0) // Soft peach
    public static let shadowMint = Color(red: 220.0 / 255.0, green: 252.0 / 255.0, blue: 231.0 / 255.0) // Pastel green
    public static let shadowPurple = Color(red: 237.0 / 255.0, green: 233.0 / 255.0, blue: 254.0 / 255.0) // Pastel purple
    public static let shadowYellow = Color(red: 254.0 / 255.0, green: 240.0 / 255.0, blue: 138.0 / 255.0) // Pastel yellow
    public static let shadowBlack = Color.black

    // MARK: - Explicit Fixed Colors for Badges & Accents
    public static let midnightFixed = Color(red: 16.0 / 255.0, green: 16.0 / 255.0, blue: 18.0 / 255.0)
    public static let whiteFixed = Color.white
    public static let graphiteFixed = Color.white
    public static let raisedFixed = Color(red: 245.0 / 255.0, green: 245.0 / 255.0, blue: 242.0 / 255.0)
    public static let workGreenFixed = Color(red: 22.0 / 255.0, green: 163.0 / 255.0, blue: 74.0 / 255.0)
    public static let relaxNeutralFixed = Color(red: 100.0 / 255.0, green: 116.0 / 255.0, blue: 139.0 / 255.0)
    public static let textPrimaryFixed = Color(red: 16.0 / 255.0, green: 16.0 / 255.0, blue: 18.0 / 255.0)
    public static let textSecondaryFixed = Color(red: 90.0 / 255.0, green: 94.0 / 255.0, blue: 102.0 / 255.0)
    public static let dividerFixed = Color(red: 228.0 / 255.0, green: 231.0 / 255.0, blue: 236.0 / 255.0)
    public static let alertRedFixed = Color(red: 239.0 / 255.0, green: 68.0 / 255.0, blue: 68.0 / 255.0)

    // MARK: - Spacing & Radii Constants
    public static let screenGutter: CGFloat = 20
    public static let cardPadding: CGFloat = 16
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

    // MARK: - Typography Helpers (Matching image copy 2.png and image copy 4.png)

    /// Main App Font: Bold, modern, grotesque sans-serif (consistent across entire app)
    public static func displayFont(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .default)
    }

    /// Modern geometric metric numerals (NO rounded font)
    public static func roundedMetricFont(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .default).monospacedDigit()
    }

    /// Formal font for Stoic quotes or reflective philosophy (from image copy 4.png)
    public static func formalFont(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    public static func captionFont(size: CGFloat = 12, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .default)
    }
}

// MARK: - Neo-Brutalist Comic Card Modifier (Solid Black Border + Hard Offset Shadow)

public struct NeoBrutalCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    public var padding: CGFloat
    public var cornerRadius: CGFloat
    public var offsetColor: Color
    public var offsetX: CGFloat
    public var offsetY: CGFloat
    public var borderWidth: CGFloat
    public var backgroundColor: Color?

    public init(
        padding: CGFloat = 16,
        cornerRadius: CGFloat = 20,
        offsetColor: Color = BrandTheme.shadowBlack,
        offsetX: CGFloat = 3.5,
        offsetY: CGFloat = 3.5,
        borderWidth: CGFloat = 1.8,
        backgroundColor: Color? = nil
    ) {
        self.padding = padding
        self.cornerRadius = cornerRadius
        self.offsetColor = offsetColor
        self.offsetX = offsetX
        self.offsetY = offsetY
        self.borderWidth = borderWidth
        self.backgroundColor = backgroundColor
    }

    public func body(content: Content) -> some View {
        let isDark = (colorScheme == .dark)
        let resolvedBg = backgroundColor ?? (isDark ? Color(red: 26.0 / 255.0, green: 26.0 / 255.0, blue: 30.0 / 255.0) : Color.white)
        let resolvedBorder = isDark ? Color(red: 65.0 / 255.0, green: 65.0 / 255.0, blue: 72.0 / 255.0) : Color.black
        let resolvedOffset = isDark ? Color.black : offsetColor

        content
            .padding(padding)
            .background(
                ZStack {
                    // Solid Offset Shadow Layer
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(resolvedOffset)
                        .overlay(
                            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                .strokeBorder(resolvedBorder, lineWidth: borderWidth)
                        )
                        .offset(x: offsetX, y: offsetY)

                    // Foreground Card
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(resolvedBg)
                        .overlay(
                            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                .strokeBorder(resolvedBorder, lineWidth: borderWidth)
                        )
                }
            )
    }
}

// MARK: - Neo-Brutal Button Style
public struct NeoBrutalButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    public var offsetColor: Color = BrandTheme.workGreen
    public var cornerRadius: CGFloat = 16
    public var borderWidth: CGFloat = 1.8

    public init(offsetColor: Color = BrandTheme.workGreen, cornerRadius: CGFloat = 16, borderWidth: CGFloat = 1.8) {
        self.offsetColor = offsetColor
        self.cornerRadius = cornerRadius
        self.borderWidth = borderWidth
    }

    public func makeBody(configuration: Configuration) -> some View {
        let isPressed = configuration.isPressed
        let isDark = (colorScheme == .dark)
        let cardBg = isDark ? Color(red: 26.0 / 255.0, green: 26.0 / 255.0, blue: 30.0 / 255.0) : Color.white
        let borderColor = isDark ? Color(red: 65.0 / 255.0, green: 65.0 / 255.0, blue: 72.0 / 255.0) : Color.black

        configuration.label
            .background(
                ZStack {
                    if !isPressed {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(offsetColor)
                            .overlay(
                                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                    .strokeBorder(borderColor, lineWidth: borderWidth)
                            )
                            .offset(x: 3, y: 3)
                    }

                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(cardBg)
                        .overlay(
                            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                .strokeBorder(borderColor, lineWidth: borderWidth)
                        )
                        .offset(x: isPressed ? 3 : 0, y: isPressed ? 3 : 0)
                }
            )
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isPressed)
    }
}

// MARK: - Floating Liquid Glass Tab Modifier (from image copy 2 + liquid glass)

public struct LiquidGlassDockModifier<S: InsettableShape>: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    public let shape: S
    public var borderWidth: CGFloat = 1.8

    public init(shape: S, borderWidth: CGFloat = 1.8) {
        self.shape = shape
        self.borderWidth = borderWidth
    }

    public func body(content: Content) -> some View {
        let isDark = (colorScheme == .dark)
        content
            .background {
                ZStack {
                    shape
                        .fill(.ultraThinMaterial)
                    shape
                        .fill(isDark ? Color(red: 26.0 / 255.0, green: 26.0 / 255.0, blue: 30.0 / 255.0).opacity(0.85) : Color.white.opacity(0.85))
                }
            }
            .overlay {
                // Neo-brutal rim + specular top-edge glow
                ZStack {
                    shape
                        .strokeBorder(isDark ? Color(white: 0.3) : Color.black, lineWidth: borderWidth)
                    shape
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(isDark ? 0.35 : 0.8),
                                    Color.white.opacity(0.1),
                                    Color.clear
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1.0
                        )
                        .padding(1)
                }
            }
            .background(
                // Hard neo-brutalist offset shadow
                shape
                    .fill(Color.black)
                    .offset(x: 3.5, y: 4)
            )
    }
}

public extension View {
    func neoBrutalCard(
        offsetColor: Color = BrandTheme.shadowBlack,
        padding: CGFloat = BrandTheme.cardPadding,
        cornerRadius: CGFloat = BrandTheme.cardCornerRadius,
        offsetX: CGFloat = 3.5,
        offsetY: CGFloat = 3.5,
        borderWidth: CGFloat = 1.8,
        backgroundColor: Color? = nil
    ) -> some View {
        modifier(NeoBrutalCardModifier(
            padding: padding,
            cornerRadius: cornerRadius,
            offsetColor: offsetColor,
            offsetX: offsetX,
            offsetY: offsetY,
            borderWidth: borderWidth,
            backgroundColor: backgroundColor
        ))
    }

    func graphiteCard(
        padding: CGFloat = BrandTheme.cardPadding,
        cornerRadius: CGFloat = BrandTheme.cardCornerRadius,
        isRaised: Bool = false
    ) -> some View {
        neoBrutalCard(
            offsetColor: isRaised ? BrandTheme.shadowMint : BrandTheme.shadowBlack.opacity(0.85),
            padding: padding,
            cornerRadius: cornerRadius
        )
    }

    func selectiveGlass<S: InsettableShape>(in shape: S) -> some View {
        modifier(LiquidGlassDockModifier(shape: shape))
    }
}
