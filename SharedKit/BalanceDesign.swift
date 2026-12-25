import CoreText
import Foundation
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// The single source of the "Two tones" design: tokens, type, layout, components and
// motion. It compiles into the app, the report extension, the monitor extension and the
// widgets, so nothing here may use app-only API.

// MARK: - Tokens

public enum BalanceDesign {
    /// Fixed dark values, for surfaces that are dark in both appearances (widget faces).
    public enum Dark {
        public static let ground = hex(0x090B0D)
        public static let surface = hex(0x14181B)
        public static let raised = hex(0x1E2428)
        public static let ink = hex(0xF4F6F7)
        public static let ink2 = hex(0x98A1A8)
        public static let ink3 = hex(0x5D666C)
        public static let rule = Color.white.opacity(0.09)
        public static let work = hex(0x38D98A)
        public static let relax = hex(0xFF5A5F)
        public static let action = ink
        public static let onAction = ground
    }

    public enum Light {
        public static let ground = hex(0xF2F4F5)
        public static let surface = hex(0xFFFFFF)
        public static let raised = hex(0xE6EAEC)
        public static let ink = hex(0x0B0E10)
        public static let ink2 = hex(0x59636A)
        public static let ink3 = hex(0x8B959B)
        public static let rule = Color.black.opacity(0.09)
        public static let work = hex(0x0B7A45)
        public static let relax = hex(0xCF2E37)
        public static let action = ink
        public static let onAction = surface
    }

    public static let ground = adaptive(dark: Dark.ground, light: Light.ground)
    public static let surface = adaptive(dark: Dark.surface, light: Light.surface)
    public static let raised = adaptive(dark: Dark.raised, light: Light.raised)
    public static let ink = adaptive(dark: Dark.ink, light: Light.ink)
    public static let ink2 = adaptive(dark: Dark.ink2, light: Light.ink2)
    public static let ink3 = adaptive(dark: Dark.ink3, light: Light.ink3)
    public static let rule = adaptive(dark: Dark.rule, light: Light.rule)
    /// Green is work, red is relax. Nothing else in the app is coloured.
    public static let work = adaptive(dark: Dark.work, light: Light.work)
    public static let relax = adaptive(dark: Dark.relax, light: Light.relax)
    /// Every control is ink.
    public static let action = ink
    /// Text and symbols on an `action`, `work` or `relax` fill.
    public static let onAction = adaptive(dark: Dark.onAction, light: Light.onAction)

    private static func hex(_ value: UInt32) -> Color {
        Color(
            red: Double((value >> 16) & 0xFF) / 255.0,
            green: Double((value >> 8) & 0xFF) / 255.0,
            blue: Double(value & 0xFF) / 255.0
        )
    }

    private static func adaptive(dark: Color, light: Color) -> Color {
        #if canImport(UIKit)
        return Color(uiColor: UIColor { trait in
            trait.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light)
        })
        #else
        return dark
        #endif
    }

    // MARK: Layout

    public static let gutter: CGFloat = 20
    public static let cardRadius: CGFloat = 24
    /// Pills are `Capsule()`.
    public static let controlRadius: CGFloat = 14
    public static let spacingXS: CGFloat = 4
    public static let spacingS: CGFloat = 8
    public static let spacingM: CGFloat = 12
    public static let spacingL: CGFloat = 20
    public static let spacingXL: CGFloat = 32
    /// The least height of a list row.
    public static let rowHeight: CGFloat = 52
    public static let buttonHeight: CGFloat = 52
    /// Card borders and inset rules.
    public static let hairline: CGFloat = 0.5

    // MARK: Type

    public enum TextSize {
        public static let title: CGFloat = 32
        public static let section: CGFloat = 20
        public static let body: CGFloat = 16
        public static let label: CGFloat = 13
        public static let minimum: CGFloat = 11
        public static let hero: CGFloat = 44
    }

    /// Barlow, for screen titles, row names and buttons. Scales with Dynamic Type.
    public static func display(
        size: CGFloat,
        weight: Font.Weight = .bold,
        relativeTo style: Font.TextStyle? = nil
    ) -> Font {
        BalanceFontRegistration.registerFontsIfNeeded()
        let name: String
        switch weight {
        case .black, .heavy: name = "BarlowCondensed-Bold"
        case .semibold: name = "BarlowSemiCondensed-SemiBold"
        case .medium: name = "BarlowSemiCondensed-Medium"
        case .regular: name = "BarlowSemiCondensed-Regular"
        default: name = "BarlowSemiCondensed-Bold"
        }
        return Font.custom(name, size: size, relativeTo: style ?? textStyle(for: size).style)
    }

    /// Barlow Condensed numerals with monospaced digits. Scales with Dynamic Type.
    public static func number(
        size: CGFloat,
        weight: Font.Weight = .bold,
        relativeTo style: Font.TextStyle? = nil
    ) -> Font {
        BalanceFontRegistration.registerFontsIfNeeded()
        let name: String
        switch weight {
        case .black, .heavy, .bold: name = "BarlowCondensed-Bold"
        case .semibold: name = "BarlowCondensed-SemiBold"
        default: name = "BarlowCondensed-Medium"
        }
        return Font.custom(name, size: size, relativeTo: style ?? textStyle(for: size).style)
            .monospacedDigit()
    }

    /// SF Pro, for body, captions and labels. Scales with Dynamic Type, never under 11.
    public static func text(size: CGFloat = TextSize.label, weight: Font.Weight = .regular) -> Font {
        let size = max(size, TextSize.minimum)
        let base = textStyle(for: size)
        let font = Font.system(base.style, design: .default, weight: weight)
        // Text styles are what scale. The factor restores an in-between size.
        if size != base.size, #available(iOS 26.0, macOS 26.0, *) {
            return font.scaled(by: size / base.size)
        }
        return font
    }

    public static var titleFont: Font { display(size: TextSize.title) }
    public static var sectionFont: Font { display(size: TextSize.section) }
    public static var rowFont: Font { display(size: 17, weight: .semibold) }
    public static var buttonFont: Font { display(size: 17, relativeTo: .headline) }
    public static var heroFont: Font { number(size: TextSize.hero) }
    public static var bodyFont: Font { text(size: TextSize.body) }
    public static var labelFont: Font { text(size: TextSize.label) }

    /// The system text style nearest to `size`, with its size at the default Dynamic Type.
    private static func textStyle(for size: CGFloat) -> (style: Font.TextStyle, size: CGFloat) {
        switch size {
        case ..<11.5: return (.caption2, 11)
        case ..<12.5: return (.caption, 12)
        case ..<14: return (.footnote, 13)
        case ..<15.5: return (.subheadline, 15)
        case ..<16.5: return (.callout, 16)
        case ..<18.5: return (.body, 17)
        case ..<21: return (.title3, 20)
        case ..<25: return (.title2, 22)
        case ..<31: return (.title, 28)
        default: return (.largeTitle, 34)
        }
    }

    // MARK: Haptics preference

    /// Written by Settings through the app's `HapticManager`.
    public static let hapticsEnabledKey = "com.projectstreak.balance.hapticsEnabled"

    public static var hapticsEnabled: Bool {
        UserDefaults.standard.object(forKey: hapticsEnabledKey) as? Bool ?? true
    }
}

/// Registers the bundled Barlow files in whichever process is drawing.
private enum BalanceFontRegistration {
    private static var didRegister = false

    static func registerFontsIfNeeded() {
        guard !didRegister else { return }
        didRegister = true

        let names = [
            "BarlowCondensed-Bold", "BarlowCondensed-SemiBold", "BarlowCondensed-Medium",
            "BarlowSemiCondensed-Bold", "BarlowSemiCondensed-SemiBold",
            "BarlowSemiCondensed-Medium", "BarlowSemiCondensed-Regular"
        ]
        for name in names {
            if let url = Bundle.main.url(forResource: name, withExtension: "ttf")
                ?? Bundle.main.url(forResource: name, withExtension: "ttf", subdirectory: "Resources/Fonts")
                ?? Bundle.main.url(forResource: name, withExtension: "ttf", subdirectory: "Fonts") {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
    }
}

// MARK: - Motion

public enum BalanceMotion {
    public static let quick = Animation.snappy(duration: 0.22)
    public static let settle = Animation.spring(duration: 0.45, bounce: 0.12)
    public static let arrive = Animation.spring(duration: 0.7, bounce: 0.18)
    /// What replaces movement under Reduce Motion.
    public static let fade = Animation.easeInOut(duration: 0.2)

    /// `animation`, or under Reduce Motion nothing (`fades: false`, for anything that
    /// moves) or a short fade (`fades: true`, for opacity and content changes).
    public static func animation(_ animation: Animation, reduceMotion: Bool, fades: Bool = false) -> Animation? {
        guard reduceMotion else { return animation }
        return fades ? fade : nil
    }
}

// MARK: - Buttons

/// Ink capsule. A `.destructive` button role turns the fill relax red.
public struct BalancePrimaryButtonStyle: ButtonStyle {
    public var fillsWidth: Bool

    public init(fillsWidth: Bool = true) {
        self.fillsWidth = fillsWidth
    }

    public func makeBody(configuration: Configuration) -> some View {
        BalanceCapsuleButtonBody(
            configuration: configuration,
            fill: configuration.role == .destructive ? BalanceDesign.relax : BalanceDesign.action,
            foreground: BalanceDesign.onAction,
            fillsWidth: fillsWidth
        )
    }
}

/// Raised capsule with ink text. A `.destructive` button role turns the text relax red.
public struct BalanceSecondaryButtonStyle: ButtonStyle {
    public var fillsWidth: Bool

    public init(fillsWidth: Bool = true) {
        self.fillsWidth = fillsWidth
    }

    public func makeBody(configuration: Configuration) -> some View {
        BalanceCapsuleButtonBody(
            configuration: configuration,
            fill: BalanceDesign.raised,
            foreground: configuration.role == .destructive ? BalanceDesign.relax : BalanceDesign.ink,
            fillsWidth: fillsWidth
        )
    }
}

private struct BalanceCapsuleButtonBody: View {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let configuration: ButtonStyleConfiguration
    let fill: Color
    let foreground: Color
    let fillsWidth: Bool

    var body: some View {
        configuration.label
            .font(BalanceDesign.buttonFont)
            .multilineTextAlignment(.center)
            .foregroundStyle(foreground)
            .padding(.horizontal, BalanceDesign.spacingL)
            .padding(.vertical, BalanceDesign.spacingS)
            .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: BalanceDesign.buttonHeight)
            .background(Capsule().fill(fill))
            .contentShape(Capsule())
            .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.4)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(BalanceMotion.animation(BalanceMotion.quick, reduceMotion: reduceMotion, fades: true),
                       value: configuration.isPressed)
    }
}

// MARK: - Segmented Picker

/// A capsule track with an ink thumb that slides to the selection. It plays its own
/// selection haptic, so callers must not add another.
public struct BalanceSegmentedPicker<Value: Hashable>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var thumb
    @State private var taps = 0

    @Binding private var selection: Value
    private let options: [Value]
    private let tint: ((Value) -> Color)?
    private let title: (Value) -> String

    /// `tint` colours the thumb per option: pass work or relax red for those choices.
    public init(
        selection: Binding<Value>,
        options: [Value],
        tint: ((Value) -> Color)? = nil,
        title: @escaping (Value) -> String
    ) {
        _selection = selection
        self.options = options
        self.tint = tint
        self.title = title
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.self) { option in
                segment(option)
            }
        }
        .padding(3)
        .background(Capsule().fill(BalanceDesign.raised))
        .animation(BalanceMotion.animation(BalanceMotion.quick, reduceMotion: reduceMotion, fades: true),
                   value: selection)
        .sensoryFeedback(trigger: taps) { _, _ in
            BalanceDesign.hapticsEnabled ? .selection : nil
        }
    }

    private func segment(_ option: Value) -> some View {
        let isSelected = option == selection
        return Button {
            guard option != selection else { return }
            selection = option
            taps += 1
        } label: {
            Text(title(option))
                .font(BalanceDesign.text(size: BalanceDesign.TextSize.label, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(isSelected ? BalanceDesign.onAction : BalanceDesign.ink)
                .padding(.horizontal, BalanceDesign.spacingS)
                .frame(maxWidth: .infinity, minHeight: 38)
                .background {
                    if isSelected {
                        Capsule()
                            .fill(tint?(option) ?? BalanceDesign.action)
                            // Under Reduce Motion each thumb is its own, so it fades.
                            .matchedGeometryEffect(id: reduceMotion ? AnyHashable(option) : AnyHashable(0), in: thumb)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Class Tag

/// The small Work / Relax / Other capsule.
public struct BalanceClassTag: View {
    public enum Kind: String, CaseIterable, Sendable {
        case work, relax, other

        public var title: String {
            switch self {
            case .work: return "Work"
            case .relax: return "Relax"
            case .other: return "Other"
            }
        }

        public var color: Color {
            switch self {
            case .work: return BalanceDesign.work
            case .relax: return BalanceDesign.relax
            case .other: return BalanceDesign.ink2
            }
        }
    }

    public let kind: Kind

    public init(_ kind: Kind) {
        self.kind = kind
    }

    public var body: some View {
        Text(kind.title)
            .font(BalanceDesign.text(size: BalanceDesign.TextSize.minimum, weight: .semibold))
            .textCase(.uppercase)
            .tracking(0.6)
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(kind.color)
            .padding(.horizontal, BalanceDesign.spacingS)
            .padding(.vertical, 3)
            .background(Capsule().fill(kind.color.opacity(0.14)))
            .accessibilityLabel(kind.title)
    }
}

// MARK: - Split Bar

/// Work, relax and other as rounded segments of one bar.
public struct BalanceSplitBar: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let work: Int
    private let relax: Int
    private let other: Int
    private let height: CGFloat
    private let gap: CGFloat = 3

    public init(work: Int, relax: Int, other: Int = 0, height: CGFloat = 8) {
        self.work = max(0, work)
        self.relax = max(0, relax)
        self.other = max(0, other)
        self.height = height
    }

    public var body: some View {
        GeometryReader { geo in
            let widths = segmentWidths(in: geo.size.width)
            let colors = [BalanceDesign.work, BalanceDesign.relax, BalanceDesign.ink3]

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(BalanceDesign.raised)
                    .opacity(work + relax + other == 0 ? 1 : 0)

                ForEach(0..<3, id: \.self) { index in
                    let before = widths.prefix(index).reduce(0) { $0 + ($1 > 0 ? $1 + gap : 0) }
                    Capsule()
                        .fill(colors[index])
                        .frame(width: widths[index])
                        .offset(x: before)
                        .opacity(widths[index] > 0 ? 1 : 0)
                }
            }
        }
        .frame(height: height)
        .animation(BalanceMotion.animation(BalanceMotion.settle, reduceMotion: reduceMotion),
                   value: [work, relax, other])
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Split")
        .accessibilityValue(spokenValue)
    }

    /// Proportional widths. A part with any time stays at least a dot wide.
    private func segmentWidths(in width: CGFloat) -> [CGFloat] {
        let parts = [work, relax, other]
        let total = parts.reduce(0, +)
        guard total > 0 else { return [0, 0, 0] }
        let shown = parts.filter { $0 > 0 }.count
        let available = max(0, width - gap * CGFloat(shown - 1))
        var widths = parts.map { $0 > 0 ? max(height, available * CGFloat($0) / CGFloat(total)) : 0 }
        if let widest = widths.indices.max(by: { widths[$0] < widths[$1] }) {
            widths[widest] = max(0, widths[widest] - (widths.reduce(0, +) - available))
        }
        return widths
    }

    private var spokenValue: String {
        let total = work + relax + other
        guard total > 0 else { return "No activity yet" }
        func percent(_ part: Int) -> Int { Int((Double(part) / Double(total) * 100).rounded()) }
        var text = "Work \(percent(work)) percent, relax \(percent(relax)) percent"
        if other > 0 { text += ", other \(percent(other)) percent" }
        return text
    }
}

// MARK: - Section Header

/// A section title with an optional "See all".
public struct BalanceSectionHeader: View {
    private let title: String
    private let action: (() -> Void)?

    public init(title: String, action: (() -> Void)? = nil) {
        self.title = title
        self.action = action
    }

    public var body: some View {
        HStack(spacing: BalanceDesign.spacingS) {
            Text(title)
                .font(BalanceDesign.sectionFont)
                .foregroundStyle(BalanceDesign.ink)
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: BalanceDesign.spacingS)

            if let action {
                Button(action: action) {
                    HStack(spacing: BalanceDesign.spacingXS) {
                        Text("See all")
                        Image(systemName: "chevron.right")
                            .imageScale(.small)
                            .accessibilityHidden(true)
                    }
                    .font(BalanceDesign.text(size: BalanceDesign.TextSize.label, weight: .semibold))
                    .foregroundStyle(BalanceDesign.ink)
                    .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}
