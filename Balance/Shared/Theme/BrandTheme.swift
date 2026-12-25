import SwiftUI
import os
#if canImport(UIKit)
import UIKit
#endif

public enum BrandTheme {
    // MARK: - Colours (values live in `BalanceDesign`)

    public static let canvasMidnight = BalanceDesign.ground
    public static let canvasWhite = Color.white
    public static let canvasPaper = BalanceDesign.ground

    /// Card surface
    public static let surfaceGraphite = BalanceDesign.surface
    public static let raisedSurface = BalanceDesign.raised

    public static let inkBlack = BalanceDesign.ink
    public static let textPrimary = BalanceDesign.ink
    public static let textSecondary = BalanceDesign.ink2
    public static let textMuted = BalanceDesign.ink3

    /// Hairlines (0.5pt)
    public static let divider = BalanceDesign.rule
    public static let cardBorder = BalanceDesign.rule

    /// There is no blue: both names forward to the ink action colour. Text on a fill of
    /// either must use `BalanceDesign.onAction`.
    public static let accentBlue = BalanceDesign.action
    public static let accentCyan = BalanceDesign.action

    public static let workGreen = BalanceDesign.work
    public static let relaxNeutral = BalanceDesign.ink2
    /// Relax time and warnings
    public static let alertRed = BalanceDesign.relax

    // Fixed color constants
    public static let midnightFixed = BalanceDesign.Dark.ground
    public static let whiteFixed = Color.white
    public static let graphiteFixed = BalanceDesign.Dark.surface
    public static let raisedFixed = BalanceDesign.Dark.raised
    public static let workGreenFixed = BalanceDesign.Dark.work
    public static let relaxNeutralFixed = BalanceDesign.Dark.ink2
    public static let textPrimaryFixed = BalanceDesign.Dark.ink
    public static let textSecondaryFixed = BalanceDesign.Dark.ink2
    public static let dividerFixed = BalanceDesign.Dark.rule
    public static let alertRedFixed = BalanceDesign.Dark.relax

    // MARK: - Spacing & Radii Constants
    public static let screenGutter: CGFloat = BalanceDesign.gutter
    public static let cardPadding: CGFloat = 20
    public static let cardCornerRadius: CGFloat = BalanceDesign.cardRadius
    public static let controlCornerRadius: CGFloat = BalanceDesign.controlRadius
    public static let spacingXS: CGFloat = BalanceDesign.spacingXS
    public static let spacingSM: CGFloat = BalanceDesign.spacingS
    public static let spacingMD: CGFloat = 14
    public static let spacingLG: CGFloat = 18
    public static let spacingXL: CGFloat = 24
    public static let spacingXXL: CGFloat = BalanceDesign.spacingXL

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

    // MARK: - Typography Tokens (Barlow Primary + SF Pro Secondary)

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
        return BalanceDesign.display(size: size, weight: weight)
    }

    /// Tabular Barlow Condensed Bold Metric Numerals for Stable Readouts
    public static func roundedMetricFont(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        FontRegistration.registerFontsIfNeeded()
        return BalanceDesign.number(size: size, weight: weight)
    }

    /// SF Pro for Secondary Text, Subtitles, and Table Row Labels. Scales with Dynamic Type.
    public static func secondaryFont(size: CGFloat = 13, weight: Font.Weight = .regular) -> Font {
        BalanceDesign.text(size: size, weight: weight)
    }

    /// Monospaced-digit SF Pro for Tags, Split Badges, and Status Readouts
    public static func telemetryFont(size: CGFloat = 12, weight: Font.Weight = .bold) -> Font {
        secondaryFont(size: size, weight: weight).monospacedDigit()
    }

    /// App, site and category names in every host list.
    public static var rowNameFont: Font {
        displayFont(size: AppRowMetrics.nameSize, weight: .semibold)
    }

    /// Caption font for labels, secondary notes, and metadata
    public static func captionFont(size: CGFloat = 13, weight: Font.Weight = .regular) -> Font {
        secondaryFont(size: size, weight: weight)
    }
}

// MARK: - Card Modifier

public struct TelemetryCardModifier: ViewModifier {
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
        let resolvedBg = backgroundColor ?? (isRaised ? BrandTheme.raisedSurface : BrandTheme.surfaceGraphite)

        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(resolvedBg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(BrandTheme.cardBorder, lineWidth: BalanceDesign.hairline)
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
    private static let enabledKey = BalanceDesign.hapticsEnabledKey

    #if canImport(UIKit)
    @MainActor private static let selectionGenerator = UISelectionFeedbackGenerator()
    @MainActor private static let rigidGenerator = UIImpactFeedbackGenerator(style: .rigid)
    @MainActor private static let lightGenerator = UIImpactFeedbackGenerator(style: .light)
    @MainActor private static let mediumGenerator = UIImpactFeedbackGenerator(style: .medium)
    @MainActor private static let notificationGenerator = UINotificationFeedbackGenerator()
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
            lightTick()
        case .release:
            lightTick()
        case .boundary:
            #if canImport(UIKit)
            rigidGenerator.impactOccurred(intensity: 1.0)
            rigidGenerator.prepare()
            #endif
        case .endStop:
            #if canImport(UIKit)
            softGenerator.impactOccurred(intensity: 1.0)
            softGenerator.prepare()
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
