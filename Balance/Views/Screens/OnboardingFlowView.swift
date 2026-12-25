import SwiftUI
#if canImport(FamilyControls) && os(iOS)
import FamilyControls
#endif

public struct OnboardingFlowView: View {
    @EnvironmentObject private var store: AppDataStore
    @EnvironmentObject private var screenTimeService: ScreenTimeAuthorizationService
    @Environment(\.colorScheme) private var colorScheme

    @State private var step: Int = 1
    @State private var holdProgress: CGFloat = 0.0
    @State private var isHolding: Bool = false
    @State private var lastHoldHapticStep: Int = -1
    @State private var timer: Timer? = nil

    // Interactive dial state in Step 2 (Bi-Directional Rotary Dial)
    @State private var onboardingScrubDegrees: Double = 60.0
    @State private var onboardingLastTouchAngle: Double? = nil
    @State private var lastHapticTick: Int = 0

    // Real Apple Screen Time FamilyActivityPicker sheet states (Steps 4 & 5)
    #if canImport(FamilyControls) && os(iOS)
    @State private var showWorkPicker: Bool = false
    @State private var showRelaxPicker: Bool = false
    #endif

    // Alarm-clock drum scroll-through target ratio in Step 6
    @State private var targetWorkHours: Int = 4
    @State private var targetWorkMinutes: Int = 0
    @State private var targetRelaxHours: Int = 1
    @State private var targetRelaxMinutes: Int = 40

    private var computedTargetRatio: Double? {
        let relaxMins = targetRelaxHours * 60 + targetRelaxMinutes
        guard relaxMins > 0 else { return nil }
        let work = Double(targetWorkHours * 60 + targetWorkMinutes)
        return work / Double(relaxMins)
    }

    private var formattedTargetRatio: String {
        guard let ratio = computedTargetRatio else { return "—" }
        return String(format: "%.1f : 1", ratio)
    }

    // Interactive widget preview size in Step 7
    @State private var selectedWidgetSize: WidgetPreviewSheet.WidgetSize = .small
    @State private var isRequestingScreenTimeOnboarding: Bool = false
    @State private var showScreenTimeAlert: Bool = false

    public let isReplay: Bool
    public let onDismiss: (() -> Void)?

    public init(isReplay: Bool = false, onDismiss: (() -> Void)? = nil) {
        self.isReplay = isReplay
        self.onDismiss = onDismiss
    }

    private var totalSteps: Int { 7 }

    public var body: some View {
        ZStack {
            BrandTheme.canvasMidnight.ignoresSafeArea()

            // Full-screen GPU-composited Radial Wave Takeover (Step 1 only — zero offscreen blur rasterization)
            if step == 1 && holdProgress > 0 {
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    Color(red: 0.22, green: 0.68, blue: 1.0).opacity(0.95),
                                    BrandTheme.accentBlue.opacity(0.88),
                                    Color(red: 0.03, green: 0.18, blue: 0.55).opacity(0.75),
                                    Color.clear
                                ],
                                center: .center,
                                startRadius: 15,
                                endRadius: 90
                            )
                        )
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
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: max(2, 8 * (1.0 - holdProgress))
                        )
                        .frame(width: 140, height: 140)
                        .scaleEffect(1.0 + holdProgress * 11.0)
                        .opacity(max(0, 1.0 - holdProgress * 0.45))
                }
                .allowsHitTesting(false)
                .ignoresSafeArea()
            }

            VStack(spacing: 0) {
                // Top Step Progress Indicator
                topStepBar
                    .padding(.horizontal, BrandTheme.screenGutter)
                    .padding(.top, 16)
                    .padding(.bottom, 12)

                // Lazy per-step view switcher avoids eager heavy view allocation & UIPageViewController touch stealing on launch
                Group {
                    switch step {
                    case 1:
                        step1HoldToCalibrate
                    case 2:
                        step2InteractiveDial
                    case 3:
                        step3ScreenTimeRequest
                    case 4:
                        step4SelectWorkApps
                    case 5:
                        step5SelectRelaxApps
                    case 6:
                        step6TargetRatio
                    default:
                        step7WidgetPreview
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .animation(.spring(response: 0.35, dampingFraction: 0.84), value: step)

                // Bottom Action Button (Steps 2-5)
                if step > 1 {
                    bottomControls
                        .padding(.horizontal, BrandTheme.screenGutter)
                        .padding(.vertical, 16)
                }
            }
        }
        .onDisappear {
            timer?.invalidate()
            timer = nil
        }
        .alert("“Balance” Would Like to Access Screen Time", isPresented: $showScreenTimeAlert) {
            Button("Allow") {
                HapticManager.success()
                isRequestingScreenTimeOnboarding = true
                Task {
                    await screenTimeService.requestIndividualAuthorization(store: store)
                    isRequestingScreenTimeOnboarding = false
                }
            }
            Button("Don't Allow", role: .cancel) {
                HapticManager.warning()
                screenTimeService.recordExplicitDenial(into: store)
            }
        } message: {
            Text("Balance uses Screen Time to monitor your classified app activity and calculate your live daily ratio entirely on-device.")
        }
    }

    // MARK: - Top Step Progress Bar
    private var topStepBar: some View {
        VStack(spacing: 6) {
            HStack {
                Text("BALANCE")
                    .font(BrandTheme.telemetryFont(size: 11, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(BrandTheme.accentBlue)

                Spacer()

                Text("\(step) OF \(totalSteps)")
                    .font(BrandTheme.telemetryFont(size: 11, weight: .bold))
                    .foregroundStyle(BrandTheme.textSecondary)

                if isReplay {
                    Button {
                        HapticManager.selection()
                        onDismiss?()
                    } label: {
                        Text("Close")
                            .font(BrandTheme.captionFont(size: 12, weight: .semibold))
                            .foregroundStyle(BrandTheme.textPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(BrandTheme.surfaceGraphite))
                            .overlay(Capsule().strokeBorder(BrandTheme.cardBorder, lineWidth: 0.5))
                    }
                    .buttonStyle(.plain)
                    .padding(.leading, 6)
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(BrandTheme.divider)
                        .frame(height: 3)

                    Capsule()
                        .fill(BrandTheme.accentBlue)
                        .frame(width: geo.size.width * CGFloat(step) / CGFloat(totalSteps), height: 3)
                        .animation(.spring(response: 0.35, dampingFraction: 0.75), value: step)
                }
            }
            .frame(height: 3)
        }
    }

    // MARK: - Step 1: Atoms-Style Full-Screen Splash Takeover
    private var step1HoldToCalibrate: some View {
        VStack(spacing: 36) {
            Spacer()

            // Minimalist Headline with Luminous High Contrast
            VStack(spacing: 8) {
                Text("Be more productive.")
                    .font(BrandTheme.displayFont(size: 34, weight: .bold))
                    .tracking(-0.5)
                    .foregroundStyle(holdProgress > 0 ? Color.white : BrandTheme.textPrimary)
                    .shadow(color: Color.black.opacity(holdProgress > 0 ? 0.9 : 0.0), radius: 8, x: 0, y: 3)

                Text("Achieve equilibrium between focus and rest.")
                    .font(BrandTheme.captionFont(size: 15, weight: .medium))
                    .foregroundStyle(holdProgress > 0 ? Color.white : BrandTheme.textPrimary)
                    .shadow(color: Color.black.opacity(holdProgress > 0 ? 0.9 : 0.0), radius: 6, x: 0, y: 2)
            }
            .multilineTextAlignment(.center)

            // Interactive Center Orb Trigger with Instant 60fps Fluid Motion
            ZStack {
                Circle()
                    .stroke(BrandTheme.accentBlue.opacity(isHolding ? 0.35 : 0.14), lineWidth: 1.5)
                    .frame(width: 220, height: 220)
                    .scaleEffect(isHolding ? 1.08 + holdProgress * 0.08 : 1.0)

                Circle()
                    .trim(from: 0, to: max(0.0, min(1.0, holdProgress)))
                    .stroke(BrandTheme.accentBlue, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .frame(width: 170, height: 170)
                    .rotationEffect(.degrees(-90))
                    .background(
                        Circle()
                            .stroke(BrandTheme.divider, lineWidth: 5)
                            .frame(width: 170, height: 170)
                    )

                // Concentric Halo
                Circle()
                    .fill(BrandTheme.surfaceGraphite)
                    .frame(width: 140, height: 140)
                    .shadow(color: BrandTheme.accentBlue.opacity(isHolding ? 0.55 : 0.18), radius: isHolding ? 24 : 10)

                // Glowing Center Action Orb
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.20, green: 0.65, blue: 1.0),
                                BrandTheme.accentBlue,
                                Color(red: 0.03, green: 0.25, blue: 0.70)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 90, height: 90)
                    .scaleEffect(isHolding ? (1.16 + holdProgress * 0.12) : 1.0)
                    .shadow(color: BrandTheme.accentBlue.opacity(isHolding ? 0.75 : 0.28), radius: isHolding ? 26 : 10)
                    .overlay(
                        Image(systemName: "sparkles")
                            .font(.system(size: 32, weight: .bold))
                            .foregroundStyle(Color.white)
                            .scaleEffect(isHolding ? 1.1 : 1.0)
                    )
            }
            .frame(width: 240, height: 240)
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !isHolding {
                            isHolding = true
                            startHolding()
                        }
                    }
                    .onEnded { _ in
                        stopHolding()
                    }
            )

            Text(isHolding ? "CALIBRATING…" : "HOLD TO BEGIN")
                .font(BrandTheme.telemetryFont(size: 11, weight: .bold))
                .tracking(1.4)
                .foregroundStyle(holdProgress > 0.35 ? Color.white.opacity(0.9) : BrandTheme.textSecondary)

            Spacer()
        }
        .padding(.horizontal, BrandTheme.screenGutter)
    }

    private func startHolding() {
        HapticManager.mediumImpact()
        lastHoldHapticStep = 0
        timer?.invalidate()
        let scheduled = Timer(timeInterval: 1.0 / 60.0, repeats: true) { _ in
            Task { @MainActor in
                guard isHolding, step == 1 else {
                    timer?.invalidate()
                    return
                }
                holdProgress = min(1.0, holdProgress + 0.022)
                let bucket = Int(holdProgress * 5.0)
                if bucket > lastHoldHapticStep && bucket < 5 {
                    lastHoldHapticStep = bucket
                    HapticManager.rigidTick()
                }
                if holdProgress >= 1.0 {
                    timer?.invalidate()
                    timer = nil
                    HapticManager.success()
                    isHolding = false
                    holdProgress = 0.0
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.84)) {
                        step = 2
                    }
                }
            }
        }
        RunLoop.main.add(scheduled, forMode: .common)
        timer = scheduled
    }

    private func stopHolding() {
        timer?.invalidate()
        timer = nil
        isHolding = false
        lastHoldHapticStep = -1
        if step == 1 {
            withAnimation(.easeOut(duration: 0.22)) {
                holdProgress = 0.0
            }
        } else {
            holdProgress = 0.0
        }
    }

    // MARK: - Step 2: Interactive Bi-Directional Dial Scrubber
    private var step2InteractiveDial: some View {
        let isWork = onboardingScrubDegrees >= 0
        let absDeg = abs(onboardingScrubDegrees)
        let activeColor = isWork ? BrandTheme.workGreen : BrandTheme.alertRed
        let sweepFrac = min(0.95, max(0.015, absDeg / 360.0))

        let simRatio: Double = {
            if isWork {
                return 1.0 + (onboardingScrubDegrees / 80.0)
            } else {
                return max(0.0, 1.0 - (absDeg / 300.0))
            }
        }()

        let ratioStr: String = {
            if simRatio < 0.05 {
                return "< 0.1 : 1"
            }
            return String(format: "%.1f : 1", simRatio)
        }()

        let workFrac = simRatio / (simRatio + 1.0)
        let relaxFrac = 1.0 / (simRatio + 1.0)
        let workMins = Int((300.0 * workFrac).rounded())
        let relaxMins = Int((300.0 * relaxFrac).rounded())

        return VStack(spacing: 24) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Dynamic Dial")
                    .font(BrandTheme.displayFont(size: 26, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)

                Text("Touch and scrub the ring to test simulated ratios.")
                    .font(BrandTheme.captionFont(size: 14, weight: .regular))
                    .foregroundStyle(BrandTheme.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 10)

            // Live Interactive Dial with Centered Touch Coordinates
            GeometryReader { geo in
                let dialCenter = CGPoint(x: geo.size.width / 2.0, y: geo.size.height / 2.0)
                let radius: CGFloat = 82

                ZStack {
                    Circle()
                        .stroke(BrandTheme.divider, style: StrokeStyle(lineWidth: 6, dash: [2, 6]))
                        .frame(width: 190, height: 190)

                    // 12 o'Clock Origin Marker (1.0 : 1 Equilibrium Notch)
                    Capsule()
                        .fill(BrandTheme.textPrimary.opacity(0.45))
                        .frame(width: 3, height: 9)
                        .offset(y: -82)

                    Circle()
                        .stroke(
                            colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.07),
                            lineWidth: 12
                        )
                        .frame(width: 164, height: 164)

                    // Active Arc
                    if isWork {
                        // Clockwise Arc in GREEN for Work > Relax (Ratio > 1.0)
                        if absDeg > 1.0 {
                            Circle()
                                .trim(from: 0, to: CGFloat(sweepFrac))
                                .stroke(BrandTheme.workGreen, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                                .frame(width: 164, height: 164)
                        }
                    } else {
                        // Counter-Clockwise Arc in RED for Relax > Work (Decimal Ratio < 1.0)
                        if absDeg > 1.0 {
                            Circle()
                                .trim(from: 0, to: CGFloat(sweepFrac))
                                .stroke(BrandTheme.alertRed, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                                .scaleEffect(x: -1, y: 1)
                                .frame(width: 164, height: 164)
                        }
                    }

                    // Reticle Pip Indicator on Arc Tip
                    let pipAngleDeg = isWork ? (-90.0 + onboardingScrubDegrees) : (-90.0 - absDeg)
                    let rad = pipAngleDeg * .pi / 180.0
                    Circle()
                        .fill(Color.white)
                        .overlay(Circle().strokeBorder(activeColor, lineWidth: 2))
                        .frame(width: 14, height: 14)
                        .offset(x: radius * CGFloat(cos(rad)), y: radius * CGFloat(sin(rad)))

                    VStack(spacing: 3) {
                        Text(ratioStr)
                            .font(BrandTheme.roundedMetricFont(size: 44, weight: .heavy))
                            .foregroundStyle(BrandTheme.textPrimary)

                        HStack(spacing: 5) {
                            Text(absDeg < 2.0 ? "1:1 EQUILIBRIUM" : (isWork ? "WORK DOMINANT (+)" : "RELAX DOMINANT (−)"))
                                .font(BrandTheme.telemetryFont(size: 10, weight: .bold))
                                .foregroundStyle(activeColor)
                        }
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { val in
                            let dx = val.location.x - dialCenter.x
                            let dy = val.location.y - dialCenter.y
                            let currentTouchRad = atan2(dy, dx)

                            guard let last = onboardingLastTouchAngle else {
                                onboardingLastTouchAngle = currentTouchRad
                                return
                            }

                            var delta = currentTouchRad - last
                            if delta > .pi {
                                delta -= 2.0 * .pi
                            } else if delta < -.pi {
                                delta += 2.0 * .pi
                            }

                            let deltaDegrees = delta * 180.0 / .pi
                            let newAngle = max(-300.0, min(330.0, onboardingScrubDegrees + deltaDegrees))
                            onboardingScrubDegrees = newAngle
                            onboardingLastTouchAngle = currentTouchRad

                            let step = Int(newAngle / 12.0)
                            if step != lastHapticTick {
                                lastHapticTick = step
                                HapticManager.rigidTick()
                            }
                        }
                        .onEnded { _ in
                            onboardingLastTouchAngle = nil
                            HapticManager.lightTick()
                        }
                )
            }
            .frame(height: 200)

            // Twin Metric Preview
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("WORK")
                        .font(BrandTheme.displayFont(size: 11, weight: .bold))
                        .foregroundStyle(BrandTheme.textSecondary)
                    Text(DurationFormatting.shortHoursMinutes(minutes: workMins))
                        .font(BrandTheme.roundedMetricFont(size: 18, weight: .bold))
                        .foregroundStyle(isWork ? BrandTheme.workGreen : BrandTheme.textPrimary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .telemetryCard(padding: 14, cornerRadius: 16)

                VStack(alignment: .leading, spacing: 4) {
                    Text("RELAX")
                        .font(BrandTheme.displayFont(size: 11, weight: .bold))
                        .foregroundStyle(BrandTheme.textSecondary)
                    Text(DurationFormatting.shortHoursMinutes(minutes: relaxMins))
                        .font(BrandTheme.roundedMetricFont(size: 18, weight: .bold))
                        .foregroundStyle(!isWork ? BrandTheme.alertRed : BrandTheme.textPrimary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .telemetryCard(padding: 14, cornerRadius: 16)
            }

            Spacer()
        }
        .padding(.horizontal, BrandTheme.screenGutter)
    }

    // MARK: - Step 3: Screen Time Request (Unlocks FamilyActivityPicker)
    private var step3ScreenTimeRequest: some View {
        let isSystemApproved = screenTimeService.systemAuthorizationApproved
        let isLocalFallback = !isSystemApproved && store.permissionState == .authorized
        let isAuth = isSystemApproved || isLocalFallback
        let isDenied = store.permissionState == .denied
        let statusColor = isSystemApproved ? BrandTheme.workGreen : (isLocalFallback ? BrandTheme.accentBlue : (isDenied ? BrandTheme.alertRed : BrandTheme.accentBlue))
        let statusText = isSystemApproved ? "APPROVED BY IOS" : (isLocalFallback ? "LOCAL PICKER READY" : (isDenied ? "DENIED" : "NOT DETERMINED"))

        return VStack(spacing: 16) {
            // Header & Status
            VStack(spacing: 8) {
                Text("Enable Screen Time")
                    .font(BrandTheme.displayFont(size: 26, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)

                HStack(spacing: 6) {
                    Text(statusText)
                        .font(BrandTheme.telemetryFont(size: 11, weight: .bold))
                        .tracking(1.0)
                        .foregroundStyle(statusColor)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 5)
                .background(Capsule().fill(BrandTheme.surfaceGraphite))
                .overlay(
                    Capsule().strokeBorder(statusColor.opacity(0.4), lineWidth: 0.8)
                )
            }
            .padding(.top, 10)

            Spacer(minLength: 0)

            // Center Luminous Shield Card
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                statusColor.opacity(0.3),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 16,
                            endRadius: 85
                        )
                    )
                    .frame(width: 160, height: 160)

                Circle()
                    .fill(.ultraThinMaterial)
                    .frame(width: 110, height: 110)
                    .overlay(
                        Circle()
                            .strokeBorder(statusColor.opacity(0.5), lineWidth: 1.5)
                    )

                Image(systemName: isAuth ? "checkmark.shield.fill" : (isDenied ? "xmark.shield.fill" : "hourglass"))
                    .font(.system(size: 44, weight: .semibold))
                    .foregroundStyle(statusColor)
                    .animation(.spring(response: 0.35, dampingFraction: 0.75), value: store.permissionState)
            }

            // Key Guarantees Card
            VStack(spacing: 12) {
                onboardingGuaranteeRow(
                    icon: "lock.shield.fill",
                    title: "Privacy-Preserving Tokens",
                    subtitle: "Apple hides raw browsing logs using encrypted tokens rendered on-device."
                )

                Divider().overlay(BrandTheme.divider)

                onboardingGuaranteeRow(
                    icon: "apps.iphone",
                    title: "Choose Your Real Apps",
                    subtitle: "Unlock Apple’s app selector on the next steps to pick Work and Relax apps."
                )

                Divider().overlay(BrandTheme.divider)

                onboardingGuaranteeRow(
                    icon: "chart.bar.fill",
                    title: "Threshold Ratio Tracking",
                    subtitle: "Monitors selected activity milestones to compute your daily Work to Relax balance."
                )
            }
            .padding(16)
            .background(BrandTheme.surfaceGraphite)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(BrandTheme.cardBorder, lineWidth: 0.8)
            )

            Spacer(minLength: 0)

            // Action Card
            if !isAuth {
                Button {
                    HapticManager.mediumImpact()
                    showScreenTimeAlert = true
                } label: {
                    HStack(spacing: 10) {
                        if isRequestingScreenTimeOnboarding {
                            ProgressView()
                                .tint(Color.white)
                        } else {
                            Image(systemName: "lock.open.fill")
                                .font(.system(size: 15, weight: .bold))
                        }

                        Text(isDenied ? "REQUEST SCREEN TIME AGAIN" : "AUTHORIZE SCREEN TIME ACCESS")
                            .font(BrandTheme.displayFont(size: 14, weight: .bold))
                            .tracking(0.5)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .foregroundStyle(Color.white)
                    .background(Capsule().fill(isDenied ? BrandTheme.alertRed : BrandTheme.accentBlue))
                }
                .buttonStyle(PressStyle())
                .disabled(isRequestingScreenTimeOnboarding)
            } else {
                VStack(spacing: 4) {
                    HStack(spacing: 8) {
                        Image(systemName: isSystemApproved ? "checkmark.circle.fill" : "info.circle.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(statusColor)

                        Text(isSystemApproved ? "SCREEN TIME APPROVED BY IOS" : "LOCAL TRACKING READY (PERSONAL TEAM)")
                            .font(BrandTheme.displayFont(size: 13, weight: .bold))
                            .foregroundStyle(statusColor)
                    }

                    if isLocalFallback {
                        Text("Family Controls entitlement is not provisioned on this signing profile. Local labeling & manual session tracking active.")
                            .font(BrandTheme.captionFont(size: 11, weight: .regular))
                            .foregroundStyle(BrandTheme.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .padding(.horizontal, 12)
                .background(statusColor.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(statusColor.opacity(0.4), lineWidth: 1)
                )
            }
        }
        .padding(.horizontal, BrandTheme.screenGutter)
    }

    // MARK: - Step 4: Pick Real Work Apps & Websites (Opal / One Sec / ScreenZen Pattern)
    private var step4SelectWorkApps: some View {
        let workItems = store.classifications.filter {
            $0.classification == .work && ($0.isSystemToken || $0.stableTokenID.hasPrefix("token.fc."))
        }

        return VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text("FOCUS SCOPE")
                        .font(BrandTheme.telemetryFont(size: 11, weight: .bold))
                        .tracking(1.0)
                        .foregroundStyle(BrandTheme.workGreen)
                }

                Text("Select Work Apps")
                    .font(BrandTheme.displayFont(size: 26, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)

                Text("Choose installed apps, categories, or websites on your iPhone that count toward focused work.")
                    .font(BrandTheme.captionFont(size: 14, weight: .regular))
                    .foregroundStyle(BrandTheme.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 6)

            #if canImport(FamilyControls) && os(iOS)
            Button {
                HapticManager.mediumImpact()
                showWorkPicker = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "plus.app.fill")
                        .font(.system(size: 16, weight: .bold))
                    Text(workItems.isEmpty ? "CHOOSE WORK APPS & SITES" : "EDIT WORK APPS (\(workItems.count))")
                        .font(BrandTheme.displayFont(size: 14, weight: .bold))
                        .tracking(0.4)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .foregroundStyle(Color.black)
                .background(Capsule().fill(BrandTheme.workGreen))
            }
            .buttonStyle(PressStyle())
            .familyActivityPicker(isPresented: $showWorkPicker, selection: $screenTimeService.workSelection)
            .onChange(of: screenTimeService.workSelection) { _, _ in
                screenTimeService.saveSelectionsAndSyncTokens(into: store)
            }
            #endif

            if workItems.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "briefcase.fill")
                        .font(.system(size: 32))
                        .foregroundStyle(BrandTheme.workGreen.opacity(0.6))

                    Text("No Work apps selected yet")
                        .font(BrandTheme.displayFont(size: 15, weight: .semibold))
                        .foregroundStyle(BrandTheme.textPrimary)

                    Text("Tap the green button above to open Apple’s Screen Time picker and choose your actual focus apps.")
                        .font(BrandTheme.captionFont(size: 12, weight: .regular))
                        .foregroundStyle(BrandTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 36)
                .padding(.horizontal, 16)
                .telemetryCard(padding: 16, cornerRadius: 18)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 8) {
                        ForEach(workItems) { item in
                            selectedTokenRow(item: item, color: BrandTheme.workGreen, tag: "WORK")
                        }
                    }
                    .padding(.bottom, 12)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, BrandTheme.screenGutter)
    }

    // MARK: - Step 5: Pick Real Relax Apps & Websites (Opal / One Sec / ScreenZen Pattern)
    private var step5SelectRelaxApps: some View {
        let relaxItems = store.classifications.filter {
            $0.classification == .relax && ($0.isSystemToken || $0.stableTokenID.hasPrefix("token.fc."))
        }

        return VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text("DOWNTIME SCOPE")
                        .font(BrandTheme.telemetryFont(size: 11, weight: .bold))
                        .tracking(1.0)
                        .foregroundStyle(BrandTheme.alertRed)
                }

                Text("Select Relax Apps")
                    .font(BrandTheme.displayFont(size: 26, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)

                Text("Choose social feeds, streaming, games, or sites that count toward Relax time in your daily ratio.")
                    .font(BrandTheme.captionFont(size: 14, weight: .regular))
                    .foregroundStyle(BrandTheme.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 6)

            #if canImport(FamilyControls) && os(iOS)
            Button {
                HapticManager.mediumImpact()
                showRelaxPicker = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "plus.app.fill")
                        .font(.system(size: 16, weight: .bold))
                    Text(relaxItems.isEmpty ? "CHOOSE RELAX APPS & SITES" : "EDIT RELAX APPS (\(relaxItems.count))")
                        .font(BrandTheme.displayFont(size: 14, weight: .bold))
                        .tracking(0.4)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .foregroundStyle(Color.white)
                .background(Capsule().fill(BrandTheme.alertRed))
            }
            .buttonStyle(PressStyle())
            .familyActivityPicker(isPresented: $showRelaxPicker, selection: $screenTimeService.relaxSelection)
            .onChange(of: screenTimeService.relaxSelection) { _, _ in
                screenTimeService.saveSelectionsAndSyncTokens(into: store)
            }
            #endif

            if relaxItems.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "cup.and.saucer.fill")
                        .font(.system(size: 32))
                        .foregroundStyle(BrandTheme.alertRed.opacity(0.6))

                    Text("No Relax apps selected yet")
                        .font(BrandTheme.displayFont(size: 15, weight: .semibold))
                        .foregroundStyle(BrandTheme.textPrimary)

                    Text("Tap the red button above to pick the leisure apps and websites you want included in your Relax balance.")
                        .font(BrandTheme.captionFont(size: 12, weight: .regular))
                        .foregroundStyle(BrandTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 36)
                .padding(.horizontal, 16)
                .telemetryCard(padding: 16, cornerRadius: 18)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 8) {
                        ForEach(relaxItems) { item in
                            selectedTokenRow(item: item, color: BrandTheme.alertRed, tag: "RELAX")
                        }
                    }
                    .padding(.bottom, 12)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, BrandTheme.screenGutter)
    }

    private func selectedTokenRow(item: AppClassification, color: Color, tag: String) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                SystemTokenRowLabel(
                    tokenID: item.stableTokenID,
                    fallbackName: item.displayName,
                    fallbackSymbol: item.symbolName,
                    tintColor: color
                )

                HStack(spacing: 5) {
                    HStack(spacing: 3) {
                        Image(systemName: item.deviceIcon)
                            .font(.system(size: 8, weight: .semibold))
                        Text(item.deviceBadge.uppercased())
                            .font(BrandTheme.telemetryFont(size: 9, weight: .bold))
                    }
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(Capsule().fill(BrandTheme.raisedSurface))
                    .foregroundStyle(BrandTheme.textSecondary)

                    Text(tag)
                        .font(BrandTheme.telemetryFont(size: 9, weight: .bold))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(color.opacity(0.18)))
                        .foregroundStyle(color)
                }
            }

            Spacer()

            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(color)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(BrandTheme.surfaceGraphite)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(color.opacity(0.35), lineWidth: 0.8)
        )
    }

    private func onboardingGuaranteeRow(icon: String, title: String, subtitle: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(BrandTheme.accentBlue)
                .frame(width: 22)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(BrandTheme.displayFont(size: 13, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)

                Text(subtitle)
                    .font(BrandTheme.captionFont(size: 11, weight: .regular))
                    .foregroundStyle(BrandTheme.textSecondary)
            }

            Spacer()
        }
    }

    // MARK: - Step 6: Daily Target Ratio (Alarm-Clock Scroll-Through)
    private var step6TargetRatio: some View {
        VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Target Balance")
                    .font(BrandTheme.displayFont(size: 26, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)

                Text("Scroll the clock drum wheels to set your daily rhythm.")
                    .font(BrandTheme.captionFont(size: 14, weight: .regular))
                    .foregroundStyle(BrandTheme.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)

            // Computed Hero Ratio Card
            VStack(spacing: 8) {
                Text(formattedTargetRatio)
                    .font(BrandTheme.roundedMetricFont(size: 52, weight: .bold))
                    .foregroundStyle(BrandTheme.accentBlue)
                    .contentTransition(.numericText())

                Text("\(targetWorkHours)h \(String(format: "%02dm", targetWorkMinutes)) Work per \(targetRelaxHours)h \(String(format: "%02dm", targetRelaxMinutes)) Relax")
                    .font(BrandTheme.telemetryFont(size: 12, weight: .bold))
                    .foregroundStyle(BrandTheme.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .telemetryCard(padding: 12, cornerRadius: 18)

            // Alarm-Clock Style Wheel Pickers for Work & Relax
            VStack(spacing: 12) {
                // Work Target Header & Wheels
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("TARGET WORK DURATION")
                            .font(BrandTheme.secondaryFont(size: 11, weight: .bold))
                            .tracking(0.8)
                            .foregroundStyle(BrandTheme.workGreen)
                        Spacer()
                        Text("\(targetWorkHours)h \(String(format: "%02dm", targetWorkMinutes))")
                            .font(BrandTheme.roundedMetricFont(size: 14, weight: .bold))
                            .foregroundStyle(BrandTheme.textPrimary)
                    }

                    HStack(spacing: 8) {
                        Picker("Hours", selection: $targetWorkHours) {
                            ForEach(1...12, id: \.self) { h in
                                Text("\(h)h")
                                    .font(BrandTheme.roundedMetricFont(size: 18, weight: .bold))
                                    .foregroundStyle(BrandTheme.textPrimary)
                                    .tag(h)
                            }
                        }
                        .pickerStyle(.wheel)
                        .frame(maxWidth: .infinity)
                        .frame(height: 90)
                        .clipped()
                        .onChange(of: targetWorkHours) { _, _ in HapticManager.rigidTick() }

                        Picker("Minutes", selection: $targetWorkMinutes) {
                            ForEach(Array(stride(from: 0, through: 55, by: 5)), id: \.self) { m in
                                Text(String(format: "%02dm", m))
                                    .font(BrandTheme.roundedMetricFont(size: 18, weight: .bold))
                                    .foregroundStyle(BrandTheme.textPrimary)
                                    .tag(m)
                            }
                        }
                        .pickerStyle(.wheel)
                        .frame(maxWidth: .infinity)
                        .frame(height: 90)
                        .clipped()
                        .onChange(of: targetWorkMinutes) { _, _ in HapticManager.rigidTick() }
                    }
                }
                .telemetryCard(padding: 12, cornerRadius: 16)

                // Relax Target Header & Wheels
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("TARGET RELAX DURATION")
                            .font(BrandTheme.secondaryFont(size: 11, weight: .bold))
                            .tracking(0.8)
                            .foregroundStyle(BrandTheme.alertRed)
                        Spacer()
                        Text("\(targetRelaxHours)h \(String(format: "%02dm", targetRelaxMinutes))")
                            .font(BrandTheme.roundedMetricFont(size: 14, weight: .bold))
                            .foregroundStyle(BrandTheme.textPrimary)
                    }

                    HStack(spacing: 8) {
                        Picker("Hours", selection: $targetRelaxHours) {
                            ForEach(0...6, id: \.self) { h in
                                Text("\(h)h")
                                    .font(BrandTheme.roundedMetricFont(size: 18, weight: .bold))
                                    .foregroundStyle(BrandTheme.textPrimary)
                                    .tag(h)
                            }
                        }
                        .pickerStyle(.wheel)
                        .frame(maxWidth: .infinity)
                        .frame(height: 90)
                        .clipped()
                        .onChange(of: targetRelaxHours) { _, _ in HapticManager.rigidTick() }

                        Picker("Minutes", selection: $targetRelaxMinutes) {
                            ForEach(Array(stride(from: 0, through: 55, by: 5)), id: \.self) { m in
                                Text(String(format: "%02dm", m))
                                    .font(BrandTheme.roundedMetricFont(size: 18, weight: .bold))
                                    .foregroundStyle(BrandTheme.textPrimary)
                                    .tag(m)
                            }
                        }
                        .pickerStyle(.wheel)
                        .frame(maxWidth: .infinity)
                        .frame(height: 90)
                        .clipped()
                        .onChange(of: targetRelaxMinutes) { _, _ in HapticManager.rigidTick() }
                    }
                }
                .telemetryCard(padding: 12, cornerRadius: 16)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, BrandTheme.screenGutter)
    }

    // MARK: - Step 7: Liquid Glass Widget & Launch
    private var step7WidgetPreview: some View {
        VStack(spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Liquid Glass Widgets")
                    .font(BrandTheme.displayFont(size: 26, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)

                Text("Your daily equilibrium on your Home Screen.")
                    .font(BrandTheme.captionFont(size: 14, weight: .regular))
                    .foregroundStyle(BrandTheme.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 6)

            // Multi-size Live Widget Preview
            let activeSnapshot = WidgetSnapshot.sample
            ZStack {
                switch selectedWidgetSize {
                case .small:
                    WorkRelaxSmallWidgetView(snapshot: activeSnapshot)
                        .frame(width: 164, height: 164)
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .shadow(color: Color.black.opacity(0.4), radius: 16, x: 0, y: 6)
                        .transition(.scale(scale: 0.92).combined(with: .opacity))
                case .medium:
                    WorkRelaxMediumWidgetView(snapshot: activeSnapshot)
                        .frame(width: 320, height: 160)
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .shadow(color: Color.black.opacity(0.4), radius: 16, x: 0, y: 6)
                        .transition(.scale(scale: 0.92).combined(with: .opacity))
                case .large:
                    WorkRelaxLargeWidgetView(snapshot: activeSnapshot)
                        .frame(width: 300, height: 300)
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .shadow(color: Color.black.opacity(0.4), radius: 16, x: 0, y: 6)
                        .transition(.scale(scale: 0.92).combined(with: .opacity))
                }
            }
            .frame(height: selectedWidgetSize == .large ? 310 : 175)
            .animation(.spring(response: 0.35, dampingFraction: 0.78), value: selectedWidgetSize)

            // Size Selector Pills
            HStack(spacing: 12) {
                ForEach(WidgetPreviewSheet.WidgetSize.allCases) { size in
                    let isSelected = (selectedWidgetSize == size)
                    Button {
                        HapticManager.selection()
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                            selectedWidgetSize = size
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: size.symbol)
                                .font(.system(size: 11, weight: .semibold))
                            Text(size.rawValue.uppercased())
                                .font(BrandTheme.telemetryFont(size: 11, weight: .bold))
                        }
                        .foregroundStyle(isSelected ? Color.white : BrandTheme.textSecondary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(
                            Capsule()
                                .fill(isSelected ? BrandTheme.accentBlue : BrandTheme.surfaceGraphite)
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(isSelected ? Color.clear : BrandTheme.cardBorder, lineWidth: 0.8)
                        )
                    }
                    .buttonStyle(PressStyle())
                }
            }

            Spacer()
        }
        .padding(.horizontal, BrandTheme.screenGutter)
    }

    // MARK: - Bottom Controls
    private var bottomControls: some View {
        Button {
            HapticManager.mediumImpact()
            if step < totalSteps {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    step += 1
                }
            } else {
                HapticManager.success()
                let now = Date()

                // 1. Save target Work, Relax, and Ratio goals from Step 6 drum wheels
                let workMins = targetWorkHours * 60 + targetWorkMinutes
                let relaxMins = max(15, targetRelaxHours * 60 + targetRelaxMinutes)
                let baseRatio = computedTargetRatio ?? (Double(workMins) / Double(relaxMins))
                let minRatio = max(0.2, (baseRatio * 0.85 * 10).rounded() / 10)
                let maxRatio = (baseRatio * 1.15 * 10).rounded() / 10

                store.upsertGoal(Goal(
                    type: .dailyWorkTarget,
                    targetMinutes: workMins,
                    minRatio: minRatio,
                    maxRatio: maxRatio,
                    period: .daily,
                    effectiveFrom: now,
                    updatedAt: now
                ), now: now)

                store.upsertGoal(Goal(
                    type: .dailyRelaxCeiling,
                    targetMinutes: relaxMins,
                    minRatio: minRatio,
                    maxRatio: maxRatio,
                    period: .daily,
                    effectiveFrom: now,
                    updatedAt: now
                ), now: now)

                store.upsertGoal(Goal(
                    type: .workToRelaxRatioRange,
                    targetMinutes: workMins,
                    minRatio: minRatio,
                    maxRatio: maxRatio,
                    period: .daily,
                    effectiveFrom: now,
                    updatedAt: now
                ), now: now)

                // 2. Sync real Screen Time selections and start daily DeviceActivity monitoring
                store.preferences.activeDataSource = .liveScreenTime
                screenTimeService.saveSelectionsAndSyncTokens(into: store, now: now)
                screenTimeService.startDailyMonitoring()

                // 3. Enter Dashboard
                store.completeOnboarding(withDataSource: .liveScreenTime, now: now)
                onDismiss?()
            }
        } label: {
            Text(step == totalSteps ? "ENTER DASHBOARD" : "CONTINUE")
                .font(BrandTheme.displayFont(size: 15, weight: .bold))
                .tracking(0.5)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .foregroundStyle(Color.white)
                .background(Capsule().fill(BrandTheme.accentBlue))
        }
        .buttonStyle(PressStyle(scaleAmount: 0.96))
    }
}
