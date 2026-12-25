import SwiftUI

/// Hands-on Work / Relax sorting with example apps. Nothing here reaches the store.
struct OnboardingSortStep: View {
    @Binding var sort: OnboardingSort

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var drag: CGSize = .zero

    var body: some View {
        OnboardingScreen(title: "Sort your apps", subtitle: "You decide what counts. Drag the card onto Work or Relax, or just tap one.") {
            ExampleBadge().stagedEntrance(1)

            card
                .zIndex(1)
                .stagedEntrance(2)

            HStack(spacing: 12) {
                bin(.work, color: BrandTheme.workGreen, icon: "briefcase.fill")
                bin(.relax, color: BrandTheme.alertRed, icon: "cup.and.saucer.fill")
            }
            .stagedEntrance(3)

            VStack(spacing: 8) {
                Text(sort.ratioText)
                    .font(BrandTheme.roundedMetricFont(size: 40, weight: .heavy))
                    .foregroundStyle(BrandTheme.textPrimary)
                    .contentTransition(.numericText())
                OnboardingBalanceBar(work: sort.minutes(in: .work), relax: sort.minutes(in: .relax))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Example ratio \(sort.ratioText)")
            .stagedEntrance(4)
        }
    }

    @ViewBuilder
    private var card: some View {
        if let app = sort.current {
            HStack(spacing: 12) {
                Image(systemName: app.symbol)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(BrandTheme.accentBlue)
                    .frame(width: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(app.id)
                        .font(BrandTheme.displayFont(size: 18, weight: .bold))
                        .foregroundStyle(BrandTheme.textPrimary)
                    Text(DurationFormatting.shortHoursMinutes(minutes: app.minutes))
                        .font(BrandTheme.captionFont(size: 12))
                        .foregroundStyle(BrandTheme.textSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "hand.draw")
                    .foregroundStyle(BrandTheme.textSecondary)
            }
            .padding(16)
            .frame(minHeight: 76)
            .onboardingCard(border: BrandTheme.accentBlue.opacity(0.5))
            .offset(drag)
            .rotationEffect(.degrees(reduceMotion ? 0 : Double(drag.width / 30)))
            .highPriorityGesture(
                DragGesture()
                    .updating($drag) { value, state, _ in state = value.translation }
                    .onEnded { value in
                        if let bucket = OnboardingSort.bucket(forDragX: value.translation.width, y: value.translation.height) {
                            place(bucket)
                        }
                    }
            )
            .id(app.id)
            .transition(reduceMotion ? .opacity : .scale(scale: 0.9).combined(with: .opacity))
            .accessibilityElement(children: .combine)
            .accessibilityHint("Choose Work or Relax below")
            .accessibilityAction(named: "Sort into Work") { place(.work) }
            .accessibilityAction(named: "Sort into Relax") { place(.relax) }
        } else {
            VStack(spacing: 8) {
                Text("Sorted. Change any app, any time.")
                    .font(BrandTheme.displayFont(size: 15, weight: .semibold))
                    .foregroundStyle(BrandTheme.textPrimary)
                OnboardingChipButton(title: "Sort again", icon: "arrow.counterclockwise") {
                    HapticManager.selection()
                    withAnimation { sort.reset() }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 76)
        }
    }

    private func bin(_ bucket: OnboardingBucket, color: Color, icon: String) -> some View {
        let hovering = OnboardingSort.bucket(forDragX: drag.width, y: drag.height) == bucket
        return Button {
            place(bucket)
        } label: {
            VStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 22, weight: .semibold))
                Text(bucket.rawValue).font(BrandTheme.displayFont(size: 16, weight: .bold))
                Text("\(sort.count(in: bucket))")
                    .font(BrandTheme.roundedMetricFont(size: 20))
                    .contentTransition(.numericText())
            }
            .foregroundStyle(color)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(color.opacity(hovering ? 0.28 : 0.1))
            .onboardingCard(border: color.opacity(hovering ? 1 : 0.35))
            .scaleEffect(hovering && !reduceMotion ? 1.04 : 1)
        }
        .buttonStyle(PressStyle())
        .disabled(sort.current == nil)
        .accessibilityLabel("\(bucket.rawValue), \(sort.count(in: bucket)) sorted")
        .accessibilityHint(sort.current.map { "Sorts \($0.id) into \(bucket.rawValue)" } ?? "")
    }

    private func place(_ bucket: OnboardingBucket) {
        HapticManager.onboardingSnap()
        withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.8)) {
            sort.place(bucket)
        }
    }
}

/// Split Time for apps that are both.
struct OnboardingSplitStep: View {
    @Binding var split: OnboardingSplit

    var body: some View {
        OnboardingScreen(title: "Both? Split it.", subtitle: "Some apps are work and rest. Give each side a share of the time.") {
            ExampleBadge().stagedEntrance(1)

            VStack(spacing: 14) {
                HStack {
                    Label("Video streaming", systemImage: "play.rectangle.fill")
                        .font(BrandTheme.displayFont(size: 17, weight: .bold))
                        .foregroundStyle(BrandTheme.textPrimary)
                    Spacer()
                    Text("\(Int(split.workPercent))% work")
                        .font(BrandTheme.roundedMetricFont(size: 18))
                        .foregroundStyle(BrandTheme.accentBlue)
                        .contentTransition(.numericText())
                }
                OnboardingBalanceBar(work: split.workMinutes, relax: split.relaxMinutes)
                Slider(value: $split.workPercent, in: 0...100, step: 5)
                    .tint(BrandTheme.workGreen)
                    .accessibilityLabel("Example work share")
                    .accessibilityValue("\(Int(split.workPercent)) percent work")
                HStack(spacing: 12) {
                    OnboardingChipButton(title: "Less work", icon: "minus") { split = split.nudged(by: -25) }
                    OnboardingChipButton(title: "More work", icon: "plus") { split = split.nudged(by: 25) }
                }
            }
            .padding(16)
            .onboardingCard()
            .stagedEntrance(2)

            OnboardingMetricPair(work: split.workMinutes, relax: split.relaxMinutes)
                .stagedEntrance(3)

            Text("Later: tap an app on your dashboard, then Split Time.")
                .font(BrandTheme.captionFont(size: 12))
                .foregroundStyle(BrandTheme.textSecondary)
                .multilineTextAlignment(.center)
                .stagedEntrance(4)
        }
        .onChange(of: split.workPercent) { _, _ in HapticManager.selection() }
    }
}
