import SwiftUI

/// What the ratio means: move time between Work and Relax and watch it react.
struct OnboardingRatioStep: View {
    @Binding var dial: OnboardingDial
    @Binding var hasSwept: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var lastAngle: Double? = nil
    @State private var lastTick = 0

    private let radius: CGFloat = 82

    var body: some View {
        OnboardingScreen(title: "Your ratio", subtitle: "Work time divided by Relax time. 2.0 : 1 means two hours of work per hour of relax. Drag the ring.") {
            ExampleBadge().stagedEntrance(1)

            ring.stagedEntrance(2)

            HStack(spacing: 12) {
                OnboardingChipButton(title: "More relax", icon: "minus") { nudge(-24) }
                OnboardingChipButton(title: "More work", icon: "plus") { nudge(24) }
            }
            .stagedEntrance(3)

            OnboardingMetricPair(work: dial.workMinutes, relax: dial.relaxMinutes)
                .stagedEntrance(4)
        }
        .onAppear(perform: sweepIn)
    }

    private var ring: some View {
        let sweep = min(0.95, abs(dial.degrees) / 360)
        let color = dial.isWork ? BrandTheme.workGreen : BrandTheme.alertRed
        return ZStack {
            Circle()
                .stroke(BrandTheme.divider, style: StrokeStyle(lineWidth: 6, dash: [2, 6]))
                .frame(width: 190, height: 190)
            Circle()
                .stroke(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.07), lineWidth: 12)
                .frame(width: 164, height: 164)
            arc(to: dial.isWork ? sweep : 0, color: BrandTheme.workGreen)
            arc(to: dial.isWork ? 0 : sweep, color: BrandTheme.alertRed)
                .scaleEffect(x: -1, y: 1)
            // 12 o'clock is 1.0 : 1.
            Capsule()
                .fill(BrandTheme.textPrimary.opacity(0.45))
                .frame(width: 3, height: 9)
                .offset(y: -radius)
            Circle()
                .fill(Color.white)
                .overlay(Circle().strokeBorder(color, lineWidth: 2))
                .frame(width: 14, height: 14)
                .offset(y: -radius)
                .rotationEffect(.degrees(dial.degrees))

            VStack(spacing: 3) {
                Text(dial.ratioText)
                    .font(BrandTheme.roundedMetricFont(size: 44, weight: .heavy))
                    .foregroundStyle(BrandTheme.textPrimary)
                    .contentTransition(.numericText())
                Text(dial.verdict)
                    .font(BrandTheme.telemetryFont(size: 10, weight: .bold))
                    .foregroundStyle(color)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(width: 136)
        }
        .frame(width: 200, height: 200)
        .contentShape(Circle())
        .highPriorityGesture(scrub)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Example ratio")
        .accessibilityValue("\(dial.ratioText), \(dial.verdict.lowercased())")
        .accessibilityAdjustableAction { direction in
            nudge(direction == .increment ? 24 : -24)
        }
    }

    private func arc(to end: Double, color: Color) -> some View {
        Circle()
            .trim(from: 0, to: end)
            .stroke(color, style: StrokeStyle(lineWidth: 12, lineCap: .round))
            .rotationEffect(.degrees(-90))
            .frame(width: 164, height: 164)
            .opacity(end > 0.003 ? 1 : 0)
    }

    private var scrub: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($lastAngle) { value, last, _ in
                let angle = atan2(value.location.y - 100, value.location.x - 100)
                defer { last = angle }
                guard let previous = last else { return }
                var delta = angle - previous
                if delta > .pi { delta -= 2 * .pi } else if delta < -.pi { delta += 2 * .pi }
                Task { @MainActor in apply(delta * 180 / .pi) }
            }
            .onEnded { _ in HapticManager.lightTick() }
    }

    private func apply(_ delta: Double) {
        dial = dial.nudged(by: delta)
        let tick = Int(dial.degrees / 12)
        if tick != lastTick {
            lastTick = tick
            HapticManager.rigidTick()
        }
    }

    private func nudge(_ delta: Double) {
        HapticManager.rigidTick()
        withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.85)) {
            dial = dial.nudged(by: delta)
        }
    }

    private func sweepIn() {
        guard !hasSwept else { return }
        hasSwept = true
        guard !reduceMotion else { return }
        let target = dial
        dial = OnboardingDial(degrees: 0)
        withAnimation(.easeInOut(duration: 0.9).delay(0.25)) { dial = target }
    }
}
