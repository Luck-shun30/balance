import SwiftUI

/// Daily goal with a live preview.
struct OnboardingGoalStep: View {
    @Binding var goal: OnboardingGoalDraft

    var body: some View {
        OnboardingScreen(title: "Target Balance", subtitle: "Scroll the wheels to set the day you’re aiming for.", spacing: 12) {
            VStack(spacing: 8) {
                Text(goal.ratioText)
                    .font(BrandTheme.roundedMetricFont(size: 48, weight: .bold))
                    .foregroundStyle(BrandTheme.accentBlue)
                    .contentTransition(.numericText())
                OnboardingBalanceBar(work: goal.totalWorkMinutes, relax: goal.chosenRelaxMinutes)
                Text(goal.ratio == nil
                     ? "No ratio without relax time. Your relax limit is saved as 15 minutes."
                     : String(format: "On target from %.1f to %.1f", goal.ratioRange.min, goal.ratioRange.max))
                    .multilineTextAlignment(.center)
                    .font(BrandTheme.telemetryFont(size: 12, weight: .bold))
                    .foregroundStyle(BrandTheme.textSecondary)
                    .contentTransition(.numericText())
            }
            .frame(maxWidth: .infinity)
            .padding(14)
            .onboardingCard()
            .animation(.snappy, value: goal)
            .accessibilityElement(children: .combine)
            .stagedEntrance(1)

            wheels("TARGET WORK DURATION", name: "Work", color: BrandTheme.workGreen,
                   hours: $goal.workHours, hourRange: 1...12, minutes: $goal.workMinutes)
                .stagedEntrance(2)
            wheels("TARGET RELAX DURATION", name: "Relax", color: BrandTheme.alertRed,
                   hours: $goal.relaxHours, hourRange: 0...6, minutes: $goal.relaxMinutes)
                .stagedEntrance(3)
        }
        .onChange(of: goal) { _, _ in HapticManager.rigidTick() }
    }

    private func wheels(_ title: String, name: String, color: Color, hours: Binding<Int>, hourRange: ClosedRange<Int>, minutes: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(BrandTheme.secondaryFont(size: 11, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(color)
            HStack(spacing: 8) {
                Picker("\(name) hours", selection: hours) {
                    ForEach(Array(hourRange), id: \.self) { Text("\($0)h").tag($0) }
                }
                Picker("\(name) minutes", selection: minutes) {
                    ForEach(Array(stride(from: 0, through: 55, by: 5)), id: \.self) {
                        Text(String(format: "%02dm", $0)).tag($0)
                    }
                }
            }
            .pickerStyle(.wheel)
            .frame(height: 90)
            .clipped()
        }
        .padding(12)
        .onboardingCard()
    }
}

/// Widget preview and how to add it.
struct OnboardingWidgetStep: View {
    @Binding var size: WidgetPreviewSheet.WidgetSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        OnboardingScreen(title: "Add the widget", subtitle: "Your ratio on the Home Screen.") {
            ExampleBadge().stagedEntrance(1)

            preview
                .frame(height: size == .large ? 310 : 175)
                .stagedEntrance(2)

            HStack(spacing: 8) {
                ForEach(WidgetPreviewSheet.WidgetSize.allCases) { option in
                    OnboardingChipButton(title: option.rawValue, isSelected: size == option) {
                        HapticManager.selection()
                        withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.78)) {
                            size = option
                        }
                    }
                }
            }
            .stagedEntrance(3)

            VStack(alignment: .leading, spacing: 12) {
                OnboardingRow(icon: "1.circle.fill", title: "Hold your Home Screen", detail: "Until the icons jiggle.")
                OnboardingRow(icon: "2.circle.fill", title: "Edit → Add Widget", detail: "Search for Moiety.")
                OnboardingRow(icon: "3.circle.fill", title: "Pick a size", detail: "Then tap Add Widget.")
            }
            .padding(16)
            .onboardingCard()
            .stagedEntrance(4)
        }
    }

    private var preview: some View {
        ZStack {
            switch size {
            case .small:
                framed(WorkRelaxSmallWidgetView(snapshot: .sample), width: 164, height: 164)
            case .medium:
                framed(WorkRelaxMediumWidgetView(snapshot: .sample), width: 320, height: 160)
            case .large:
                framed(WorkRelaxLargeWidgetView(snapshot: .sample), width: 300, height: 300)
            }
        }
        // Fixed-size artwork: the real widget caps its text the same way.
        .dynamicTypeSize(...DynamicTypeSize.large)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Example \(size.rawValue.lowercased()) widget")
    }

    private func framed(_ view: some View, width: CGFloat, height: CGFloat) -> some View {
        view
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: Color.black.opacity(0.4), radius: 16, x: 0, y: 6)
            .transition(reduceMotion ? .opacity : .scale(scale: 0.92).combined(with: .opacity))
    }
}

/// What was chosen, with a way back to each.
struct OnboardingRecapStep: View {
    let goal: OnboardingGoalDraft
    let goalSkipped: Bool
    let onEdit: (OnboardingPage) -> Void

    @EnvironmentObject private var store: AppDataStore

    var body: some View {
        OnboardingScreen(title: "Ready", subtitle: "Tap a line to change it.") {
            VStack(spacing: 10) {
                row(.access, icon: "hourglass", title: "Screen Time", value: access, order: 1)
                row(.workApps, icon: "briefcase.fill", title: "Work", value: count(.work), order: 2)
                row(.relaxApps, icon: "cup.and.saucer.fill", title: "Relax", value: count(.relax), order: 3)
                row(.goal, icon: "target", title: "Daily goal", value: goalSummary, order: 4)
            }
        }
    }

    private var access: String {
        switch store.permissionState {
        case .authorized: return "On"
        case .denied, .restricted: return "Off"
        default: return "Not set"
        }
    }

    private var goalSummary: String {
        goalSkipped ? "Not changed" : "\(goal.ratioText) · \(DurationFormatting.shortHoursMinutes(minutes: goal.totalWorkMinutes)) work"
    }

    private func count(_ bucket: OnboardingBucket) -> String {
        let count = OnboardingAppsStep.selected(bucket, in: store).count
        return count == 0 ? "None yet" : "\(count) selected"
    }

    private func row(_ page: OnboardingPage, icon: String, title: String, value: String, order: Int) -> some View {
        Button {
            HapticManager.selection()
            onEdit(page)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .foregroundStyle(BrandTheme.accentBlue)
                    .frame(width: 24)
                Text(title)
                    .font(BrandTheme.displayFont(size: 15, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)
                Spacer(minLength: 8)
                Text(value)
                    .font(BrandTheme.captionFont(size: 13, weight: .medium))
                    .foregroundStyle(BrandTheme.textSecondary)
                    .multilineTextAlignment(.trailing)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(BrandTheme.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(16)
            .onboardingCard()
        }
        .buttonStyle(PressStyle())
        .accessibilityHint("Edit")
        .stagedEntrance(order)
    }
}
