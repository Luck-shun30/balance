import SwiftUI

/// Press and hold to begin. The full-screen wave behind it is drawn by the flow view.
struct OnboardingWelcomeStep: View {
    @Binding var holdProgress: CGFloat
    let onComplete: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Resets by itself when the touch ends or is cancelled, so a hold can never stick.
    @GestureState private var isHolding = false

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 36) {
                    headline.stagedEntrance(0)
                    orb.stagedEntrance(1)
                    Text(isHolding ? "CALIBRATING…" : "HOLD TO BEGIN")
                        .font(BrandTheme.telemetryFont(size: 11, weight: .bold))
                        .tracking(1.4)
                        .foregroundStyle(holdProgress > 0.35 && !reduceMotion ? Color.white.opacity(0.9) : BrandTheme.textSecondary)
                        .stagedEntrance(2)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, BrandTheme.screenGutter)
                .frame(maxWidth: .infinity, minHeight: geo.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .task(id: isHolding) { await run() }
    }

    private var headline: some View {
        let lit = holdProgress > 0 && !reduceMotion
        return VStack(spacing: 8) {
            Text("Be more productive.")
                .font(BrandTheme.displayFont(size: 34, weight: .bold))
                .tracking(-0.5)
                .accessibilityAddTraits(.isHeader)
            Text("See your work and rest as one ratio.")
                .font(BrandTheme.captionFont(size: 15, weight: .medium))
        }
        .foregroundStyle(lit ? Color.white : BrandTheme.textPrimary)
        .shadow(color: Color.black.opacity(lit ? 0.9 : 0.0), radius: 8, x: 0, y: 3)
        .multilineTextAlignment(.center)
    }

    private var orb: some View {
        let grow = isHolding && !reduceMotion
        return ZStack {
            Circle()
                .stroke(BrandTheme.accentBlue.opacity(isHolding ? 0.35 : 0.14), lineWidth: 1.5)
                .frame(width: 220, height: 220)
                .scaleEffect(grow ? 1.08 + holdProgress * 0.08 : 1.0)

            Circle()
                .stroke(BrandTheme.divider, lineWidth: 5)
                .frame(width: 170, height: 170)
            Circle()
                .trim(from: 0, to: max(0, min(1, holdProgress)))
                .stroke(BrandTheme.accentBlue, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .frame(width: 170, height: 170)
                .rotationEffect(.degrees(-90))

            Circle()
                .fill(BrandTheme.surfaceGraphite)
                .frame(width: 140, height: 140)
                .shadow(color: BrandTheme.accentBlue.opacity(isHolding ? 0.55 : 0.18), radius: isHolding ? 24 : 10)

            Circle()
                .fill(LinearGradient(
                    colors: [Color(red: 0.20, green: 0.65, blue: 1.0), BrandTheme.accentBlue, Color(red: 0.03, green: 0.25, blue: 0.70)],
                    startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 90, height: 90)
                .scaleEffect(grow ? 1.16 + holdProgress * 0.12 : 1.0)
                .shadow(color: BrandTheme.accentBlue.opacity(isHolding ? 0.75 : 0.28), radius: isHolding ? 26 : 10)
                .overlay(
                    Image(systemName: "sparkles")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundStyle(Color.white)
                )
        }
        .frame(width: 240, height: 240)
        .contentShape(Circle())
        .gesture(DragGesture(minimumDistance: 0).updating($isHolding) { _, state, _ in state = true })
        // VoiceOver and Switch Control activate instead of holding.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Begin")
        .accessibilityHint("Starts setup")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onComplete() }
    }

    private func run() async {
        guard isHolding else {
            withAnimation(.easeOut(duration: 0.22)) { holdProgress = 0 }
            return
        }
        var progress = 0.0
        var pulses = 0
        while progress < 1 {
            let count = OnboardingHold.pulseCount(at: progress)
            if count > pulses {
                pulses = count
                HapticManager.onboardingPulse(intensity: OnboardingHold.intensity(at: progress))
            }
            do { try await Task.sleep(for: .milliseconds(16)) } catch { return }
            progress = min(1, progress + 0.022)
            holdProgress = progress
        }
        HapticManager.success()
        holdProgress = 0
        onComplete()
    }
}
