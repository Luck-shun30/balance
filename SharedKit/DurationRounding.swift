import SwiftUI

// Shared rounding of durations, so every surface prints the same minutes, and the
// Overview views that the app and the report extension both draw, so the sample
// screen and the live one look and behave the same.

// MARK: - Rounding

/// One rule for every duration on screen: the nearest minute.
public enum DurationRounding {
    public static func minutes(_ seconds: Double) -> Int {
        max(0, Int((seconds / 60).rounded()))
    }

    /// "45m", "2h", "2h 5m".
    public static func text(minutes: Int) -> String {
        let total = max(0, minutes)
        let hours = total / 60
        let rest = total % 60
        if hours == 0 { return "\(rest)m" }
        return rest == 0 ? "\(hours)h" : "\(hours)h \(rest)m"
    }

    /// As `text(minutes:)`, but some time that rounds to nothing still shows.
    public static func text(seconds: Double) -> String {
        let rounded = minutes(seconds)
        if rounded == 0 && seconds >= 0.5 { return "<1m" }
        return text(minutes: rounded)
    }
}

/// The one value behind a day's work, relax, total and ratio. Each part is rounded
/// once and the total is their sum, so the figures on a page always add up.
public struct DayTotals: Equatable, Sendable {
    public let workMinutes: Int
    public let relaxMinutes: Int
    /// Time that is neither. It is never part of the total.
    public let otherMinutes: Int

    public init(workMinutes: Int, relaxMinutes: Int, otherMinutes: Int = 0) {
        self.workMinutes = max(0, workMinutes)
        self.relaxMinutes = max(0, relaxMinutes)
        self.otherMinutes = max(0, otherMinutes)
    }

    public init(workSeconds: Double, relaxSeconds: Double, otherSeconds: Double = 0) {
        self.init(
            workMinutes: DurationRounding.minutes(workSeconds),
            relaxMinutes: DurationRounding.minutes(relaxSeconds),
            otherMinutes: DurationRounding.minutes(otherSeconds)
        )
    }

    public var totalMinutes: Int { workMinutes + relaxMinutes }

    /// The resting position of the ring. Nil when there is no time to split.
    public var degrees: Double? {
        DialMapping.degrees(workMinutes: workMinutes, relaxMinutes: relaxMinutes)
    }

    public var ratioText: String {
        if relaxMinutes == 0 { return "—" }
        if workMinutes == 0 { return "0.0 : 1" }
        let ratio = Double(workMinutes) / Double(relaxMinutes)
        return ratio < 0.1 ? "< 0.1 : 1" : String(format: "%.1f : 1", ratio)
    }

    /// The preview of a spin: the day's total shared out as the ring is.
    public func spun(to degrees: Double) -> DayTotals {
        let base = max(60, totalMinutes)
        let work = Int((Double(base) * degrees / 360).rounded())
        return DayTotals(workMinutes: work, relaxMinutes: base - work, otherMinutes: otherMinutes)
    }
}

// MARK: - Day stepper

/// The row under the dial. It shows the date once.
public struct OverviewDayStepper: View {
    private let title: String
    private let canGoBack: Bool
    private let canGoForward: Bool
    private let step: (Int) -> Void

    public init(title: String, canGoBack: Bool, canGoForward: Bool, step: @escaping (Int) -> Void) {
        self.title = title
        self.canGoBack = canGoBack
        self.canGoForward = canGoForward
        self.step = step
    }

    public static func title(for day: Date, calendar: Calendar = .current) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        if calendar.isDateInToday(day) {
            formatter.dateFormat = "MMM d"
            return "Today, \(formatter.string(from: day))"
        }
        if calendar.isDateInYesterday(day) { return "Yesterday" }
        formatter.dateFormat = "EEEE, MMM d"
        return formatter.string(from: day)
    }

    public var body: some View {
        HStack(spacing: BalanceDesign.spacingS) {
            button("chevron.left", label: "Previous Day", delta: -1, enabled: canGoBack)
            Text(title)
                .font(BalanceDesign.display(size: BalanceDesign.TextSize.section))
                .foregroundStyle(BalanceDesign.ink)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
            button("chevron.right", label: "Next Day", delta: 1, enabled: canGoForward)
        }
    }

    private func button(_ symbol: String, label: String, delta: Int, enabled: Bool) -> some View {
        Button {
            step(delta)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(enabled ? BalanceDesign.ink : BalanceDesign.ink3)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }
}

// MARK: - Dial card

/// The ring, with work and relax at its sides. Only the ring's band starts a spin,
/// so a drag anywhere else scrolls the page. A spin previews a split and springs
/// back to the true one on release.
public struct OverviewDialCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @GestureState private var isTouching = false
    @State private var spin: DialSpin? = nil

    /// The height `DialCardLayout` draws into.
    private static let ringAreaHeight: CGFloat = 260
    /// The most a spin gives past an end stop.
    private static let give = 3.5

    private let totals: DayTotals
    private let deviceCount: Int
    private let haptic: ((ReportHapticKind) -> Void)?

    /// `haptic` is nil where the process cannot play any, as in the report extension.
    public init(totals: DayTotals, deviceCount: Int, haptic: ((ReportHapticKind) -> Void)? = nil) {
        self.totals = totals
        self.deviceCount = deviceCount
        self.haptic = haptic
    }

    /// Where the handle is drawn: past an end stop it gives a little, less and less.
    static func resisted(_ spin: DialSpin) -> Double {
        let over = spin.overshoot
        let give = Self.give * (1 - exp(-abs(over) / 25))
        return spin.degrees + (over < 0 ? -give : give)
    }

    private var shown: DayTotals { spin.map { totals.spun(to: $0.degrees) } ?? totals }

    private var badge: (text: String, color: Color) {
        // No data must never read as a 1:1 day.
        guard let degrees = totals.degrees else { return ("No activity yet", BalanceDesign.ink2) }
        if let spin {
            return ("Preview", spin.degrees >= DialHaptics.boundaryDegrees ? BalanceDesign.work : BalanceDesign.relax)
        }
        if totals.relaxMinutes == 0 { return ("No relax time yet", BalanceDesign.ink2) }
        if totals.workMinutes == 0 { return ("No work time yet", BalanceDesign.ink2) }
        if abs(degrees - DialHaptics.boundaryDegrees) < 1 { return ("Even", BalanceDesign.ink) }
        return degrees > DialHaptics.boundaryDegrees
            ? ("Work leads", BalanceDesign.work)
            : ("Relax leads", BalanceDesign.relax)
    }

    public var body: some View {
        // Large text moves the two figures under the ring.
        let stacks = typeSize.isAccessibilitySize

        VStack(spacing: 0) {
            GeometryReader { geo in
                ring(layout: DialCardLayout(size: geo.size), showsSides: !stacks)
            }
            .frame(height: Self.ringAreaHeight)

            if stacks {
                VStack(alignment: .leading, spacing: BalanceDesign.spacingS) {
                    figure("Work", minutes: shown.workMinutes, color: BalanceDesign.work, alignment: .leading)
                    figure("Relax", minutes: shown.relaxMinutes, color: BalanceDesign.relax, alignment: .leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, DialCardLayout.gutter + 16)
                .padding(.bottom, BalanceDesign.spacingL)
            }
        }
        .background {
            RoundedRectangle(cornerRadius: BalanceDesign.cardRadius, style: .continuous)
                .fill(BalanceDesign.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: BalanceDesign.cardRadius, style: .continuous)
                        .strokeBorder(BalanceDesign.rule, lineWidth: BalanceDesign.hairline)
                )
                .padding(.horizontal, DialCardLayout.gutter)
                .padding(.vertical, DialCardLayout.outerInset)
        }
        // A cancelled drag never reaches `onEnded`.
        .onChange(of: isTouching) { _, touching in
            if !touching { endSpin() }
        }
    }

    private func ring(layout: DialCardLayout, showsSides: Bool) -> some View {
        let degrees = spin.map(Self.resisted) ?? totals.degrees
        let status = badge

        return ZStack(alignment: .topLeading) {
            if deviceCount > 1 {
                Text("All \(deviceCount) devices")
                    .font(BalanceDesign.text(size: BalanceDesign.TextSize.label, weight: .medium))
                    .foregroundStyle(BalanceDesign.ink2)
                    .lineLimit(1)
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
                    .frame(height: DialCardLayout.headerHeight)
                    .offset(x: layout.card.minX + 16, y: layout.card.minY + DialCardLayout.padding)
            }

            DialFace(
                degrees: degrees,
                ratioText: spin.map { DialMapping.ratioText(degrees: $0.degrees) } ?? totals.ratioText,
                badgeText: status.text,
                badgeColor: status.color,
                layout: layout,
                style: .overview(scale: layout.scale),
                growsIn: true,
                animatesChanges: spin == nil
            )
            .overlay {
                if let degrees, spin != nil { heldHandle(at: degrees, track: layout.trackDiameter) }
            }
            .position(layout.ringCenter)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Daily ratio")
            .accessibilityValue(totals.degrees == nil ? status.text : "\(totals.ratioText), \(status.text)")

            if showsSides {
                HStack {
                    figure("Work", minutes: shown.workMinutes, color: BalanceDesign.work, alignment: .leading)
                        .frame(width: DialCardLayout.sideColumn - 4, alignment: .leading)
                    Spacer()
                    figure("Relax", minutes: shown.relaxMinutes, color: BalanceDesign.relax, alignment: .trailing)
                        .frame(width: DialCardLayout.sideColumn - 4, alignment: .trailing)
                }
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .frame(width: max(0, layout.card.width - 2 * DialCardLayout.padding))
                .position(layout.ringCenter)
                .allowsHitTesting(false)
            }

            // The band alone takes touches.
            if totals.degrees != nil {
                Color.clear
                    .frame(width: layout.trackDiameter, height: layout.trackDiameter)
                    .contentShape(DialRingShape())
                    .gesture(spinGesture(layout: layout))
                    .position(layout.ringCenter)
                    .accessibilityHidden(true)
            }
        }
        .coordinateSpace(name: "overviewDial")
    }

    /// The handle grows while a finger holds it.
    private func heldHandle(at degrees: Double, track: CGFloat) -> some View {
        Circle()
            .fill(BalanceDesign.ink)
            .frame(width: 20, height: 20)
            .padding(3)
            .background(Circle().fill(BalanceDesign.surface))
            .offset(y: -track / 2)
            .rotationEffect(.degrees(degrees))
            .allowsHitTesting(false)
    }

    private func figure(_ title: String, minutes: Int, color: Color, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 3) {
            Text(title)
                .font(BalanceDesign.text(size: 12, weight: .medium))
                .foregroundStyle(BalanceDesign.ink2)
            Text(DurationRounding.text(minutes: minutes))
                .font(BalanceDesign.number(size: 20))
                .foregroundStyle(color)
                .contentTransition(reduceMotion ? .opacity : .numericText())
                .animation(BalanceMotion.animation(BalanceMotion.quick, reduceMotion: reduceMotion, fades: true),
                           value: minutes)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .accessibilityElement(children: .combine)
    }

    private func spinGesture(layout: DialCardLayout) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("overviewDial"))
            .updating($isTouching) { _, touching, _ in touching = true }
            .onChanged { value in
                let finger = DialMapping.fingerDegrees(value.location, center: layout.ringCenter)
                guard var next = spin else {
                    spin = DialSpin(fingerDegrees: finger)
                    haptic?(.grab)
                    return
                }
                let old = next.degrees
                next.move(toFingerDegrees: finger)
                if let kind = DialHaptics.event(from: old, to: next.degrees) {
                    haptic?(kind)
                }
                spin = next
            }
            .onEnded { _ in endSpin() }
    }

    private func endSpin() {
        guard spin != nil else { return }
        haptic?(.release)
        withAnimation(BalanceMotion.animation(BalanceMotion.settle, reduceMotion: reduceMotion)) {
            spin = nil
        }
    }
}

public extension DialFaceStyle {
    static func overview(scale: CGFloat) -> DialFaceStyle {
        DialFaceStyle(
            ratioFont: BalanceDesign.number(size: 44 * scale, weight: .heavy),
            badgeFont: BalanceDesign.display(size: max(11, 13 * scale), weight: .semibold),
            textPrimary: BalanceDesign.ink,
            divider: BalanceDesign.rule,
            work: BalanceDesign.work,
            relax: BalanceDesign.relax
        )
    }
}
