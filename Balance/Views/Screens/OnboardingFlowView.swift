import SwiftUI

public struct OnboardingFlowView: View {
    @EnvironmentObject private var store: AppDataStore
    @EnvironmentObject private var screenTimeService: ScreenTimeAuthorizationService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var page: OnboardingPage = .welcome
    @State private var isGoingForward = true
    @State private var isEditingFromRecap = false
    @State private var holdProgress: CGFloat = 0.0

    // Choices live here so Back and Continue keep them. None of the demo values are saved.
    @State private var dial = OnboardingDial(degrees: 60)
    @State private var hasSweptDial = false
    @State private var sort = OnboardingSort()
    @State private var split = OnboardingSplit(workPercent: 50)
    @State private var goal = OnboardingGoalDraft()
    @State private var goalSkipped = false
    @State private var widgetSize: WidgetPreviewSheet.WidgetSize = .small

    public let isReplay: Bool
    public let onDismiss: (() -> Void)?

    public init(isReplay: Bool = false, onDismiss: (() -> Void)? = nil) {
        self.isReplay = isReplay
        self.onDismiss = onDismiss
        #if DEBUG
        if !isReplay, let start = OnboardingPage.requested(in: ProcessInfo.processInfo.arguments) {
            _page = State(initialValue: start)
        }
        #endif
    }

    public var body: some View {
        ZStack {
            BrandTheme.canvasMidnight.ignoresSafeArea()

            if page == .welcome && holdProgress > 0 && !reduceMotion {
                holdWave
            }

            VStack(spacing: 0) {
                topStepBar
                    .padding(.horizontal, BrandTheme.screenGutter)
                    .padding(.top, 8)
                    .padding(.bottom, 8)

                ZStack {
                    pageContent
                        .id(page)
                        .transition(pageTransition)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()

                if page != .welcome {
                    bottomControls
                        .padding(.horizontal, BrandTheme.screenGutter)
                        .padding(.vertical, 12)
                }
            }
        }
    }

    @ViewBuilder
    private var pageContent: some View {
        switch page {
        case .welcome:
            OnboardingWelcomeStep(holdProgress: $holdProgress) { go(to: .ratio) }
        case .ratio:
            OnboardingRatioStep(dial: $dial, hasSwept: $hasSweptDial)
        case .sort:
            OnboardingSortStep(sort: $sort)
        case .split:
            OnboardingSplitStep(split: $split)
        case .privacy:
            OnboardingPrivacyStep()
        case .access:
            OnboardingPermissionStep()
        case .workApps:
            OnboardingAppsStep(bucket: .work) { go(to: .access) }
        case .relaxApps:
            OnboardingAppsStep(bucket: .relax) { go(to: .access) }
        case .devices:
            OnboardingDevicesStep()
        case .goal:
            OnboardingGoalStep(goal: $goal)
        case .widget:
            OnboardingWidgetStep(size: $widgetSize)
        case .recap:
            OnboardingRecapStep(goal: goal, goalSkipped: !savesGoal) {
                isEditingFromRecap = true
                go(to: $0)
            }
        }
    }

    private var pageTransition: AnyTransition {
        if reduceMotion { return .opacity }
        return .asymmetric(
            insertion: .move(edge: isGoingForward ? .trailing : .leading).combined(with: .opacity),
            removal: .opacity
        )
    }

    private func go(to target: OnboardingPage) {
        isGoingForward = target.rawValue > page.rawValue
        if target == .recap { isEditingFromRecap = false }
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.4, dampingFraction: 0.86)) {
            page = target
        }
        AccessibilityNotification.ScreenChanged().post()
    }

    // MARK: - Hold wave (welcome only)

    private var holdWave: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(
                    colors: [
                        Color(red: 0.22, green: 0.68, blue: 1.0).opacity(0.95),
                        BrandTheme.accentBlue.opacity(0.88),
                        Color(red: 0.03, green: 0.18, blue: 0.55).opacity(0.75),
                        Color.clear
                    ],
                    center: .center, startRadius: 15, endRadius: 90))
                .frame(width: 180, height: 180)
                .scaleEffect(1.0 + holdProgress * 12.0)
                .opacity(min(1.0, 0.35 + holdProgress * 0.9))

            Circle()
                .stroke(
                    LinearGradient(
                        colors: [
                            Color(red: 0.45, green: 0.85, blue: 1.0).opacity(0.90),
                            BrandTheme.accentBlue.opacity(0.60),
                            Color.white.opacity(0.80)
                        ],
                        startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: max(2, 8 * (1.0 - holdProgress)))
                .frame(width: 140, height: 140)
                .scaleEffect(1.0 + holdProgress * 11.0)
                .opacity(max(0, 1.0 - holdProgress * 0.45))
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    // MARK: - Top Step Progress Bar

    private var topStepBar: some View {
        let total = OnboardingPage.allCases.count
        return VStack(spacing: 6) {
            HStack {
                Text("MOIETY")
                    .font(BrandTheme.telemetryFont(size: 11, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(BrandTheme.accentBlue)

                Spacer()

                Text("\(page.rawValue) OF \(total)")
                    .font(BrandTheme.telemetryFont(size: 11, weight: .bold))
                    .foregroundStyle(BrandTheme.textSecondary)
                    .contentTransition(.numericText())
                    .accessibilityLabel("Step \(page.rawValue) of \(total)")

                if page.isSkippable && !isEditingFromRecap {
                    topButton("Skip") { skip() }
                }

                if isReplay {
                    topButton("Close") {
                        HapticManager.selection()
                        onDismiss?()
                    }
                }
            }
            .frame(minHeight: 32)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(BrandTheme.divider)
                    Capsule()
                        .fill(BrandTheme.accentBlue)
                        .frame(width: geo.size.width * CGFloat(page.rawValue) / CGFloat(total))
                }
            }
            .frame(height: 3)
            .accessibilityHidden(true)
        }
    }

    private func topButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(BrandTheme.captionFont(size: 12, weight: .semibold))
                .foregroundStyle(BrandTheme.textPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Capsule().fill(BrandTheme.surfaceGraphite))
                .overlay(Capsule().strokeBorder(BrandTheme.cardBorder, lineWidth: 0.5))
                .contentShape(Rectangle().inset(by: -8))
        }
        .buttonStyle(.plain)
        .padding(.leading, 6)
    }

    // MARK: - Bottom Controls

    private var bottomControls: some View {
        HStack(spacing: 10) {
            Button {
                HapticManager.selection()
                if let previous = page.previous { go(to: previous) }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(BrandTheme.surfaceGraphite))
                    .overlay(Circle().strokeBorder(BrandTheme.cardBorder, lineWidth: 0.8))
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Back")

            Button {
                if let next = page.destination(editingFromRecap: isEditingFromRecap) {
                    HapticManager.mediumImpact()
                    if page == .goal { goalSkipped = false }
                    go(to: next)
                } else {
                    finish()
                }
            } label: {
                Text(page == .recap ? "ENTER DASHBOARD" : (isEditingFromRecap ? "DONE" : "CONTINUE"))
                    .font(BrandTheme.displayFont(size: 15, weight: .bold))
                    .tracking(0.5)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .foregroundStyle(BalanceDesign.onAction)
                    .background(Capsule().fill(BrandTheme.accentBlue))
            }
            .buttonStyle(PressStyle(scaleAmount: 0.96))
        }
    }

    private func skip() {
        guard let next = page.next else { return }
        HapticManager.selection()
        if page == .goal { goalSkipped = true }
        go(to: next)
    }

    /// A replay leaves saved goals alone unless the wheels were moved.
    private var savesGoal: Bool {
        !goalSkipped && !(isReplay && goal == OnboardingGoalDraft())
    }

    private func finish() {
        let now = Date()

        // 1. Save the Work, Relax and Ratio goals, unless the goal screen was skipped
        if savesGoal {
            for item in goal.goals(now: now) {
                store.upsertGoal(item, now: now)
            }
        }

        // 2. Use live data only with real access; otherwise start with the manual log.
        // A replay changes nothing the person set up before.
        if store.permissionState == .authorized {
            if !isReplay { store.preferences.activeDataSource = .liveScreenTime }
            screenTimeService.saveSelectionsAndSyncTokens(into: store, now: now)
            screenTimeService.startDailyMonitoring()
        } else if !isReplay {
            store.preferences.activeDataSource = .manualOnly
        }

        // 3. Enter Dashboard (the store plays the success haptic)
        store.completeOnboarding(now: now)
        onDismiss?()
    }
}
