import SwiftUI

public struct TrendsAnalyticsScreen: View {
    @EnvironmentObject private var store: AppDataStore
    @EnvironmentObject private var screenTimeService: ScreenTimeAuthorizationService

    public var onOpenAppClassification: () -> Void
    public var onOpenGoals: () -> Void
    public var onOpenManualAdjustments: () -> Void
    public var onOpenPermissionsInfo: () -> Void

    @State private var distributionClass: AppCategoryClass = .relax
    @State private var isShowingFullDistribution: Bool = false
    @State private var trendsReloadToken: Int = 0
    @State private var editingAppItem: HostEditableAppItem? = nil
    @State private var isReportSubpageActive: Bool = false
    @State private var subpageObserverID: UUID? = nil
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var rangeNamespace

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
        let report = store.report(for: store.selectedTrendsRange)

        Group {
            if isUsingLiveExtensionDashboard {
                liveExtensionTrendsShell(report: report)
            } else {
                localTrendsScrollBody(report: report)
            }
        }
        .background(BrandTheme.canvasMidnight.ignoresSafeArea())
        .navigationDestination(isPresented: $isShowingFullDistribution) {
            FullTrendsDistributionView(
                report: report,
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
    private func liveExtensionTrendsShell(report: PeriodReportSummary) -> some View {
        ZStack(alignment: .topTrailing) {
            EmbeddableTrendsDistributionReportView(
                startDate: report.startDate,
                endDate: report.endDate,
                isExpanded: false,
                reloadToken: trendsReloadToken
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(BrandTheme.canvasMidnight.ignoresSafeArea())

            if !isReportSubpageActive {
                Menu {
                    Button("App Categories", action: onOpenAppClassification)
                    Button("Manage Goals", action: onOpenGoals)
                    Button("Add Manual Adjustment", action: onOpenManualAdjustments)
                    Button("Refresh Screen Time") {
                        HapticManager.lightTick()
                        trendsReloadToken += 1
                        screenTimeService.syncCurrentStatus(into: store)
                        screenTimeService.syncMonitorEvents(into: store)
                        store.syncWidgetSnapshot()
                    }
                    Button("Settings") {
                        HapticManager.selection()
                        store.selectedTab = .settings
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(BrandTheme.textPrimary)
                        .frame(width: 36, height: 36)
                        .background(
                            Circle()
                                .fill(BrandTheme.surfaceGraphite)
                                .overlay(Circle().strokeBorder(BrandTheme.cardBorder, lineWidth: 0.5))
                        )
                }
                .accessibilityLabel("Trends menu")
                .padding(.top, 8)
                .padding(.trailing, BrandTheme.screenGutter)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            if subpageObserverID == nil {
                subpageObserverID = ReportSubpageBridge.addObserver { pushed in
                    isReportSubpageActive = pushed
                }
            }
        }
        .onDisappear {
            if let id = subpageObserverID {
                ReportSubpageBridge.removeObserver(id)
                subpageObserverID = nil
            }
            isReportSubpageActive = false
        }
    }

    // MARK: - Simulator / Sample / Manual Unified Trends Body
    private func localTrendsScrollBody(report: PeriodReportSummary) -> some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: BrandTheme.spacingLG) {
                rangeSelectorPill

                if store.selectedTrendsRange == .custom {
                    customDateRangeCard
                }

                consolidatedPeriodCard(report: report)

                InteractiveSplitChart(
                    title: "Rhythm",
                    subtitle: "\(report.granularity.displayName) breakdown",
                    points: report.seriesPoints,
                    style: Binding(
                        get: { store.preferences.preferredChartStyle },
                        set: { newVal in
                            store.preferences.preferredChartStyle = newVal
                            store.persistAndSync()
                        }
                    )
                )

                fallbackAppDistributionCard(report: report)

                GoalProgressCard(
                    evaluations: report.goalEvaluations,
                    onManageGoals: onOpenGoals
                )
            }
            .padding(.horizontal, BrandTheme.screenGutter)
            .padding(.top, BrandTheme.spacingMD)
        }
        .contentMargins(.bottom, BrandTheme.tabBarContentInset, for: .scrollContent)
        .navigationTitle("Trends")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("App Categories", action: onOpenAppClassification)
                    Button("Manage Goals", action: onOpenGoals)
                    Button("Add Manual Adjustment", action: onOpenManualAdjustments)
                    Button("Settings") {
                        HapticManager.selection()
                        store.selectedTab = .settings
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(BrandTheme.textPrimary)
                }
            }
        }
        .background(BrandTheme.canvasMidnight.ignoresSafeArea())
    }

    // MARK: - Swipable Liquid Glass Period Pill
    private var rangeSelectorPill: some View {
        HStack(spacing: 4) {
            ForEach(AnalyticsRangePreset.allCases) { preset in
                let isSelected = (store.selectedTrendsRange == preset)
                Button {
                    HapticManager.selection()
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) {
                        store.selectedTrendsRange = preset
                    }
                } label: {
                    Text(preset.shortTitle)
                        .font(BrandTheme.displayFont(size: 12, weight: isSelected ? .bold : .medium))
                        .foregroundStyle(isSelected ? Color.white : BrandTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(BrandTheme.accentBlue)
                                    .matchedGeometryEffect(id: "activeRangePill", in: rangeNamespace)
                            }
                        }
                }
                .buttonStyle(PressStyle(scaleAmount: 0.96))
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
        .padding(4)
        .background {
            Capsule()
                .fill(.ultraThinMaterial)
        }
        .overlay(Capsule().strokeBorder(BrandTheme.cardBorder, lineWidth: 0.5))
    }

    private var customDateRangeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("CUSTOM RANGE")
                    .font(BrandTheme.telemetryFont(size: 11, weight: .bold))
                    .tracking(1.0)
                    .foregroundStyle(BrandTheme.textSecondary)
                Spacer()
                Text("\(store.report(for: .custom).calendarDayCount) days")
                    .font(BrandTheme.telemetryFont(size: 11, weight: .semibold))
                    .foregroundStyle(BrandTheme.accentBlue)
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Start")
                        .font(BrandTheme.captionFont(size: 11, weight: .medium))
                        .foregroundStyle(BrandTheme.textSecondary)
                    DatePicker(
                        "Start Date",
                        selection: Binding(
                            get: { store.customRangeStart },
                            set: { newStart in
                                _ = store.updateCustomRange(start: newStart, end: max(newStart, store.customRangeEnd))
                            }
                        ),
                        in: ...Date(),
                        displayedComponents: [.date]
                    )
                    .labelsHidden()
                    .datePickerStyle(.compact)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 4) {
                    Text("End")
                        .font(BrandTheme.captionFont(size: 11, weight: .medium))
                        .foregroundStyle(BrandTheme.textSecondary)
                    DatePicker(
                        "End Date",
                        selection: Binding(
                            get: { store.customRangeEnd },
                            set: { newEnd in
                                _ = store.updateCustomRange(start: store.customRangeStart, end: newEnd)
                            }
                        ),
                        in: ...Date(),
                        displayedComponents: [.date]
                    )
                    .labelsHidden()
                    .datePickerStyle(.compact)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let error = store.customRangeErrorMessage {
                Text(error)
                    .font(BrandTheme.captionFont(size: 12, weight: .semibold))
                    .foregroundStyle(BrandTheme.alertRed)
            }
        }
        .telemetryCard(padding: 16, cornerRadius: 20)
    }

    // MARK: - Minimalist Ratio Summary Card
    private func consolidatedPeriodCard(report: PeriodReportSummary) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(report.ratioDisplay)
                        .font(BrandTheme.roundedMetricFont(size: 44, weight: .black))
                        .foregroundStyle(BrandTheme.textPrimary)

                    Text("AVERAGE RATIO · ALL DEVICES")
                        .font(BrandTheme.displayFont(size: 10, weight: .bold))
                        .tracking(1.0)
                        .foregroundStyle(BrandTheme.textSecondary)
                }

                Spacer()
            }

            TwoColorBalanceBar(
                workMinutes: report.totalWorkMinutes,
                relaxMinutes: report.totalRelaxMinutes
            )

            HStack(spacing: BrandTheme.spacingMD) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("WORK")
                        .font(BrandTheme.displayFont(size: 11, weight: .bold))
                        .foregroundStyle(BrandTheme.textSecondary)
                    Text(DurationFormatting.shortHoursMinutes(minutes: report.totalWorkMinutes))
                        .font(BrandTheme.roundedMetricFont(size: 20, weight: .bold))
                        .foregroundStyle(BrandTheme.workGreen)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 14).fill(BrandTheme.surfaceGraphite))

                VStack(alignment: .leading, spacing: 4) {
                    Text("RELAX")
                        .font(BrandTheme.displayFont(size: 11, weight: .bold))
                        .foregroundStyle(BrandTheme.textSecondary)
                    Text(DurationFormatting.shortHoursMinutes(minutes: report.totalRelaxMinutes))
                        .font(BrandTheme.roundedMetricFont(size: 20, weight: .bold))
                        .foregroundStyle(BrandTheme.alertRed)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 14).fill(BrandTheme.surfaceGraphite))
            }
        }
        .telemetryCard()
    }

    // MARK: - Seamless App & Site Distribution Section (No Box, No Shadow, Tappable Rows)
    private func fallbackAppDistributionCard(report: PeriodReportSummary) -> some View {
        let activeApps = report.appSummaries.filter { summary in
            summary.durationSeconds > 0 &&
            summary.classification == distributionClass &&
            !summary.stableTokenID.hasPrefix("token.monitor.") &&
            !summary.stableTokenID.hasPrefix("token.multidevice.") &&
            !summary.stableTokenID.hasPrefix("token.app.") &&
            !AppDataStore.legacyCategoryTokens.contains(summary.stableTokenID) &&
            !AppDataStore.legacyCategoryNames.contains(summary.displayName)
        }
        let totalSeconds = activeApps.map(\.durationSeconds).reduce(0, +)

        struct SliceItem: Identifiable {
            let id: String
            let percentage: Double
            let color: Color
        }

        let sliceColors: [Color] = distributionClass == .work
            ? [BrandTheme.workGreen, BrandTheme.accentBlue, Color.teal, Color.mint, BrandTheme.textMuted]
            : [BrandTheme.alertRed, Color.orange, Color.yellow, Color.pink, BrandTheme.textMuted]

        let slices: [SliceItem] = {
            guard totalSeconds > 0 else { return [] }
            let topFour = Array(activeApps.prefix(4))
            var result: [SliceItem] = []

            for (idx, app) in topFour.enumerated() {
                let pct = (Double(app.durationSeconds) / Double(totalSeconds)) * 100.0
                result.append(SliceItem(
                    id: app.stableTokenID,
                    percentage: pct,
                    color: sliceColors[idx % sliceColors.count]
                ))
            }

            let topFourSeconds = topFour.map(\.durationSeconds).reduce(0, +)
            let otherSeconds = totalSeconds - topFourSeconds
            if otherSeconds > 0 {
                let otherPct = (Double(otherSeconds) / Double(totalSeconds)) * 100.0
                result.append(SliceItem(
                    id: "other.aggregate",
                    percentage: otherPct,
                    color: sliceColors[4]
                ))
            }
            return result
        }()

        return VStack(alignment: .leading, spacing: 14) {
            Rectangle()
                .fill(BrandTheme.divider)
                .frame(height: 0.5)

            HStack(alignment: .center) {
                Text("APP & SITE DISTRIBUTION")
                    .font(BrandTheme.displayFont(size: 11, weight: .bold))
                    .tracking(1.0)
                    .foregroundStyle(BrandTheme.textSecondary)

                Spacer()

                Button {
                    HapticManager.selection()
                    isShowingFullDistribution = true
                } label: {
                    HStack(spacing: 4) {
                        Text("View More")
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

            HStack(alignment: .center) {
                Text("% of \(distributionClass.displayName) Screen Time (\(DurationFormatting.shortHoursMinutes(minutes: Int((Double(totalSeconds) / 60.0).rounded()))))")
                    .font(BrandTheme.captionFont(size: 11, weight: .medium))
                    .foregroundStyle(BrandTheme.textSecondary)

                Spacer()

                HStack(spacing: 4) {
                    ForEach([AppCategoryClass.work, AppCategoryClass.relax], id: \.self) { category in
                        let isSelected = (distributionClass == category)
                        let tint = category == .work ? BrandTheme.workGreen : BrandTheme.alertRed
                        Button {
                            HapticManager.selection()
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                                distributionClass = category
                            }
                        } label: {
                            Text(category.displayName)
                                .font(BrandTheme.captionFont(size: 11, weight: isSelected ? .bold : .medium))
                                .foregroundStyle(isSelected ? (category == .work && colorScheme == .dark ? Color.black : Color.white) : BrandTheme.textSecondary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(isSelected ? tint : BrandTheme.raisedSurface))
                        }
                        .buttonStyle(PressStyle(scaleAmount: 0.94))
                    }
                }
            }

            if slices.isEmpty {
                Text("No \(distributionClass.displayName.lowercased()) app activity recorded in this period.")
                    .font(BrandTheme.captionFont(size: 13, weight: .regular))
                    .foregroundStyle(BrandTheme.textSecondary)
                    .padding(.vertical, 8)
            } else {
                GeometryReader { geo in
                    let totalWidth = geo.size.width
                    let spacing: CGFloat = 2
                    let totalSpacing = spacing * CGFloat(max(0, slices.count - 1))
                    let availableWidth = max(0, totalWidth - totalSpacing)

                    HStack(spacing: spacing) {
                        ForEach(slices) { slice in
                            let segmentWidth = max(4, availableWidth * (slice.percentage / 100.0))
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(slice.color)
                                .frame(width: segmentWidth)
                        }
                    }
                }
                .frame(height: 6)

                VStack(spacing: 0) {
                    ForEach(Array(activeApps.prefix(4).enumerated()), id: \.element.id) { idx, item in
                        let sharePct = totalSeconds > 0 ? (Double(item.durationSeconds) / Double(totalSeconds)) * 100.0 : 0.0
                        let rowColor = sliceColors[min(idx, sliceColors.count - 1)]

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
                                        tintColor: rowColor
                                    )

                                    Spacer()

                                    Image(systemName: item.deviceIcon)
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundStyle(BrandTheme.textSecondary)

                                    Text(DurationFormatting.shortHoursMinutes(minutes: item.durationMinutes))
                                        .font(BrandTheme.roundedMetricFont(size: 14, weight: .bold))
                                        .foregroundStyle(BrandTheme.textPrimary)

                                    Text(String(format: "%.0f%%", sharePct))
                                        .font(BrandTheme.telemetryFont(size: 11, weight: .bold))
                                        .foregroundStyle(rowColor)
                                        .frame(width: 36, alignment: .trailing)
                                }
                                .padding(.vertical, 10)
                                .contentShape(Rectangle())

                                if idx < min(4, activeApps.count) - 1 {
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
}

// MARK: - Dedicated Full Work, Relax & Other Distribution Page ("View More")

public struct FullTrendsDistributionView: View {
    @EnvironmentObject private var store: AppDataStore
    @EnvironmentObject private var screenTimeService: ScreenTimeAuthorizationService
    @Environment(\.dismiss) private var dismiss

    public let report: PeriodReportSummary
    public var onOpenAppClassification: () -> Void
    @State private var reloadToken: Int = 0
    @State private var editingAppItem: HostEditableAppItem? = nil

    public init(report: PeriodReportSummary, onOpenAppClassification: @escaping () -> Void) {
        self.report = report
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

    public var body: some View {
        Group {
            if isUsingLiveExtension {
                EmbeddableTrendsDistributionReportView(
                    startDate: report.startDate,
                    endDate: report.endDate,
                    isExpanded: true,
                    reloadToken: reloadToken
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                fallbackFullList
            }
        }
        .background(BrandTheme.canvasMidnight.ignoresSafeArea())
        .navigationTitle("App & Site Distribution")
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

    private var fallbackFullList: some View {
        let latestReport = store.report(for: store.selectedTrendsRange)
        let relaxApps = filteredApps(from: latestReport, for: .relax)
        let relaxTotal = relaxApps.map(\.durationSeconds).reduce(0, +)
        let workApps = filteredApps(from: latestReport, for: .work)
        let workTotal = workApps.map(\.durationSeconds).reduce(0, +)
        let otherApps = filteredApps(from: latestReport, for: .unclassified)
        let otherTotal = otherApps.map(\.durationSeconds).reduce(0, +)

        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 24) {
                fallbackSection(
                    title: "RELAX SCREEN TIME",
                    items: relaxApps,
                    totalSeconds: relaxTotal,
                    accent: BrandTheme.alertRed
                )
                fallbackSection(
                    title: "WORK SCREEN TIME",
                    items: workApps,
                    totalSeconds: workTotal,
                    accent: BrandTheme.workGreen
                )
                if !otherApps.isEmpty {
                    fallbackSection(
                        title: "OTHER SCREEN TIME",
                        items: otherApps,
                        totalSeconds: otherTotal,
                        accent: BrandTheme.textSecondary
                    )
                }

            }
            .padding(.horizontal, BrandTheme.screenGutter)
            .padding(.top, 16)
        }
        .contentMargins(.bottom, BrandTheme.tabBarContentInset, for: .scrollContent)
    }

    private func filteredApps(from sourceReport: PeriodReportSummary, for category: AppCategoryClass) -> [AppUsageItemSummary] {
        sourceReport.appSummaries.filter { summary in
            summary.durationSeconds > 0 &&
            summary.classification == category &&
            !summary.stableTokenID.hasPrefix("token.monitor.") &&
            !summary.stableTokenID.hasPrefix("token.multidevice.") &&
            !summary.stableTokenID.hasPrefix("token.app.") &&
            !AppDataStore.legacyCategoryTokens.contains(summary.stableTokenID) &&
            !AppDataStore.legacyCategoryNames.contains(summary.displayName)
        }
    }

    @ViewBuilder
    private func fallbackSection(title: String, items: [AppUsageItemSummary], totalSeconds: Int, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(BrandTheme.telemetryFont(size: 11, weight: .bold))
                    .tracking(1.0)
                    .foregroundStyle(BrandTheme.textSecondary)
                Spacer()
                Text(DurationFormatting.shortHoursMinutes(minutes: Int((Double(totalSeconds) / 60.0).rounded())))
                    .font(BrandTheme.roundedMetricFont(size: 20, weight: .bold))
                    .foregroundStyle(accent)
            }

            if items.isEmpty || totalSeconds <= 0 {
                Text("No activity recorded in this period.")
                    .font(BrandTheme.captionFont(size: 13, weight: .regular))
                    .foregroundStyle(BrandTheme.textSecondary)
                    .padding(.vertical, 6)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        let pct = (Double(item.durationSeconds) / Double(totalSeconds)) * 100.0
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
                                        tintColor: accent
                                    )
                                    Spacer()
                                    Image(systemName: item.deviceIcon)
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundStyle(BrandTheme.textSecondary)
                                    Text(DurationFormatting.shortHoursMinutes(minutes: item.durationMinutes))
                                        .font(BrandTheme.roundedMetricFont(size: 15, weight: .bold))
                                        .foregroundStyle(BrandTheme.textPrimary)
                                    Text(String(format: "%.0f%%", pct))
                                        .font(BrandTheme.telemetryFont(size: 12, weight: .bold))
                                        .foregroundStyle(accent)
                                        .frame(minWidth: 36, alignment: .trailing)
                                }
                                .padding(.vertical, 10)
                                .contentShape(Rectangle())

                                if index < items.count - 1 {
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

            Rectangle()
                .fill(BrandTheme.divider)
                .frame(height: 0.5)
        }
    }
}
