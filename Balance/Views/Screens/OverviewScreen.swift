import SwiftUI
#if canImport(UIKit) && os(iOS)
import UIKit
#endif
#if canImport(FamilyControls) && os(iOS)
import DeviceActivity
import _DeviceActivity_SwiftUI
#endif

public struct OverviewScreen: View {
    @EnvironmentObject private var store: AppDataStore
    @EnvironmentObject private var screenTimeService: ScreenTimeAuthorizationService
    @Environment(\.colorScheme) private var colorScheme

    public var onOpenAppClassification: () -> Void
    public var onOpenGoals: () -> Void
    public var onOpenManualAdjustments: () -> Void
    public var onOpenPermissionsInfo: () -> Void

    @State private var reportReloadToken: Int = 0
    @State private var isShowingFullReport: Bool = false
    @State private var editingAppItem: HostEditableAppItem? = nil

    public init(
        onOpenAppClassification: @escaping () -> Void,
        onOpenGoals: @escaping () -> Void,
        onOpenManualAdjustments: @escaping () -> Void,
        onOpenPermissionsInfo: @escaping () -> Void
    ) {
        self.onOpenAppClassification = onOpenAppClassification
        self.onOpenGoals = onOpenGoals
        self.onOpenManualAdjustments = onOpenManualAdjustments
        self.onOpenPermissionsInfo = onOpenPermissionsInfo
    }

    /// True when no floating tab bar covers the report sheet's bottom edge:
    /// the iPad docks its bar at the top. On iPhone the bar sits at the bottom,
    /// so the sheet keeps a clear strip for it, like the Trends sheet does.
    private var reportSheetIsFlushWithBottom: Bool {
        #if canImport(UIKit) && os(iOS)
        return UIDevice.current.userInterfaceIdiom == .pad
        #else
        return false
        #endif
    }

    private var isUsingLiveExtensionDashboard: Bool {
        #if canImport(FamilyControls) && os(iOS) && !targetEnvironment(simulator)
        return DeviceActivityReportAvailability.isEnabled &&
            screenTimeService.systemAuthorizationApproved &&
            store.preferences.activeDataSource == .liveScreenTime
        #else
        return false
        #endif
    }

    /// Launch argument for the simulator: the live layout with placeholders for
    /// the two reports, so the app-drawn dial can be dragged.
    private var isDebuggingDialOverlay: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("--debug-dial-overlay")
        #else
        return false
        #endif
    }

    private var dateBannerText: String {
        let cal = store.activeCalendar
        if cal.isDateInToday(store.overviewSelectedDate) {
            let formatter = DateFormatter()
            formatter.dateFormat = "MMM d"
            return "Today, \(formatter.string(from: store.overviewSelectedDate))"
        } else if cal.isDateInYesterday(store.overviewSelectedDate) {
            return "Yesterday"
        } else {
            let formatter = DateFormatter()
            formatter.dateFormat = "EEEE, MMM d"
            return formatter.string(from: store.overviewSelectedDate)
        }
    }

    private var dateSubtitleText: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d, yyyy"
        return "\(formatter.string(from: store.overviewSelectedDate)) · All Devices"
    }

    public var body: some View {
        Group {
            if isUsingLiveExtensionDashboard || isDebuggingDialOverlay {
                liveExtensionOverviewShell
            } else {
                localUnifiedOverviewBody
            }
        }
        .background(BrandTheme.canvasMidnight.ignoresSafeArea())
        .navigationDestination(isPresented: $isShowingFullReport) {
            FullScreenTimeReportView(
                sheetIsFlushWithBottom: reportSheetIsFlushWithBottom,
                onOpenAppClassification: onOpenAppClassification
            )
                .environmentObject(store)
                .environmentObject(screenTimeService)
                #if canImport(UIKit) && os(iOS)
                .background(InteractivePopGestureEnabler())
                #endif
        }
        .sheet(item: $editingAppItem) { item in
            HostAppNativeRoleSheet(item: item)
                .environmentObject(store)
                .environmentObject(screenTimeService)
        }
    }

    // MARK: - Physical Device Live Screen Time Shell (Native iOS 26 Top Bar Safe Area + Unified Extension ScrollView)
    private var liveExtensionOverviewShell: some View {
        GeometryReader { shell in
            VStack(spacing: 0) {
                pinnedDial
                    .frame(height: DialCardLayout.pinnedHeight(available: shell.size.height))

                liveReportList
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(BrandTheme.canvasMidnight.ignoresSafeArea())
        // The menu lives in a real bar above the report. Floating it over the report
        // covered report content, and the extension cannot tell the host to hide it.
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // The day lives in the bar so it drives both reports at once.
            ToolbarItem(placement: .principal) {
                liveDayStepper
            }
            ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("App Categories", action: onOpenAppClassification)
                        Button("Add Manual Adjustment", action: onOpenManualAdjustments)
                        Button("Manage Goals", action: onOpenGoals)
                        Button("Screen Time Info", action: onOpenPermissionsInfo)
                        Button("Refresh Screen Time") {
                            HapticManager.lightTick()
                            reportReloadToken += 1
                            screenTimeService.syncCurrentStatus(into: store)
                            screenTimeService.syncMonitorEvents(into: store)
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(BrandTheme.textPrimary)
                    }
                    .accessibilityLabel("Overview menu")
            }
        }
    }

    private var pinnedDial: some View {
        ZStack {
            if isDebuggingDialOverlay {
                DialDebugPlaceholder()
            } else {
                EmbeddableScreenTimeReportView(
                    selectedDate: store.overviewSelectedDate,
                    reloadToken: reportReloadToken,
                    isDialOnly: true
                )
            }
            HostDialSpinOverlay()
        }
    }

    @ViewBuilder
    private var liveReportList: some View {
        if isDebuggingDialOverlay {
            List(1..<30) { Text("Placeholder row \($0)") }
        } else {
            EmbeddableScreenTimeReportView(
                selectedDate: store.overviewSelectedDate,
                isFullScreen: false,
                reloadToken: reportReloadToken,
                sheetIsFlushWithBottom: reportSheetIsFlushWithBottom
            )
        }
    }

    private var liveDayStepper: some View {
        let cal = store.activeCalendar
        let today = cal.startOfDay(for: Date())
        let selected = cal.startOfDay(for: store.overviewSelectedDate)
        let oldest = cal.date(byAdding: .day, value: -6, to: today) ?? today
        return HStack(spacing: 4) {
            dayStepButton("chevron.left", label: "Previous Day", delta: -1, enabled: selected > oldest)
            Text(dateBannerText)
                .font(BrandTheme.displayFont(size: 17, weight: .bold))
                .foregroundStyle(BrandTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            dayStepButton("chevron.right", label: "Next Day", delta: 1, enabled: selected < today)
        }
    }

    private func dayStepButton(_ symbol: String, label: String, delta: Int, enabled: Bool) -> some View {
        Button {
            store.overviewStepDate(byDays: delta)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(enabled ? BrandTheme.textPrimary : BrandTheme.textSecondary.opacity(0.35))
                .frame(width: 34, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    // MARK: - Simulator / Sample / Manual Unified Overview Body
    private var localUnifiedOverviewBody: some View {
        let report = store.overviewReport()

        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: BrandTheme.spacingLG) {
                DailyRatioDialCard(report: report)

                dateSectionRow

                activityRhythmCard(report: report)

                localScreenTimeReportSection(report: report)
            }
            .padding(.horizontal, BrandTheme.screenGutter)
            .padding(.top, 10)
        }
        .contentMargins(.bottom, BrandTheme.tabBarContentInset, for: .scrollContent)
        .background(BrandTheme.canvasMidnight.ignoresSafeArea())
        .navigationTitle("Overview")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("App Categories", action: onOpenAppClassification)
                    Button("Screen Time Info", action: onOpenPermissionsInfo)
                    Button("Add Manual Adjustment", action: onOpenManualAdjustments)
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(BrandTheme.textPrimary)
                }
                .accessibilityLabel("Overview menu")
            }
        }
        .refreshable {
            HapticManager.lightTick()
            reportReloadToken += 1
            screenTimeService.syncCurrentStatus(into: store)
            screenTimeService.syncMonitorEvents(into: store)
            await store.refreshActivityData()
        }
    }

    private var dateChevronPill: some View {
        let isToday = store.activeCalendar.isDateInToday(store.overviewSelectedDate)
        return HStack(spacing: 2) {
            Button {
                store.overviewStepDate(byDays: -1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)
                    .frame(width: 34, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle(scaleAmount: 0.88))
            .accessibilityLabel("Previous Day")

            Button {
                store.overviewStepDate(byDays: 1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(!isToday ? BrandTheme.textPrimary : BrandTheme.textSecondary.opacity(0.35))
                    .frame(width: 34, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle(scaleAmount: 0.88))
            .disabled(isToday)
            .accessibilityLabel("Next Day")
        }
        .padding(3)
        .background(Capsule().fill(BrandTheme.raisedSurface))
        .overlay(Capsule().strokeBorder(BrandTheme.cardBorder, lineWidth: 0.5))
    }
}

// MARK: - Live Dial Spin Preview

/// Lies exactly over the report's dial card. Only the ring takes touches. While a
/// finger spins it, it covers the report's ring with a preview read from the finger
/// position; it never knows the true ratio.
private struct HostDialSpinOverlay: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var isTouching = false
    @State private var spin: DialSpin? = nil

    var body: some View {
        GeometryReader { geo in
            let layout = DialCardLayout(size: geo.size)
            ZStack {
                if let spin {
                    preview(degrees: spin.degrees, layout: layout)
                        .position(layout.ringCenter)
                        .allowsHitTesting(false)
                        .transition(.asymmetric(insertion: .identity, removal: .opacity))
                }

                Color.clear
                    .frame(width: layout.trackDiameter, height: layout.trackDiameter)
                    .contentShape(DialRingShape())
                    .gesture(spinGesture(layout: layout))
                    .position(layout.ringCenter)
            }
            .coordinateSpace(name: "hostDial")
        }
        // VoiceOver reads the true value from the report underneath.
        .accessibilityHidden(true)
        // A cancelled drag never reaches `onEnded`.
        .onChange(of: isTouching) { _, touching in
            if !touching { endSpin() }
        }
    }

    private func endSpin() {
        guard spin != nil else { return }
        HapticManager.dial(.release)
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) {
            spin = nil
        }
    }

    private func spinGesture(layout: DialCardLayout) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("hostDial"))
            .updating($isTouching) { _, touching, _ in touching = true }
            .onChanged { value in
                let finger = DialMapping.fingerDegrees(value.location, center: layout.ringCenter)
                guard var next = spin else {
                    spin = DialSpin(fingerDegrees: finger)
                    HapticManager.dial(.grab)
                    return
                }
                let old = next.degrees
                next.move(toFingerDegrees: finger)
                if let kind = DialHaptics.event(from: old, to: next.degrees) {
                    HapticManager.dial(kind)
                }
                spin = next
            }
            .onEnded { _ in endSpin() }
    }

    private func preview(degrees: Double, layout: DialCardLayout) -> some View {
        ZStack {
            Circle()
                .fill(BrandTheme.surfaceGraphite)
                .frame(width: layout.coverDiameter, height: layout.coverDiameter)
            DialFace(
                degrees: degrees,
                ratioText: DialMapping.ratioText(degrees: degrees),
                badgeText: degrees >= 0 ? "WORK DOMINANT (+)" : "RELAX DOMINANT (−)",
                badgeColor: degrees >= 0 ? BrandTheme.workGreen : BrandTheme.alertRed,
                layout: layout,
                style: .host(scale: layout.scale)
            )
        }
    }
}

private extension DialFaceStyle {
    static func host(scale: CGFloat) -> DialFaceStyle {
        DialFaceStyle(
            ratioFont: BrandTheme.roundedMetricFont(size: 44 * scale, weight: .heavy),
            badgeFont: BrandTheme.displayFont(size: max(9, 10 * scale), weight: .bold),
            textPrimary: BrandTheme.textPrimary,
            divider: BrandTheme.divider,
            work: BrandTheme.workGreen,
            relax: BrandTheme.alertRed
        )
    }
}

/// Stands in for the report's card under `--debug-dial-overlay`.
private struct DialDebugPlaceholder: View {
    var body: some View {
        GeometryReader { geo in
            let layout = DialCardLayout(size: geo.size)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(BrandTheme.surfaceGraphite)
                    .frame(width: layout.card.width, height: layout.card.height)
                    .offset(x: layout.card.minX, y: layout.card.minY)
                DialFace(
                    degrees: 72,
                    ratioText: DialMapping.ratioText(degrees: 72),
                    badgeText: "PLACEHOLDER",
                    badgeColor: BrandTheme.textSecondary,
                    layout: layout,
                    style: .host(scale: layout.scale)
                )
                .position(layout.ringCenter)
            }
        }
    }
}

// MARK: - Isolated 120Hz Interactive Dial Card

private struct DailyRatioDialCard: View {
    @Environment(\.colorScheme) private var colorScheme
    let report: PeriodReportSummary

    @State private var isScrubbing: Bool = false
    @State private var scrubAngleDegrees: Double = 0.0
    @State private var lastTouchAngle: Double? = nil

    private func naturalReportDegrees() -> Double {
        let work = report.totalWorkMinutes
        let relax = report.totalRelaxMinutes
        let total = work + relax
        guard total > 0 else { return 0.0 }

        if work >= relax {
            let ratio = Double(work) / Double(max(1, relax))
            return min(330.0, max(0.0, (ratio - 1.0) * 80.0))
        } else {
            let decimalRatio = Double(work) / Double(max(1, relax))
            return -min(300.0, max(0.0, (1.0 - decimalRatio) * 300.0))
        }
    }

    private var currentAngleDegrees: Double {
        isScrubbing ? scrubAngleDegrees : naturalReportDegrees()
    }

    private var isWorkDominant: Bool {
        currentAngleDegrees >= 0
    }

    /// True when the day has work or relax time. A ratio needs data to exist.
    private var hasAnyActivity: Bool {
        report.totalWorkMinutes + report.totalRelaxMinutes > 0
    }

    private var ratioDisplayString: String {
        if isScrubbing {
            let angle = scrubAngleDegrees
            if angle >= 0 {
                let simRatio = 1.0 + (angle / 80.0)
                return String(format: "%.1f : 1", simRatio)
            } else {
                let absDeg = abs(angle)
                let decimalRatio = max(0.0, 1.0 - (absDeg / 300.0))
                if decimalRatio < 0.05 {
                    return "< 0.1 : 1"
                }
                return String(format: "%.1f : 1", decimalRatio)
            }
        }
        return report.ratioDisplay
    }

    private var statusBadge: (text: String, color: Color) {
        // No data must never read as a 1:1 day. Say what is missing instead.
        if !hasAnyActivity {
            return ("NO ACTIVITY YET", BrandTheme.textSecondary)
        }
        if report.totalRelaxMinutes <= 0 {
            return ("NO RELAX TIME YET", BrandTheme.textSecondary)
        }
        if report.totalWorkMinutes <= 0 {
            return ("NO WORK TIME YET", BrandTheme.textSecondary)
        }

        let angle = currentAngleDegrees
        let isWork = angle >= 0
        let absDeg = abs(angle)
        let color = isWork ? BrandTheme.workGreen : BrandTheme.alertRed

        if isScrubbing {
            return (isWork ? "WORK DOMINANT (+)" : "RELAX DOMINANT (−)", color)
        }
        if absDeg < 2.0 {
            return ("EVEN SPLIT", BrandTheme.textPrimary.opacity(0.8))
        }
        return (isWork ? "WORK LEADS" : "RELAX LEADS", color)
    }

    private var simulatedDurations: (work: Int, relax: Int) {
        if isScrubbing {
            let baseTotal = max(60, report.totalWorkMinutes + report.totalRelaxMinutes)
            let angle = scrubAngleDegrees
            let r: Double
            if angle >= 0 {
                r = 1.0 + (angle / 80.0)
            } else {
                let absDeg = abs(angle)
                r = max(0.05, 1.0 - (absDeg / 300.0))
            }
            let workFrac = r / (r + 1.0)
            let relaxFrac = 1.0 / (r + 1.0)
            return (
                Int((Double(baseTotal) * workFrac).rounded()),
                Int((Double(baseTotal) * relaxFrac).rounded())
            )
        }
        return (report.totalWorkMinutes, report.totalRelaxMinutes)
    }

    private func pipTouchAngle(_ point: CGPoint, in center: CGPoint) -> Double {
        atan2(point.y - center.y, point.x - center.x) * 180.0 / Double.pi
    }

    private var dialTitle: some View {
        Text("Daily Ratio")
            .font(BrandTheme.captionFont(size: 14, weight: .medium))
            .foregroundStyle(BrandTheme.textSecondary)
            .lineLimit(1)
    }

    private var dialStatePill: some View {
        let hasActivity = hasAnyActivity
        let isWorkLead = report.totalWorkMinutes >= report.totalRelaxMinutes
        return HStack(spacing: 4) {
            Image(systemName: hasActivity ? (isWorkLead ? "arrow.up.right" : "arrow.down.right") : "clock")
                .font(.system(size: 11, weight: .bold))
            Text(hasActivity ? "Active Today" : "Awaiting Activity")
                .font(BrandTheme.captionFont(size: 13, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundStyle(hasActivity
                         ? (isWorkLead ? BrandTheme.workGreen : BrandTheme.alertRed)
                         : BrandTheme.textSecondary)
        .fixedSize()
    }

    var body: some View {
        let currentDeg = currentAngleDegrees
        let absDeg = abs(currentDeg)
        let isWork = currentDeg >= 0
        let activeColor = isWork ? BrandTheme.workGreen : BrandTheme.alertRed
        let sweepFrac = min(0.95, max(0.015, absDeg / 360.0))
        let badge = statusBadge
        let durations = simulatedDurations

        VStack(alignment: .leading, spacing: 16) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    dialTitle
                    Spacer(minLength: 8)
                    dialStatePill
                }
                VStack(alignment: .leading, spacing: 6) {
                    dialTitle
                    dialStatePill
                }
            }

            GeometryReader { geo in
                let dialCenter = CGPoint(x: geo.size.width / 2.0, y: geo.size.height / 2.0)
                // The ring shrinks with the card, so large text pushes the ring
                // smaller instead of spilling out of the card.
                let ringDiameter = min(196.0, max(140.0, geo.size.width - 4))
                let trackDiameter = ringDiameter - 24
                let radius = trackDiameter / 2.0

                ZStack {
                    Circle()
                        .stroke(
                            BrandTheme.divider,
                            style: StrokeStyle(lineWidth: 5, dash: [2, 6])
                        )
                        .frame(width: ringDiameter, height: ringDiameter)

                    Capsule()
                        .fill(BrandTheme.textPrimary.opacity(0.45))
                        .frame(width: 3, height: 9)
                        .offset(y: -(ringDiameter / 2.0))

                    Circle()
                        .stroke(
                            colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.07),
                            style: StrokeStyle(lineWidth: 12, lineCap: .round)
                        )
                        .frame(width: trackDiameter, height: trackDiameter)

                    if absDeg > 1.0 {
                        if isWork {
                            Circle()
                                .trim(from: 0, to: CGFloat(sweepFrac))
                                .stroke(
                                    BrandTheme.workGreen,
                                    style: StrokeStyle(lineWidth: 12, lineCap: .round)
                                )
                                .rotationEffect(.degrees(-90))
                                .frame(width: trackDiameter, height: trackDiameter)
                        } else {
                            Circle()
                                .trim(from: 0, to: CGFloat(sweepFrac))
                                .stroke(
                                    BrandTheme.alertRed,
                                    style: StrokeStyle(lineWidth: 12, lineCap: .round)
                                )
                                .rotationEffect(.degrees(-90))
                                .scaleEffect(x: -1, y: 1)
                                .frame(width: trackDiameter, height: trackDiameter)
                        }
                    }

                    if hasAnyActivity {
                    let scrubGesture = DragGesture(minimumDistance: 0, coordinateSpace: .named("ratioDial"))
                        .onChanged { val in
                            let touch = pipTouchAngle(val.location, in: dialCenter)
                            if !isScrubbing {
                                isScrubbing = true
                                scrubAngleDegrees = naturalReportDegrees()
                                lastTouchAngle = touch
                                HapticManager.dial(.grab)
                                return
                            }
                            guard let last = lastTouchAngle else {
                                lastTouchAngle = touch
                                return
                            }
                            var delta = touch - last
                            if delta > 180 { delta -= 360 } else if delta < -180 { delta += 360 }
                            lastTouchAngle = touch

                            let newAngle = min(DialHaptics.maxDegrees, max(DialHaptics.minDegrees, scrubAngleDegrees + delta))
                            if let kind = DialHaptics.event(from: scrubAngleDegrees, to: newAngle) {
                                HapticManager.dial(kind)
                            }
                            scrubAngleDegrees = newAngle
                        }
                        .onEnded { _ in
                            guard isScrubbing else { return }
                            HapticManager.dial(.release)
                            lastTouchAngle = nil
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
                                scrubAngleDegrees = naturalReportDegrees()
                                isScrubbing = false
                            }
                        }

                    Circle()
                        .stroke(Color.white.opacity(0.001), lineWidth: 44)
                        .frame(width: trackDiameter, height: trackDiameter)
                        .contentShape(Circle().stroke(lineWidth: 44))
                        .highPriorityGesture(scrubGesture)

                    let pipAngleDeg = isWork ? (-90.0 + currentDeg) : (-90.0 - absDeg)
                    let rad = pipAngleDeg * .pi / 180.0
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.001))
                            .frame(width: 56, height: 56)
                        Circle()
                            .fill(Color.white)
                            .overlay(Circle().strokeBorder(activeColor, lineWidth: 2))
                            .frame(width: 16, height: 16)
                    }
                    .contentShape(Circle())
                    .offset(x: radius * CGFloat(cos(rad)), y: radius * CGFloat(sin(rad)))
                    .highPriorityGesture(scrubGesture)
                    .accessibilityElement()
                    .accessibilityLabel("Ratio handle. Drag around the ring to preview the ratio")
                    .accessibilityValue(ratioDisplayString)
                    }

                    VStack(spacing: 4) {
                        Text(ratioDisplayString)
                            .font(BrandTheme.roundedMetricFont(size: 44, weight: .heavy))
                            .foregroundStyle(BrandTheme.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.4)
                            .frame(maxWidth: trackDiameter - 40)

                        Text(badge.text)
                            .font(BrandTheme.displayFont(size: 10, weight: .bold))
                            .tracking(1.0)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.7)
                            .foregroundStyle(badge.color)
                            .frame(maxWidth: trackDiameter - 40)
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .coordinateSpace(name: "ratioDial")
            }
            .frame(maxWidth: .infinity)
            .frame(height: 204)

            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Work Time")
                        .font(BrandTheme.captionFont(size: 12, weight: .medium))
                        .foregroundStyle(BrandTheme.textSecondary)
                    Text(DurationFormatting.shortHoursMinutes(minutes: durations.work))
                        .font(BrandTheme.roundedMetricFont(size: 17, weight: .bold))
                        .foregroundStyle(isWorkDominant ? BrandTheme.workGreen : BrandTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 3) {
                    Text("Relax Time")
                        .font(BrandTheme.captionFont(size: 12, weight: .medium))
                        .foregroundStyle(BrandTheme.textSecondary)
                    Text(DurationFormatting.shortHoursMinutes(minutes: durations.relax))
                        .font(BrandTheme.roundedMetricFont(size: 17, weight: .bold))
                        .foregroundStyle(!isWorkDominant ? BrandTheme.alertRed : BrandTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .padding(.top, 4)
            .overlay(alignment: .top) {
                Rectangle().fill(BrandTheme.divider).frame(height: 0.5)
            }
        }
        .telemetryCard(padding: 20, cornerRadius: 26)
    }
}

private extension OverviewScreen {

    private var dateSectionRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center) {
                dateTextBlock
                Spacer(minLength: 12)
                dateChevronPill
            }
            VStack(alignment: .leading, spacing: 8) {
                dateTextBlock
                HStack {
                    Spacer(minLength: 0)
                    dateChevronPill
                }
            }
        }
        .padding(.horizontal, 2)
    }

    private var dateTextBlock: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(dateBannerText)
                .font(BrandTheme.displayFont(size: 22, weight: .bold))
                .foregroundStyle(BrandTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Text(dateSubtitleText)
                .font(BrandTheme.captionFont(size: 13, weight: .regular))
                .foregroundStyle(BrandTheme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    private func activityRhythmCard(report: PeriodReportSummary) -> some View {
        let totalMins = report.totalWorkMinutes + report.totalRelaxMinutes
        let targetInfo = targetRemainingText(report: report)

        return VStack(alignment: .leading, spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    activityRhythmLabel
                    Spacer(minLength: 8)
                    activityRhythmSource
                }
                VStack(alignment: .leading, spacing: 4) {
                    activityRhythmLabel
                    activityRhythmSource
                }
            }

            Text(DurationFormatting.shortHoursMinutes(minutes: totalMins))
                .font(BrandTheme.roundedMetricFont(size: 38, weight: .heavy))
                .foregroundStyle(BrandTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            activityDescriptionView(report: report)

            HourlyStackedRhythmChartView(
                points: report.seriesPoints,
                date: store.overviewSelectedDate,
                calendar: store.activeCalendar
            )
            .padding(.vertical, 4)

            HStack {
                telemetrySubMetricCell(
                    label: "Today",
                    value: DurationFormatting.shortHoursMinutes(minutes: totalMins),
                    color: BrandTheme.textPrimary
                )

                Spacer()

                telemetrySubMetricCell(
                    label: "Work",
                    value: DurationFormatting.shortHoursMinutes(minutes: report.totalWorkMinutes),
                    color: BrandTheme.workGreen
                )

                Spacer()

                telemetrySubMetricCell(
                    label: "Relax",
                    value: DurationFormatting.shortHoursMinutes(minutes: report.totalRelaxMinutes),
                    color: BrandTheme.alertRed
                )

                Spacer()

                telemetrySubMetricCell(
                    label: "Target Left",
                    value: targetInfo.text,
                    color: targetInfo.isMet ? BrandTheme.workGreen : BrandTheme.textSecondary
                )
            }
            .padding(.top, 6)
            .overlay(alignment: .top) {
                Rectangle().fill(BrandTheme.divider).frame(height: 0.5)
            }
        }
        .telemetryCard(padding: 20, cornerRadius: 26)
    }

    private var activityRhythmLabel: some View {
        HStack(spacing: 6) {
            Image(systemName: "arrow.down.right")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(BrandTheme.textSecondary)
            Text("Activity Rhythm")
                .font(BrandTheme.captionFont(size: 14, weight: .medium))
                .foregroundStyle(BrandTheme.textSecondary)
                .lineLimit(1)
        }
    }

    private var activityRhythmSource: some View {
        Text("All Devices · Hourly")
            .font(BrandTheme.captionFont(size: 13, weight: .regular))
            .foregroundStyle(BrandTheme.textSecondary)
            .lineLimit(1)
    }

    private func activityDescriptionView(report: PeriodReportSummary) -> some View {
        let work = report.totalWorkMinutes
        let relax = report.totalRelaxMinutes
        let baseline = report.baselineComparison

        let (headline, subline, color, iconName): (String, String?, Color, String) = {
            if work == 0 && relax == 0 {
                return ("No Screen Time recorded yet today", nil, BrandTheme.textSecondary, "moon.stars")
            } else if work >= relax {
                let lead = work - relax
                let leadStr = DurationFormatting.shortHoursMinutes(minutes: lead)
                let title = (work == relax)
                    ? "Balanced 1 : 1 focus & downtime flow"
                    : "+\(leadStr) more focus than relax today · \(report.ratioDisplay) balance"

                let sub: String?
                if baseline.isBaselineAvailable {
                    let sign = baseline.workDeltaMinutes >= 0 ? "+" : ""
                    sub = "\(sign)\(DurationFormatting.shortHoursMinutes(minutes: baseline.workDeltaMinutes)) vs. 30-day average focus"
                } else {
                    sub = report.ratioExplanation.isEmpty ? nil : report.ratioExplanation
                }
                return (title, sub, BrandTheme.workGreen, "arrow.up.right")
            } else {
                let lead = relax - work
                let leadStr = DurationFormatting.shortHoursMinutes(minutes: lead)
                let title = "+\(leadStr) more relax than work today · \(report.ratioDisplay) balance"

                let sub: String?
                if baseline.isBaselineAvailable {
                    let sign = baseline.relaxDeltaMinutes >= 0 ? "+" : ""
                    sub = "\(sign)\(DurationFormatting.shortHoursMinutes(minutes: baseline.relaxDeltaMinutes)) vs. 30-day average relax"
                } else {
                    sub = report.ratioExplanation.isEmpty ? nil : report.ratioExplanation
                }
                return (title, sub, BrandTheme.alertRed, "arrow.down.right")
            }
        }()

        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                Image(systemName: iconName)
                    .font(.system(size: 11, weight: .bold))
                Text(headline)
                    .font(BrandTheme.captionFont(size: 13, weight: .semibold))
            }
            .foregroundStyle(color)

            if let subline {
                Text(subline)
                    .font(BrandTheme.captionFont(size: 11, weight: .medium))
                    .foregroundStyle(BrandTheme.textSecondary)
            }
        }
    }

    private func targetRemainingText(report: PeriodReportSummary) -> (text: String, isMet: Bool) {
        if let workGoal = store.goals.first(where: { $0.isActive && $0.type == .dailyWorkTarget }) {
            let remaining = max(0, workGoal.targetMinutes - report.totalWorkMinutes)
            if remaining == 0 && report.totalWorkMinutes > 0 {
                return ("Target Met", true)
            } else {
                return (DurationFormatting.shortHoursMinutes(minutes: remaining), false)
            }
        }
        if let firstEval = report.goalEvaluations.first {
            switch firstEval.status {
            case .met:
                return ("Target Met", true)
            case .inProgress:
                let targetMins = firstEval.goal.targetMinutes
                let remaining = max(0, targetMins - report.totalWorkMinutes)
                return (DurationFormatting.shortHoursMinutes(minutes: remaining), false)
            case .exceededLimit, .outsideRange:
                return ("Off Track", false)
            case .awaitingActivity:
                return ("Pending", false)
            }
        }
        return ("--", false)
    }

    private func telemetrySubMetricCell(
        label: String,
        value: String,
        color: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(BrandTheme.captionFont(size: 11, weight: .medium))
                .foregroundStyle(BrandTheme.textSecondary)
            Text(value)
                .font(BrandTheme.roundedMetricFont(size: 15, weight: .bold))
                .foregroundStyle(color)
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 4)
    }

    // MARK: - Seamless Live Screen Time Report Section (Simulator / Sample / Local Mode)
    private func localScreenTimeReportSection(report: PeriodReportSummary) -> some View {
        let visibleApps = report.appSummaries.filter { item in
            item.durationSeconds > 0 &&
            item.classification != .excluded &&
            !item.stableTokenID.hasPrefix("token.monitor.") &&
            !item.stableTokenID.hasPrefix("token.multidevice.") &&
            !item.stableTokenID.hasPrefix("token.app.") &&
            !AppDataStore.legacyCategoryTokens.contains(item.stableTokenID) &&
            !AppDataStore.legacyCategoryNames.contains(item.displayName)
        }
        let previewRows = Array(visibleApps.prefix(5))
        let deviceBadges = Array(NSOrderedSet(array: visibleApps.map(\.deviceBadge)).compactMap { $0 as? String })

        let workMins = report.totalWorkMinutes
        let relaxMins = report.totalRelaxMinutes
        let otherMins = report.totalUnclassifiedMinutes
        let totalMins = max(1, workMins + relaxMins + otherMins)

        return VStack(alignment: .leading, spacing: 14) {
            Rectangle()
                .fill(BrandTheme.divider)
                .frame(height: 0.5)

            HStack(spacing: 8) {
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(BrandTheme.workGreen)
                Text("Live Screen Time Report")
                    .font(BrandTheme.displayFont(size: 16, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)

                Spacer()

                Button {
                    HapticManager.selection()
                    isShowingFullReport = true
                } label: {
                    HStack(spacing: 4) {
                        Text("View All")
                            .font(BrandTheme.captionFont(size: 11, weight: .semibold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .bold))
                    }
                    .foregroundStyle(BrandTheme.accentBlue)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(BrandTheme.accentBlue.opacity(0.14)))
                }
                .buttonStyle(PressStyle(scaleAmount: 0.94))
            }

            // Unclipped WORK / RELAX / OTHER Totals Header
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    localDurationMetricColumn(
                        label: "WORK",
                        value: DurationFormatting.shortHoursMinutes(minutes: workMins),
                        color: BrandTheme.workGreen
                    )
                    localDurationMetricColumn(
                        label: "RELAX",
                        value: DurationFormatting.shortHoursMinutes(minutes: relaxMins),
                        color: BrandTheme.alertRed
                    )
                    localDurationMetricColumn(
                        label: "OTHER",
                        value: DurationFormatting.shortHoursMinutes(minutes: otherMins),
                        color: BrandTheme.textSecondary
                    )
                }
                .padding(.top, 2)
                .fixedSize(horizontal: false, vertical: true)

                GeometryReader { geo in
                    let width = geo.size.width
                    let wFrac = CGFloat(workMins) / CGFloat(totalMins)
                    let rFrac = CGFloat(relaxMins) / CGFloat(totalMins)
                    let oFrac = CGFloat(otherMins) / CGFloat(totalMins)
                    HStack(spacing: 2) {
                        if workMins > 0 {
                            Capsule().fill(BrandTheme.workGreen).frame(width: max(3, width * wFrac - 2))
                        }
                        if relaxMins > 0 {
                            Capsule().fill(BrandTheme.alertRed).frame(width: max(3, width * rFrac - 2))
                        }
                        if otherMins > 0 {
                            Capsule().fill(BrandTheme.textMuted).frame(width: max(3, width * oFrac))
                        }
                    }
                }
                .frame(height: 4)
                .background(Capsule().fill(BrandTheme.surfaceGraphite))
            }

            if !deviceBadges.isEmpty {
                HStack(spacing: 6) {
                    ForEach(Array(deviceBadges.prefix(4)), id: \.self) { dev in
                        Text(dev)
                            .font(BrandTheme.telemetryFont(size: 10, weight: .medium))
                            .foregroundStyle(BrandTheme.textSecondary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(BrandTheme.surfaceGraphite))
                    }
                }
            }

            Rectangle()
                .fill(BrandTheme.divider)
                .frame(height: 0.5)

            if previewRows.isEmpty {
                Text("No app or website usage recorded for this date yet.")
                    .font(BrandTheme.captionFont(size: 13, weight: .regular))
                    .foregroundStyle(BrandTheme.textSecondary)
                    .padding(.vertical, 6)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(previewRows.enumerated()), id: \.element.id) { idx, item in
                        let roleColor: Color = {
                            switch item.classification {
                            case .work: return BrandTheme.workGreen
                            case .relax: return BrandTheme.alertRed
                            case .unclassified, .excluded: return BrandTheme.textSecondary
                            }
                        }()

                        Button {
                            HapticManager.selection()
                            editingAppItem = HostEditableAppItem(
                                stableTokenID: item.stableTokenID,
                                displayName: item.displayName,
                                symbolName: item.symbolName,
                                deviceBadge: item.deviceBadge,
                                durationMinutes: item.durationMinutes,
                                currentClass: item.classification
                            )
                        } label: {
                            VStack(spacing: 0) {
                                HStack(spacing: 10) {
                                    SystemTokenRowLabel(
                                        tokenID: item.stableTokenID,
                                        fallbackName: item.displayName,
                                        fallbackSymbol: item.symbolName,
                                        tintColor: roleColor
                                    )

                                    Spacer()

                                    Image(systemName: item.deviceIcon)
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundStyle(BrandTheme.textSecondary)

                                    Text(item.classification.badgeShapeLabel)
                                        .font(BrandTheme.telemetryFont(size: 9, weight: .bold))
                                        .foregroundStyle(roleColor)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3)
                                        .background(roleColor.opacity(0.14), in: Capsule())

                                    Text(DurationFormatting.shortHoursMinutes(minutes: item.durationMinutes))
                                        .font(BrandTheme.roundedMetricFont(size: 15, weight: .bold))
                                        .foregroundStyle(BrandTheme.textPrimary)
                                        .frame(minWidth: 42, alignment: .trailing)
                                }
                                .padding(.vertical, 10)
                                .contentShape(Rectangle())

                                if idx < previewRows.count - 1 {
                                    Rectangle()
                                        .fill(BrandTheme.divider)
                                        .frame(height: 0.5)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.top, 4)
    }

    private func localDurationMetricColumn(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(BrandTheme.telemetryFont(size: 10, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(BrandTheme.textSecondary)
                .lineLimit(1)
            Text(value)
                .font(BrandTheme.roundedMetricFont(size: 22, weight: .bold))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Dedicated Full Screen Time Report Page ("View All")

public struct FullScreenTimeReportView: View {
    @EnvironmentObject private var store: AppDataStore
    @EnvironmentObject private var screenTimeService: ScreenTimeAuthorizationService
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    public var sheetIsFlushWithBottom: Bool
    public var onOpenAppClassification: () -> Void
    @State private var reloadToken: Int = 0
    @State private var selectedScope: String = "All"
    @State private var selectedDevice: String? = nil
    @State private var editingAppItem: HostEditableAppItem? = nil

    public init(sheetIsFlushWithBottom: Bool = false, onOpenAppClassification: @escaping () -> Void) {
        self.sheetIsFlushWithBottom = sheetIsFlushWithBottom
        self.onOpenAppClassification = onOpenAppClassification
    }

    private var isUsingLiveExtension: Bool {
        #if canImport(FamilyControls) && os(iOS) && !targetEnvironment(simulator)
        return DeviceActivityReportAvailability.isEnabled &&
            screenTimeService.systemAuthorizationApproved &&
            store.preferences.activeDataSource == .liveScreenTime
        #else
        return false
        #endif
    }

    private var formattedSelectedDate: String {
        let cal = store.activeCalendar
        if cal.isDateInToday(store.overviewSelectedDate) {
            return "Today"
        } else if cal.isDateInYesterday(store.overviewSelectedDate) {
            return "Yesterday"
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMM d"
        return formatter.string(from: store.overviewSelectedDate)
    }

    public var body: some View {
        Group {
            if isUsingLiveExtension {
                EmbeddableScreenTimeReportView(
                    selectedDate: store.overviewSelectedDate,
                    isFullScreen: true,
                    reloadToken: reloadToken,
                    sheetIsFlushWithBottom: sheetIsFlushWithBottom
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                localFullReportList
            }
        }
        .background(BrandTheme.canvasMidnight.ignoresSafeArea())
        .navigationTitle("All Screen Time")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Manage Apps") {
                    HapticManager.selection()
                    onOpenAppClassification()
                }
                .font(BrandTheme.captionFont(size: 13, weight: .semibold))
                .foregroundStyle(BrandTheme.accentBlue)
            }
        }
        .sheet(item: $editingAppItem) { item in
            HostAppNativeRoleSheet(item: item)
                .environmentObject(store)
                .environmentObject(screenTimeService)
        }
    }

    private var localFullReportList: some View {
        let report = store.overviewReport()
        let baseApps = report.appSummaries.filter { item in
            item.durationSeconds > 0 &&
            item.classification != .excluded &&
            !item.stableTokenID.hasPrefix("token.monitor.") &&
            !item.stableTokenID.hasPrefix("token.multidevice.") &&
            !item.stableTokenID.hasPrefix("token.app.") &&
            !AppDataStore.legacyCategoryTokens.contains(item.stableTokenID) &&
            !AppDataStore.legacyCategoryNames.contains(item.displayName)
        }
        let devices = Array(NSOrderedSet(array: baseApps.map(\.deviceBadge)).compactMap { $0 as? String })
        let deviceFiltered = selectedDevice == nil ? baseApps : baseApps.filter { $0.deviceBadge == selectedDevice }
        let filtered: [AppUsageItemSummary] = {
            switch selectedScope {
            case "Work": return deviceFiltered.filter { $0.classification == .work }
            case "Relax": return deviceFiltered.filter { $0.classification == .relax }
            case "Other": return deviceFiltered.filter { $0.classification == .unclassified }
            default: return deviceFiltered
            }
        }()

        return List {
            if !devices.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        filterPill(title: "All Devices", isSelected: selectedDevice == nil, tint: BrandTheme.accentBlue, darkText: false) {
                            selectedDevice = nil
                        }
                        ForEach(devices, id: \.self) { dev in
                            filterPill(title: dev, isSelected: selectedDevice == dev, tint: BrandTheme.accentBlue, darkText: false) {
                                selectedDevice = (selectedDevice == dev) ? nil : dev
                            }
                        }
                    }
                }
                .listRowInsets(EdgeInsets(top: 12, leading: BrandTheme.screenGutter, bottom: 4, trailing: BrandTheme.screenGutter))
                .listRowSeparator(.hidden)
                .listRowBackground(BrandTheme.canvasMidnight)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(["All", "Work", "Relax", "Other"], id: \.self) { scope in
                        let isSelected = (selectedScope == scope)
                        let tint: Color = switch scope {
                        case "Work": BrandTheme.workGreen
                        case "Relax": BrandTheme.alertRed
                        case "Other": BrandTheme.textSecondary
                        default: BrandTheme.accentBlue
                        }
                        filterPill(
                            title: scope,
                            isSelected: isSelected,
                            tint: tint,
                            darkText: scope == "Work" && colorScheme == .dark
                        ) {
                            selectedScope = scope
                        }
                    }
                }
            }
            .listRowInsets(EdgeInsets(top: 6, leading: BrandTheme.screenGutter, bottom: 10, trailing: BrandTheme.screenGutter))
            .listRowSeparator(.hidden)
            .listRowBackground(BrandTheme.canvasMidnight)

            if filtered.isEmpty {
                Text("No items recorded under \(selectedScope) for this date.")
                    .font(BrandTheme.captionFont(size: 13, weight: .regular))
                    .foregroundStyle(BrandTheme.textSecondary)
                    .listRowInsets(EdgeInsets(top: 14, leading: BrandTheme.screenGutter, bottom: 14, trailing: BrandTheme.screenGutter))
                    .listRowSeparator(.hidden)
                    .listRowBackground(BrandTheme.canvasMidnight)
            } else {
                ForEach(Array(filtered.enumerated()), id: \.element.id) { idx, item in
                    let roleColor: Color = switch item.classification {
                    case .work: BrandTheme.workGreen
                    case .relax: BrandTheme.alertRed
                    case .unclassified, .excluded: BrandTheme.textSecondary
                    }

                    Button {
                        HapticManager.selection()
                        editingAppItem = HostEditableAppItem(
                            stableTokenID: item.stableTokenID,
                            displayName: item.displayName,
                            symbolName: item.symbolName,
                            deviceBadge: item.deviceBadge,
                            durationMinutes: item.durationMinutes,
                            currentClass: item.classification
                        )
                    } label: {
                        VStack(spacing: 0) {
                            HStack(spacing: 10) {
                                SystemTokenRowLabel(
                                    tokenID: item.stableTokenID,
                                    fallbackName: item.displayName,
                                    fallbackSymbol: item.symbolName,
                                    tintColor: roleColor
                                )

                                Spacer()

                                Image(systemName: item.deviceIcon)
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(BrandTheme.textSecondary)

                                Text(item.classification.badgeShapeLabel)
                                    .font(BrandTheme.telemetryFont(size: 9, weight: .bold))
                                    .foregroundStyle(roleColor)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(roleColor.opacity(0.14), in: Capsule())

                                Text(DurationFormatting.shortHoursMinutes(minutes: item.durationMinutes))
                                    .font(BrandTheme.roundedMetricFont(size: 15, weight: .bold))
                                    .foregroundStyle(BrandTheme.textPrimary)
                                    .frame(minWidth: 42, alignment: .trailing)
                            }
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())

                            if idx < filtered.count - 1 {
                                Rectangle()
                                    .fill(BrandTheme.divider)
                                    .frame(height: 0.5)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets(top: 0, leading: BrandTheme.screenGutter, bottom: 0, trailing: BrandTheme.screenGutter))
                    .listRowSeparator(.hidden)
                    .listRowBackground(BrandTheme.canvasMidnight)
                }
            }

            Color.clear
                .frame(height: 96)
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .listRowBackground(BrandTheme.canvasMidnight)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    private func filterPill(title: String, isSelected: Bool, tint: Color, darkText: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(BrandTheme.captionFont(size: 12, weight: isSelected ? .bold : .medium))
                .foregroundStyle(isSelected ? (darkText ? Color.black : Color.white) : BrandTheme.textSecondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Capsule().fill(isSelected ? tint : BrandTheme.surfaceGraphite))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 24-Hour Stacked Rhythm Chart with Scrubbing Interaction

public struct HourlyStackedRhythmChartView: View {
    public var points: [ChartSeriesPoint]
    public var date: Date
    public var calendar: Calendar

    @State private var scrubbedHourIndex: Int? = nil

    public init(points: [ChartSeriesPoint] = [], date: Date = Date(), calendar: Calendar = Calendar.current) {
        self.points = points
        self.date = date
        self.calendar = calendar
    }

    private var hourly24Points: [ChartSeriesPoint] {
        if points.count >= 24 {
            return Array(points.prefix(24))
        } else if !points.isEmpty {
            return points
        } else {
            let start = calendar.startOfDay(for: date)
            return (0..<24).map { h in
                let s = calendar.date(byAdding: .hour, value: h, to: start) ?? start
                let e = calendar.date(byAdding: .hour, value: 1, to: s) ?? s
                return ChartSeriesPoint(
                    id: "empty-\(h)",
                    label: "\(h)",
                    detailedDateLabel: "\(h):00",
                    intervalStart: s,
                    intervalEnd: e,
                    workMinutes: 0,
                    relaxMinutes: 0,
                    unclassifiedMinutes: 0,
                    rawWorkSeconds: 0,
                    rawRelaxSeconds: 0,
                    manualWorkAdjustmentSeconds: 0,
                    manualRelaxAdjustmentSeconds: 0,
                    isPartialInterval: false
                )
            }
        }
    }

    public var body: some View {
        let displayPoints = hourly24Points
        let maxTracked = max(15, displayPoints.map(\.totalTrackedMinutes).max() ?? 60)

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                if let idx = scrubbedHourIndex, idx >= 0 && idx < displayPoints.count {
                    let pt = displayPoints[idx]
                    let hourStartStr = hourString(from: pt.intervalStart)
                    let hourEndStr = hourString(from: pt.intervalEnd)

                    HStack(spacing: 6) {
                        Text("\(hourStartStr) – \(hourEndStr)")
                            .font(BrandTheme.telemetryFont(size: 11, weight: .bold))
                            .foregroundStyle(BrandTheme.textPrimary)

                        if pt.totalTrackedMinutes > 0 {
                            Text("•")
                                .foregroundStyle(BrandTheme.textSecondary)

                            if pt.workMinutes > 0 {
                                Text("\(pt.workMinutes)m Work")
                                    .font(BrandTheme.captionFont(size: 11, weight: .semibold))
                                    .foregroundStyle(BrandTheme.workGreen)
                            }

                            if pt.relaxMinutes > 0 {
                                Text("\(pt.relaxMinutes)m Relax")
                                    .font(BrandTheme.captionFont(size: 11, weight: .semibold))
                                    .foregroundStyle(BrandTheme.alertRed)
                            }

                            if pt.workMinutes > 0 && pt.relaxMinutes > 0 {
                                Text("(\(pt.ratioFormatted))")
                                    .font(BrandTheme.telemetryFont(size: 10, weight: .bold))
                                    .foregroundStyle(BrandTheme.textSecondary)
                            }
                        } else {
                            Text("• No activity recorded")
                                .font(BrandTheme.captionFont(size: 11, weight: .regular))
                                .foregroundStyle(BrandTheme.textSecondary)
                        }
                    }
                } else {
                    HStack(spacing: 8) {
                        Text("HOURLY DISTRIBUTION")
                            .font(BrandTheme.telemetryFont(size: 10, weight: .bold))
                            .tracking(0.8)
                            .foregroundStyle(BrandTheme.textSecondary)

                        Spacer()

                        HStack(spacing: 4) {
                            Text("Work")
                                .font(BrandTheme.telemetryFont(size: 10, weight: .medium))
                                .foregroundStyle(BrandTheme.textSecondary)
                        }

                        HStack(spacing: 4) {
                            Text("Relax")
                                .font(BrandTheme.telemetryFont(size: 10, weight: .medium))
                                .foregroundStyle(BrandTheme.textSecondary)
                        }

                        Text("· Drag to scrub")
                            .font(BrandTheme.telemetryFont(size: 9, weight: .regular))
                            .foregroundStyle(BrandTheme.textSecondary.opacity(0.7))
                    }
                }
            }
            .frame(height: 18)

            GeometryReader { geo in
                let totalWidth = geo.size.width
                let count = max(1, displayPoints.count)
                let colSpacing: CGFloat = 2.5
                let totalSpacing = colSpacing * CGFloat(count - 1)
                let colWidth = max(4.0, (totalWidth - totalSpacing) / CGFloat(count))
                let maxHeight: CGFloat = geo.size.height

                HStack(alignment: .bottom, spacing: colSpacing) {
                    ForEach(0..<count, id: \.self) { i in
                        let pt = displayPoints[i]
                        let isScrubbed = (scrubbedHourIndex == i)
                        let totalMins = pt.workMinutes + pt.relaxMinutes

                        let barHeight: CGFloat = totalMins > 0
                            ? max(6.0, min(maxHeight, (CGFloat(totalMins) / CGFloat(maxTracked)) * maxHeight))
                            : 3.0

                        let workRatio = totalMins > 0 ? CGFloat(pt.workMinutes) / CGFloat(totalMins) : 0
                        let workHeight = barHeight * workRatio
                        let relaxHeight = barHeight - workHeight

                        VStack(spacing: 0) {
                            Spacer(minLength: 0)

                            if totalMins > 0 {
                                VStack(spacing: 1) {
                                    if relaxHeight > 0 {
                                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                                            .fill(BrandTheme.alertRed)
                                            .frame(height: max(2, relaxHeight))
                                    }
                                    if workHeight > 0 {
                                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                                            .fill(BrandTheme.workGreen)
                                            .frame(height: max(2, workHeight))
                                    }
                                }
                                .frame(width: colWidth, height: barHeight)
                                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                            } else {
                                RoundedRectangle(cornerRadius: 1, style: .continuous)
                                    .fill(BrandTheme.divider)
                                    .frame(width: colWidth, height: 2.5)
                            }
                        }
                        .frame(width: colWidth, height: maxHeight)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(isScrubbed ? BrandTheme.textPrimary.opacity(0.10) : (pt.isPartialInterval ? BrandTheme.accentBlue.opacity(0.12) : Color.clear))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .strokeBorder(isScrubbed ? BrandTheme.accentBlue : (pt.isPartialInterval ? BrandTheme.accentBlue.opacity(0.5) : Color.clear), lineWidth: 1)
                        )
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 14)
                        .onChanged { val in
                            guard abs(val.translation.width) >= abs(val.translation.height) else { return }
                            let fraction = max(0.0, min(1.0, val.location.x / max(1, totalWidth)))
                            let newIdx = min(count - 1, Int(fraction * CGFloat(count)))
                            if scrubbedHourIndex != newIdx {
                                HapticManager.selection()
                                scrubbedHourIndex = newIdx
                            }
                        }
                        .onEnded { _ in
                            withAnimation(.easeOut(duration: 0.25)) {
                                scrubbedHourIndex = nil
                            }
                        }
                )
            }
            .frame(height: 72)

            HStack {
                Text("12A")
                Spacer()
                Text("6A")
                Spacer()
                Text("12P")
                Spacer()
                Text("6P")
                Spacer()
                Text("11P")
            }
            .font(BrandTheme.telemetryFont(size: 9, weight: .bold))
            .foregroundStyle(BrandTheme.textSecondary)
            .padding(.horizontal, 2)
        }
    }

    private func hourString(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "h a"
        return formatter.string(from: date)
    }
}
