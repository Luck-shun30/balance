import SwiftUI
import os
#if canImport(UIKit)
import UIKit
#endif

public enum BrandTheme {
    // MARK: - Image1 Pitch Black & Charcoal Glass Theme

    /// Canvas Background: Pitch Black (#000000) in dark mode; System Grouped (#F2F2F7) in light mode
    public static let canvasMidnight = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.0, green: 0.0, blue: 0.0, alpha: 1.0) // #000000
            : UIColor(red: 242.0 / 255.0, green: 242.0 / 255.0, blue: 247.0 / 255.0, alpha: 1.0) // #F2F2F7
    })

    public static let canvasWhite = Color.white

    public static let canvasPaper = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 10.0 / 255.0, green: 10.0 / 255.0, blue: 12.0 / 255.0, alpha: 1.0)
            : UIColor(red: 238.0 / 255.0, green: 238.0 / 255.0, blue: 242.0 / 255.0, alpha: 1.0)
    })

    /// Primary Card Surface: Charcoal Glass (#141416) in dark mode; Crisp White (#FFFFFF) in light mode
    public static let surfaceGraphite = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 20.0 / 255.0, green: 20.0 / 255.0, blue: 22.0 / 255.0, alpha: 1.0) // #141416
            : UIColor(red: 255.0 / 255.0, green: 255.0 / 255.0, blue: 255.0 / 255.0, alpha: 1.0) // #FFFFFF
    })

    /// Raised Secondary Surface: #1C1C1E in dark mode; #E5E5EA in light mode
    public static let raisedSurface = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 28.0 / 255.0, green: 28.0 / 255.0, blue: 30.0 / 255.0, alpha: 1.0) // #1C1C1E
            : UIColor(red: 229.0 / 255.0, green: 229.0 / 255.0, blue: 234.0 / 255.0, alpha: 1.0) // #E5E5EA
    })

    /// Primary Ink: Pure White (#FFFFFF) in dark mode; Stark Black (#000000) in light mode
    public static let inkBlack = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor.white
            : UIColor.black
    })

    public static let textPrimary = inkBlack

    /// Secondary Ink: System Gray (#8E8E93) in dark; (#6C6C70) in light
    public static let textSecondary = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 142.0 / 255.0, green: 142.0 / 255.0, blue: 147.0 / 255.0, alpha: 1.0) // #8E8E93
            : UIColor(red: 108.0 / 255.0, green: 108.0 / 255.0, blue: 112.0 / 255.0, alpha: 1.0)
    })

    /// Tertiary Muted Ink: Dim Gray (#48484A) in dark; (#AEAEB2) in light
    public static let textMuted = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 72.0 / 255.0, green: 72.0 / 255.0, blue: 74.0 / 255.0, alpha: 1.0) // #48484A
            : UIColor(red: 174.0 / 255.0, green: 174.0 / 255.0, blue: 178.0 / 255.0, alpha: 1.0)
    })

    /// Subtle Hairline Divider (0.5pt)
    public static let divider = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 1.0, alpha: 0.08)
            : UIColor(white: 0.0, alpha: 0.08)
    })

    /// Card Border Hairline
    public static let cardBorder = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 1.0, alpha: 0.06)
            : UIColor(white: 0.0, alpha: 0.06)
    })

    // MARK: - Exact Signal Accents from image1.png

    /// Electric Sapphire Blue: #0A84FF in dark mode; #007AFF in light mode (Active Tab & Primary Highlights)
    public static let accentBlue = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 10.0 / 255.0, green: 132.0 / 255.0, blue: 255.0 / 255.0, alpha: 1.0) // #0A84FF
            : UIColor(red: 0.0 / 255.0, green: 122.0 / 255.0, blue: 255.0 / 255.0, alpha: 1.0)  // #007AFF
    })

    /// Alias accentCyan to accentBlue for system-wide blue styling
    public static let accentCyan = accentBlue

    /// Signal Emerald Green: #30D158 in dark mode; #34C759 in light mode (Work Time, Waveform, Positive Delta)
    public static let workGreen = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 48.0 / 255.0, green: 209.0 / 255.0, blue: 88.0 / 255.0, alpha: 1.0) // #30D158
            : UIColor(red: 52.0 / 255.0, green: 199.0 / 255.0, blue: 89.0 / 255.0, alpha: 1.0)  // #34C759
    })

    /// Neutral Relax Slate: #8E8E93 in dark mode; #6C6C70 in light mode
    public static let relaxNeutral = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 142.0 / 255.0, green: 142.0 / 255.0, blue: 147.0 / 255.0, alpha: 1.0)
            : UIColor(red: 108.0 / 255.0, green: 108.0 / 255.0, blue: 112.0 / 255.0, alpha: 1.0)
    })

    /// Vibrant Coral Red: #FF453A in dark mode; #D70015 in light mode (Relax Overages, Liabilities)
    public static let alertRed = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 255.0 / 255.0, green: 69.0 / 255.0, blue: 58.0 / 255.0, alpha: 1.0) // #FF453A
            : UIColor(red: 215.0 / 255.0, green: 0.0 / 255.0, blue: 21.0 / 255.0, alpha: 1.0)
    })

    // Fixed color constants
    public static let midnightFixed = Color.black
    public static let whiteFixed = Color.white
    public static let graphiteFixed = Color(red: 20.0 / 255.0, green: 20.0 / 255.0, blue: 22.0 / 255.0)
    public static let raisedFixed = Color(red: 28.0 / 255.0, green: 28.0 / 255.0, blue: 30.0 / 255.0)
    public static let workGreenFixed = Color(red: 48.0 / 255.0, green: 209.0 / 255.0, blue: 88.0 / 255.0)
    public static let relaxNeutralFixed = Color(red: 142.0 / 255.0, green: 142.0 / 255.0, blue: 147.0 / 255.0)
    public static let textPrimaryFixed = Color.white
    public static let textSecondaryFixed = Color(red: 142.0 / 255.0, green: 142.0 / 255.0, blue: 147.0 / 255.0)
    public static let dividerFixed = Color.white.opacity(0.08)
    public static let alertRedFixed = Color(red: 255.0 / 255.0, green: 69.0 / 255.0, blue: 58.0 / 255.0)

    // MARK: - Spacing & Radii Constants (Replicating image1.png 26pt Cards)
    public static let screenGutter: CGFloat = 20
    public static let cardPadding: CGFloat = 20
    public static let cardCornerRadius: CGFloat = 26
    public static let controlCornerRadius: CGFloat = 16
    public static let spacingXS: CGFloat = 4
    public static let spacingSM: CGFloat = 8
    public static let spacingMD: CGFloat = 14
    public static let spacingLG: CGFloat = 18
    public static let spacingXL: CGFloat = 24
    public static let spacingXXL: CGFloat = 32

    /// Bottom scroll inset that keeps content clear of the floating native tab bar
    /// and home indicator area.
    public static let tabBarContentInset: CGFloat = 96

    public static func color(for category: AppCategoryClass) -> Color {
        switch category {
        case .work: return workGreen
        case .relax: return alertRed
        case .unclassified: return textSecondary
        case .excluded: return divider
        }
    }

    // MARK: - Typography Tokens (Barlow Primary + Inter Secondary)

    /// The one place that sets the font of every navigation title, large and inline.
    /// Only the fonts are set: a custom `UINavigationBarAppearance` would replace
    /// the iOS 26 bar background and scroll edge effect. Colors stay automatic.
    public static func applyNavigationTitleFonts() {
        #if canImport(UIKit) && os(iOS)
        FontRegistration.registerFontsIfNeeded()
        let bar = UINavigationBar.appearance()
        if let large = UIFont(name: "BarlowSemiCondensed-Bold", size: 34) {
            bar.largeTitleTextAttributes = [.font: UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: large)]
        }
        if let inline = UIFont(name: "BarlowSemiCondensed-Bold", size: 17) {
            bar.titleTextAttributes = [.font: UIFontMetrics(forTextStyle: .headline).scaledFont(for: inline)]
        }
        #endif
    }

    /// Main Barlow Font Family for headlines, hero metrics, buttons, and primary elements
    public static func displayFont(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        FontRegistration.registerFontsIfNeeded()
        let fontName: String
        switch weight {
        case .black, .heavy:
            fontName = "BarlowCondensed-Bold"
        case .bold:
            fontName = "BarlowSemiCondensed-Bold"
        case .semibold:
            fontName = "BarlowSemiCondensed-SemiBold"
        case .medium:
            fontName = "BarlowSemiCondensed-Medium"
        case .regular:
            fontName = "BarlowSemiCondensed-Regular"
        default:
            fontName = "BarlowSemiCondensed-Bold"
        }
        return Font.custom(fontName, size: size)
    }

    /// Tabular Barlow Condensed Bold Metric Numerals for Stable Readouts
    public static func roundedMetricFont(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        FontRegistration.registerFontsIfNeeded()
        let fontName: String
        switch weight {
        case .black, .heavy:
            fontName = "BarlowCondensed-Bold"
        case .bold:
            fontName = "BarlowCondensed-Bold"
        case .semibold:
            fontName = "BarlowCondensed-SemiBold"
        default:
            fontName = "BarlowCondensed-Medium"
        }
        return Font.custom(fontName, size: size).monospacedDigit()
    }

    /// Inter Font Family for Secondary Text, Subtitles, and Table Row Labels (Image1 Style)
    public static func secondaryFont(size: CGFloat = 13, weight: Font.Weight = .regular) -> Font {
        FontRegistration.registerFontsIfNeeded()
        let fontName: String
        switch weight {
        case .black, .heavy, .bold:
            fontName = "Inter-Bold"
        case .semibold:
            fontName = "Inter-SemiBold"
        case .medium:
            fontName = "Inter-Medium"
        case .regular:
            fontName = "Inter-Regular"
        default:
            fontName = "Inter-Regular"
        }
        return Font.custom(fontName, size: size)
    }

    /// Monospaced Inter Telemetry Font for Tags, Split Badges, and Status Readouts
    public static func telemetryFont(size: CGFloat = 12, weight: Font.Weight = .bold) -> Font {
        secondaryFont(size: size, weight: weight).monospacedDigit()
    }

    /// App, site and category names in every host list.
    public static var rowNameFont: Font {
        displayFont(size: AppRowMetrics.nameSize, weight: .semibold)
    }

    /// Caption font for labels, secondary notes, and metadata (Inter)
    public static func captionFont(size: CGFloat = 13, weight: Font.Weight = .regular) -> Font {
        secondaryFont(size: size, weight: weight)
    }
}

// MARK: - Image1 Modern Charcoal Card Modifier

public struct TelemetryCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    public var padding: CGFloat
    public var cornerRadius: CGFloat
    public var isRaised: Bool
    public var backgroundColor: Color?

    public init(
        padding: CGFloat = BrandTheme.cardPadding,
        cornerRadius: CGFloat = BrandTheme.cardCornerRadius,
        isRaised: Bool = false,
        backgroundColor: Color? = nil
    ) {
        self.padding = padding
        self.cornerRadius = cornerRadius
        self.isRaised = isRaised
        self.backgroundColor = backgroundColor
    }

    public func body(content: Content) -> some View {
        let isDark = (colorScheme == .dark)
        let resolvedBg = backgroundColor ?? (isRaised ? BrandTheme.raisedSurface : BrandTheme.surfaceGraphite)

        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(resolvedBg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(BrandTheme.cardBorder, lineWidth: 0.5)
            )
            .shadow(
                color: Color.black.opacity(isDark ? 0.35 : 0.05),
                radius: 12,
                x: 0,
                y: 4
            )
    }
}

// MARK: - Tactile Press Button Style

public struct PressStyle: ButtonStyle {
    public var scaleAmount: CGFloat = 0.975

    public init(scaleAmount: CGFloat = 0.975) {
        self.scaleAmount = scaleAmount
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scaleAmount : 1.0)
            .opacity(configuration.isPressed ? 0.88 : 1.0)
            .animation(.snappy(duration: 0.16), value: configuration.isPressed)
    }
}

// MARK: - Native Liquid Glass Material Modifier

public struct LiquidGlassDockModifier<S: InsettableShape>: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    public let shape: S
    public var borderWidth: CGFloat = 0.5

    public init(shape: S, borderWidth: CGFloat = 0.5) {
        self.shape = shape
        self.borderWidth = borderWidth
    }

    public func body(content: Content) -> some View {
        let isDark = (colorScheme == .dark)
        content
            .background {
                shape
                    .fill(.ultraThinMaterial)
            }
            .overlay {
                shape
                    .strokeBorder(
                        isDark ? Color.white.opacity(0.12) : Color.black.opacity(0.08),
                        lineWidth: borderWidth
                    )
            }
            .shadow(
                color: Color.black.opacity(isDark ? 0.45 : 0.08),
                radius: 16,
                x: 0,
                y: 6
            )
    }
}

// MARK: - Comprehensive Haptic Feedback Engine

public enum HapticManager {
    private static let enabledKey = "com.projectstreak.balance.hapticsEnabled"

    #if canImport(UIKit)
    @MainActor private static let selectionGenerator = UISelectionFeedbackGenerator()
    @MainActor private static let rigidGenerator = UIImpactFeedbackGenerator(style: .rigid)
    @MainActor private static let lightGenerator = UIImpactFeedbackGenerator(style: .light)
    @MainActor private static let mediumGenerator = UIImpactFeedbackGenerator(style: .medium)
    @MainActor private static let notificationGenerator = UINotificationFeedbackGenerator()
    @MainActor private static let heavyGenerator = UIImpactFeedbackGenerator(style: .heavy)
    @MainActor private static let softGenerator = UIImpactFeedbackGenerator(style: .soft)
    #endif

    public static var isEnabled: Bool {
        get {
            if let stored = UserDefaults.standard.object(forKey: enabledKey) as? Bool {
                return stored
            }
            return true
        }
        set {
            UserDefaults.standard.set(newValue, forKey: enabledKey)
        }
    }

    @MainActor
    public static func prepareDial() {
        guard isEnabled else { return }
        #if canImport(UIKit)
        mediumGenerator.prepare()
        rigidGenerator.prepare()
        lightGenerator.prepare()
        heavyGenerator.prepare()
        softGenerator.prepare()
        #endif
    }

    @MainActor private static var dialThrottle = DialHapticThrottle()

    /// The single playback point for both Overview dials.
    /// `isEnabled` follows the haptics preference.
    @MainActor
    public static func dial(_ kind: ReportHapticKind) {
        guard isEnabled else {
            HapticLog.logger.log("skip \(kind.logName, privacy: .public): haptics off")
            return
        }
        guard dialThrottle.admit(kind, at: ProcessInfo.processInfo.systemUptime) else { return }
        HapticLog.logger.log("play \(kind.logName, privacy: .public)")
        switch kind {
        case .grab:
            prepareDial()
            mediumImpact()
        case .detent:
            rigidTick()
        case .release:
            lightTick()
        case .boundary:
            #if canImport(UIKit)
            softGenerator.impactOccurred(intensity: 1.0)
            softGenerator.prepare()
            #endif
        case .endStop:
            #if canImport(UIKit)
            heavyGenerator.impactOccurred(intensity: 1.0)
            heavyGenerator.prepare()
            #endif
        }
    }

    @MainActor
    public static func selection() {
        guard isEnabled else { return }
        #if canImport(UIKit)
        selectionGenerator.selectionChanged()
        selectionGenerator.prepare()
        #endif
    }

    @MainActor
    public static func rigidTick() {
        guard isEnabled else { return }
        #if canImport(UIKit)
        rigidGenerator.impactOccurred(intensity: 0.8)
        rigidGenerator.prepare()
        #endif
    }

    @MainActor
    public static func lightTick() {
        guard isEnabled else { return }
        #if canImport(UIKit)
        lightGenerator.impactOccurred(intensity: 0.65)
        lightGenerator.prepare()
        #endif
    }

    @MainActor
    public static func mediumImpact() {
        guard isEnabled else { return }
        #if canImport(UIKit)
        mediumGenerator.impactOccurred()
        mediumGenerator.prepare()
        #endif
    }

    @MainActor
    public static func success() {
        guard isEnabled else { return }
        #if canImport(UIKit)
        notificationGenerator.notificationOccurred(.success)
        notificationGenerator.prepare()
        #endif
    }

    @MainActor
    public static func warning() {
        guard isEnabled else { return }
        #if canImport(UIKit)
        notificationGenerator.notificationOccurred(.warning)
        notificationGenerator.prepare()
        #endif
    }
}

// MARK: - View Extensions

public extension View {
    func telemetryCard(
        padding: CGFloat = BrandTheme.cardPadding,
        cornerRadius: CGFloat = BrandTheme.cardCornerRadius,
        isRaised: Bool = false,
        backgroundColor: Color? = nil
    ) -> some View {
        modifier(TelemetryCardModifier(
            padding: padding,
            cornerRadius: cornerRadius,
            isRaised: isRaised,
            backgroundColor: backgroundColor
        ))
    }

    func graphiteCard(
        padding: CGFloat = BrandTheme.cardPadding,
        cornerRadius: CGFloat = BrandTheme.cardCornerRadius,
        isRaised: Bool = false
    ) -> some View {
        telemetryCard(
            padding: padding,
            cornerRadius: cornerRadius,
            isRaised: isRaised
        )
    }

    func neoBrutalCard(
        offsetColor: Color = Color.black,
        padding: CGFloat = BrandTheme.cardPadding,
        cornerRadius: CGFloat = BrandTheme.cardCornerRadius,
        offsetX: CGFloat = 0,
        offsetY: CGFloat = 0,
        borderWidth: CGFloat = 0.5,
        backgroundColor: Color? = nil
    ) -> some View {
        telemetryCard(
            padding: padding,
            cornerRadius: cornerRadius,
            isRaised: false,
            backgroundColor: backgroundColor
        )
    }

    func selectiveGlass<S: InsettableShape>(in shape: S) -> some View {
        modifier(LiquidGlassDockModifier(shape: shape))
    }

    func tactilePress(scale: CGFloat = 0.975) -> some View {
        buttonStyle(PressStyle(scaleAmount: scale))
    }
}
