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

    public var body: some View {
        Group {
            if isUsingLiveExtensionDashboard {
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
    /// The report owns the only scroll view, with the title, dial and day stepper
    /// inside it: its view takes every touch, so the app cannot scroll around it.
    private var liveExtensionOverviewShell: some View {
        EmbeddableScreenTimeReportView(
            selectedDate: store.overviewSelectedDate,
            isFullScreen: false,
            reloadToken: reportReloadToken,
            sheetIsFlushWithBottom: reportSheetIsFlushWithBottom
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(BrandTheme.canvasMidnight.ignoresSafeArea())
        // The menu lives in a real bar above the report. Floating it over the report
        // covered report content, and the extension cannot tell the host to hide it.
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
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

    // MARK: - Simulator / Sample / Manual Unified Overview Body
    private var localUnifiedOverviewBody: some View {
        let report = store.overviewReport()

        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: BrandTheme.spacingLG) {
                ScreenTimeAccessNotice(onOpenPermissionsInfo: onOpenPermissionsInfo)

                VStack(spacing: BalanceDesign.spacingM) {
                    OverviewDialCard(
                        totals: DayTotals(
                            workMinutes: report.totalWorkMinutes,
                            relaxMinutes: report.totalRelaxMinutes
                        ),
                        deviceCount: Set(report.appSummaries.filter { $0.durationSeconds > 0 }.map(\.deviceBadge)).count,
                        haptic: HapticManager.dial
                    )

                    OverviewDayStepper(
                        title: OverviewDayStepper.title(for: store.overviewSelectedDate, calendar: store.activeCalendar),
                        canGoBack: true,
                        canGoForward: !store.activeCalendar.isDateInToday(store.overviewSelectedDate)
                    ) { store.overviewStepDate(byDays: $0) }
                    .padding(.horizontal, BalanceDesign.gutter)
                }
                // The dial card draws its own gutter.
                .padding(.horizontal, -BrandTheme.screenGutter)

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

}

private extension OverviewScreen {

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
                    label: isShowingToday ? "Today" : "Total",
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
        Text(store.preferences.activeDataSource == .liveScreenTime ? "All Devices · Hourly" : "Hourly")
            .font(BrandTheme.captionFont(size: 13, weight: .regular))
            .foregroundStyle(BrandTheme.textSecondary)
            .lineLimit(1)
    }

    private var isShowingToday: Bool {
        store.activeCalendar.isDateInToday(store.overviewSelectedDate)
    }

    private func activityDescriptionView(report: PeriodReportSummary) -> some View {
        let work = report.totalWorkMinutes
        let relax = report.totalRelaxMinutes
        let baseline = report.baselineComparison

        let (headline, subline, color, iconName): (String, String?, Color, String) = {
            if work == 0 && relax == 0 {
                return (isShowingToday ? "No activity recorded yet today" : "No activity recorded on this day", nil, BrandTheme.textSecondary, "moon.stars")
            } else if work >= relax {
                let lead = work - relax
                let leadStr = DurationFormatting.shortHoursMinutes(minutes: lead)
                let title = (work == relax)
                    ? "Balanced 1 : 1 focus & downtime flow"
                    : "+\(leadStr) more focus than relax\(isShowingToday ? " today" : "") · \(report.ratioDisplay) balance"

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
                let title = "+\(leadStr) more relax than work\(isShowingToday ? " today" : "") · \(report.ratioDisplay) balance"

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

    private var showsLiveScreenTime: Bool {
        store.permissionState == .authorized && store.preferences.activeDataSource == .liveScreenTime
    }

    private var localReportTitle: String {
        if showsLiveScreenTime { return "Live Screen Time Report" }
        return store.preferences.activeDataSource == .sampleData ? "Sample Report" : "Activity Report"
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
                Image(systemName: showsLiveScreenTime ? "checkmark.shield.fill" : "list.bullet.rectangle")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(showsLiveScreenTime ? BrandTheme.workGreen : BrandTheme.textSecondary)
                Text(localReportTitle)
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
                        filterPill(title: "All Devices", isSelected: selectedDevice == nil, tint: BrandTheme.accentBlue) {
                            selectedDevice = nil
                        }
                        ForEach(devices, id: \.self) { dev in
                            filterPill(title: dev, isSelected: selectedDevice == dev, tint: BrandTheme.accentBlue) {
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
                        // "Other" has no signal color, so it uses the neutral selected style.
                        let tint: Color? = switch scope {
                        case "Work": BrandTheme.workGreen
                        case "Relax": BrandTheme.alertRed
                        case "Other": nil
                        default: BrandTheme.accentBlue
                        }
                        filterPill(
                            title: scope,
                            isSelected: isSelected,
                            tint: tint,
                            onTint: scope == "Relax" ? Color.white : BalanceDesign.onAction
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

    private func filterPill(title: String, isSelected: Bool, tint: Color?, onTint: Color = BalanceDesign.onAction, action: @escaping () -> Void) -> some View {
        let isNeutral = isSelected && tint == nil
        let selectedText = tint == nil ? BrandTheme.textPrimary : onTint
        let selectedFill = tint ?? BrandTheme.textPrimary.opacity(0.14)

        return Button(action: action) {
            Text(title)
                .font(BrandTheme.captionFont(size: 12, weight: isSelected ? .bold : .medium))
                .foregroundStyle(isSelected ? selectedText : BrandTheme.textSecondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Capsule().fill(isSelected ? selectedFill : BrandTheme.surfaceGraphite))
                .overlay(Capsule().strokeBorder(isNeutral ? BrandTheme.textPrimary.opacity(0.28) : Color.clear, lineWidth: 1))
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
