import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Haptics (additions only; HapticManager itself is unchanged)

extension HapticManager {
    #if canImport(UIKit)
    @MainActor private static let onboardingPulseGenerator = UIImpactFeedbackGenerator(style: .heavy)
    @MainActor private static let onboardingSnapGenerator = UIImpactFeedbackGenerator(style: .soft)
    #endif

    /// One step of a hold that is building up.
    @MainActor
    static func onboardingPulse(intensity: Double) {
        guard isEnabled else { return }
        #if canImport(UIKit)
        onboardingPulseGenerator.impactOccurred(intensity: CGFloat(intensity))
        onboardingPulseGenerator.prepare()
        #endif
    }

    /// Something dropped into place.
    @MainActor
    static func onboardingSnap() {
        guard isEnabled else { return }
        #if canImport(UIKit)
        onboardingSnapGenerator.impactOccurred(intensity: 1.0)
        onboardingSnapGenerator.prepare()
        #endif
    }
}

// MARK: - Staged entrance

private struct StagedEntrance: ViewModifier {
    let order: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown || reduceMotion ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 14)
            .onAppear {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.85).delay(Double(order) * 0.08)) {
                    shown = true
                }
            }
    }
}

extension View {
    /// Fades and lifts the view in once, `order` steps after the screen appears.
    func stagedEntrance(_ order: Int) -> some View {
        modifier(StagedEntrance(order: order))
    }

    func onboardingCard(border: Color = BrandTheme.cardBorder) -> some View {
        self
            .background(BrandTheme.surfaceGraphite)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(border, lineWidth: 0.8))
    }
}

// MARK: - Screen scaffold

/// Scrolls only when the content is taller than the screen (small phones, large Dynamic Type).
struct OnboardingScreen<Content: View>: View {
    let title: String
    let subtitle: String
    var spacing: CGFloat = 18
    @ViewBuilder var content: Content

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: spacing) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(title)
                            .font(BrandTheme.displayFont(size: 26, weight: .bold))
                            .foregroundStyle(BrandTheme.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                        Text(subtitle)
                            .font(BrandTheme.captionFont(size: 14))
                            .foregroundStyle(BrandTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 6)
                    .stagedEntrance(0)

                    content
                }
                .padding(.horizontal, BrandTheme.screenGutter)
                .padding(.bottom, 8)
                .frame(maxWidth: .infinity, minHeight: geo.size.height, alignment: .top)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}

/// Marks numbers that are made up for the demo.
struct ExampleBadge: View {
    var body: some View {
        Text("EXAMPLE")
            .font(BrandTheme.telemetryFont(size: 10, weight: .bold))
            .tracking(1.2)
            .foregroundStyle(BrandTheme.textSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .overlay(Capsule().strokeBorder(BrandTheme.textSecondary.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
            .accessibilityLabel("Example data, not yours")
    }
}

struct OnboardingRow: View {
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(BrandTheme.accentBlue)
                .frame(width: 24)
                .padding(.top, 2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(BrandTheme.displayFont(size: 15, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)
                Text(detail)
                    .font(BrandTheme.captionFont(size: 12))
                    .foregroundStyle(BrandTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Work and Relax as one proportional bar.
struct OnboardingBalanceBar: View {
    let work: Int
    let relax: Int

    var body: some View {
        GeometryReader { geo in
            let total = max(1, work + relax)
            HStack(spacing: 2) {
                if work > 0 {
                    Rectangle().fill(BrandTheme.workGreen)
                        .frame(width: geo.size.width * CGFloat(work) / CGFloat(total))
                }
                if relax > 0 {
                    Rectangle().fill(BrandTheme.alertRed)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .leading)
            .background(BrandTheme.divider)
        }
        .frame(height: 10)
        .clipShape(Capsule())
        .accessibilityHidden(true)
    }
}

/// A Work and a Relax figure side by side.
struct OnboardingMetricPair: View {
    let work: Int
    let relax: Int

    var body: some View {
        HStack(spacing: 12) {
            metric("WORK", work, BrandTheme.workGreen)
            metric("RELAX", relax, BrandTheme.alertRed)
        }
    }

    private func metric(_ label: String, _ minutes: Int, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(BrandTheme.displayFont(size: 11, weight: .bold))
                .foregroundStyle(color)
            Text(DurationFormatting.shortHoursMinutes(minutes: minutes))
                .font(BrandTheme.roundedMetricFont(size: 20, weight: .bold))
                .foregroundStyle(BrandTheme.textPrimary)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .onboardingCard()
        .accessibilityElement(children: .combine)
    }
}

struct OnboardingChipButton: View {
    let title: String
    var icon: String? = nil
    var tint: Color = BrandTheme.accentBlue
    var isSelected: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon { Image(systemName: icon).font(.system(size: 12, weight: .semibold)) }
                Text(title).font(BrandTheme.telemetryFont(size: 12, weight: .bold))
            }
            .foregroundStyle(isSelected ? BalanceDesign.onAction : BrandTheme.textPrimary)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(Capsule().fill(isSelected ? tint : BrandTheme.surfaceGraphite))
            .overlay(Capsule().strokeBorder(isSelected ? Color.clear : BrandTheme.cardBorder, lineWidth: 0.8))
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
