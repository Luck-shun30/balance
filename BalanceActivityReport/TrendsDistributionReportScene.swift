import DeviceActivity
import ExtensionKit
import FamilyControls
import ManagedSettings
import SwiftUI

struct TrendsDistributionSlice: Identifiable {
    let id: String
    let percentageOfClass: Double
    let color: Color
}

enum ReportTrendsWindow: String, CaseIterable, Identifiable {
    case today = "Today"
    case sevenDays = "7 Days"
    case thirtyDays = "30 Days"
    case custom = "Custom"

    var id: String { rawValue }

    var dayLimit: Int {
        switch self {
        case .today: return 1
        case .sevenDays: return 7
        case .thirtyDays: return 30
        case .custom: return 30
        }
    }
}

struct TrendsDistributionConfiguration {
    let fixedRole: ReportItemRole?
    let isExpanded: Bool
    let latestDate: Date
    let observedDayKeys: [String]
    let deviceNames: [String]
    let hostConfig: SharedHostConfigPayload
    let rows: [ReportActivityRow]
}

struct TrendsDistributionReportScene: DeviceActivityReportScene {
    let context: DeviceActivityReport.Context
    let fixedRole: ReportItemRole?
    let isExpanded: Bool
    let content: (TrendsDistributionConfiguration) -> TrendsDistributionReportView

    func makeConfiguration(
        representing data: DeviceActivityResults<DeviceActivityData>
    ) async -> TrendsDistributionConfiguration {
        let result = await ReportActivityAggregator.collect(from: data)
        let hostConfig = SharedHostConfigBridge.load()
        return TrendsDistributionConfiguration(
            fixedRole: fixedRole,
            isExpanded: isExpanded,
            latestDate: result.latestSegmentDate,
            observedDayKeys: result.observedDayKeys,
            deviceNames: result.deviceNames,
            hostConfig: hostConfig,
            rows: result.rows
        )
    }
}

struct TrendsDistributionReportView: View {
    @Environment(\.colorScheme) private var colorScheme
    let configuration: TrendsDistributionConfiguration

    @State private var navPath: [String] = []
    @State private var selectedWindow: ReportTrendsWindow = .thirtyDays
    @State private var customStartDate: Date? = nil
    @State private var customEndDate: Date? = nil
    @State private var selectedRoleTab: ReportItemRole = .relax
    @State private var roleOverrides: [String: ReportItemRole] = [:]
    /// An entry holding nil means the split was cleared here, even if the app saved one.
    @State private var splitOverrides: [String: Double?] = [:]
    @State private var editingRow: ReportActivityRow? = nil
    @State private var scrubbedDayIndex: Int? = nil

    private var availableDateBounds: ClosedRange<Date> {
        let cal = Calendar.current
        let end = cal.startOfDay(for: configuration.latestDate)
        let start = cal.date(byAdding: .day, value: -29, to: end) ?? end
        return start...end
    }

    private var resolvedCustomStart: Date {
        let bounds = availableDateBounds
        let fallback = Calendar.current.date(byAdding: .day, value: -6, to: bounds.upperBound) ?? bounds.lowerBound
        let raw = Calendar.current.startOfDay(for: customStartDate ?? fallback)
        return min(max(raw, bounds.lowerBound), bounds.upperBound)
    }

    private var resolvedCustomEnd: Date {
        let bounds = availableDateBounds
        let raw = Calendar.current.startOfDay(for: customEndDate ?? bounds.upperBound)
        return min(max(raw, resolvedCustomStart), bounds.upperBound)
    }

    private var activeDayKeys: [String] {
        let cal = Calendar.current
        if selectedWindow == .custom {
            let start = resolvedCustomStart
            let end = resolvedCustomEnd
            let days = max(1, min(30, (cal.dateComponents([.day], from: start, to: end).day ?? 0) + 1))
            return (0..<days).compactMap { offset in
                guard let day = cal.date(byAdding: .day, value: offset, to: start) else { return nil }
                return ScreenTimeMonitorBridge.dayKey(for: day, calendar: cal)
            }
        }
        let anchorStart = cal.startOfDay(for: configuration.latestDate)
        let count = selectedWindow.dayLimit
        return (0..<count).reversed().compactMap { offset in
            guard let day = cal.date(byAdding: .day, value: -offset, to: anchorStart) else { return nil }
            return ScreenTimeMonitorBridge.dayKey(for: day, calendar: cal)
        }
    }

    private var activeDayKeySet: Set<String> {
        Set(activeDayKeys)
    }

    private func effectiveRole(for row: ReportActivityRow) -> ReportItemRole {
        roleOverrides[row.stableKey] ?? row.role
    }

    private func workSplitPercent(for row: ReportActivityRow) -> Double? {
        if let choice = splitOverrides[row.stableKey] { return choice }
        return row.workSplitPercent
    }

    private func windowDurationSeconds(for row: ReportActivityRow) -> TimeInterval {
        var sum = 0
        for key in activeDayKeySet {
            sum += row.dailySecondsByDayKey[key] ?? 0
        }
        guard configuration.isExpanded || configuration.fixedRole != nil else {
            return TimeInterval(sum)
        }
        return sum > 0 ? TimeInterval(sum) : row.durationSeconds
    }

    private func roleDurationSeconds(for row: ReportActivityRow, role: ReportItemRole) -> TimeInterval {
        let total = windowDurationSeconds(for: row)
        guard total > 0 else { return 0 }
        let split = workSplitPercent(for: row)
        let effective = effectiveRole(for: row)
        switch role {
        case .work:
            return TimeInterval(SplitSurfaceMath.allocation(seconds: Int(total.rounded()), role: effective.splitRole, workSplitPercent: split).work)
        case .relax:
            return TimeInterval(SplitSurfaceMath.allocation(seconds: Int(total.rounded()), role: effective.splitRole, workSplitPercent: split).relax)
        case .unclassified:
            return (effective == .unclassified && split == nil) ? total : 0
        }
    }

    private func rows(for role: ReportItemRole) -> [ReportActivityRow] {
        configuration.rows
            .filter { roleDurationSeconds(for: $0, role: role) > 0 }
            .sorted { roleDurationSeconds(for: $0, role: role) > roleDurationSeconds(for: $1, role: role) }
    }

    private var periodAdjustment: (workSeconds: Int, relaxSeconds: Int) {
        var w = 0
        var r = 0
        for key in activeDayKeySet {
            if let adj = configuration.hostConfig.adjustmentsByDayKey[key] {
                w += adj.workSeconds
                r += adj.relaxSeconds
            }
        }
        return (w, r)
    }

    private var periodTotals: (work: Double, relax: Double) {
        SplitSurfaceMath.trendsTotals(
            configuration.rows.map {
                SplitSurfaceMath.Entry(
                    seconds: windowDurationSeconds(for: $0),
                    role: effectiveRole(for: $0).splitRole,
                    workSplitPercent: workSplitPercent(for: $0)
                )
            },
            adjustmentWorkSeconds: Double(periodAdjustment.workSeconds),
            adjustmentRelaxSeconds: Double(periodAdjustment.relaxSeconds)
        )
    }

    private var totalWorkSeconds: TimeInterval { periodTotals.work }

    private var totalRelaxSeconds: TimeInterval { periodTotals.relax }

    private struct DayPoint: Identifiable {
        let id: String
        let shortLabel: String
        let workMinutes: Int
        let relaxMinutes: Int
    }

    private var dailySeriesPoints: [DayPoint] {
        let keys = activeDayKeys
        guard !keys.isEmpty else { return [] }

        return keys.map { key in
            var wSec = configuration.hostConfig.adjustmentsByDayKey[key]?.workSeconds ?? 0
            var rSec = configuration.hostConfig.adjustmentsByDayKey[key]?.relaxSeconds ?? 0
            for row in configuration.rows {
                let daySec = row.dailySecondsByDayKey[key] ?? 0
                guard daySec > 0 else { continue }
                let parts = SplitSurfaceMath.allocation(
                    seconds: daySec,
                    role: effectiveRole(for: row).splitRole,
                    workSplitPercent: workSplitPercent(for: row)
                )
                wSec += parts.work
                rSec += parts.relax
            }
            let short = String(key.suffix(5))
            return DayPoint(
                id: key,
                shortLabel: short,
                workMinutes: max(0, Int((Double(wSec) / 60.0).rounded())),
                relaxMinutes: max(0, Int((Double(rSec) / 60.0).rounded()))
            )
        }
    }

    /// Hour-by-hour stacked points for Today, built from each app's hourly buckets.
    private var hourlySeriesPoints: [DayPoint] {
        guard let dayKey = activeDayKeys.last else { return [] }
        let bars = SplitSurfaceMath.hourlyBars(
            configuration.rows.map {
                SplitSurfaceMath.Entry(
                    seconds: 0,
                    role: effectiveRole(for: $0).splitRole,
                    workSplitPercent: workSplitPercent(for: $0),
                    hourlySeconds: $0.hourlySecondsByDayKey[dayKey] ?? []
                )
            }
        )

        return (0..<24).map { h in
            let hour12 = h % 12 == 0 ? 12 : h % 12
            let label = "\(hour12)\(h < 12 ? "a" : "p")"
            return DayPoint(
                id: "hour-\(h)",
                shortLabel: label,
                workMinutes: max(0, Int((Double(bars.work[h]) / 60.0).rounded())),
                relaxMinutes: max(0, Int((Double(bars.relax[h]) / 60.0).rounded()))
            )
        }
    }

    private func palette(for role: ReportItemRole) -> [Color] {
        if role == .work {
            return [
                ReportBrandTheme.workGreen,
                ReportBrandTheme.accentBlue,
                Color.teal,
                Color(red: 0.45, green: 0.88, blue: 0.55),
                ReportBrandTheme.textMuted
            ]
        } else {
            return [
                ReportBrandTheme.alertRed,
                Color.orange,
                Color.yellow,
                Color.pink,
                ReportBrandTheme.textMuted
            ]
        }
    }

    private func slices(for rows: [ReportActivityRow], totalSeconds: TimeInterval, role: ReportItemRole) -> [TrendsDistributionSlice] {
        guard totalSeconds > 0, !rows.isEmpty else { return [] }
        let colors = palette(for: role)
        var built = rows.prefix(4).enumerated().map { idx, row in
            TrendsDistributionSlice(
                id: row.id,
                percentageOfClass: (roleDurationSeconds(for: row, role: role) / totalSeconds) * 100.0,
                color: colors[idx % colors.count]
            )
        }
        let topSum = rows.prefix(4).reduce(0.0) { $0 + roleDurationSeconds(for: $1, role: role) }
        let rem = totalSeconds - topSum
        if rem > 0 {
            built.append(TrendsDistributionSlice(
                id: "other.\(role.rawValue)",
                percentageOfClass: (rem / totalSeconds) * 100.0,
                color: colors[4]
            ))
        }
        return built
    }

    var body: some View {
        Group {
            if configuration.isExpanded {
                standaloneExpandedList
            } else if let fixed = configuration.fixedRole {
                ScrollView(showsIndicators: false) {
                    compactSingleRoleSection(role: fixed, showHeaderAndToggle: false)
                        .padding(.horizontal, ReportBrandTheme.screenGutter)
                }
            } else {
                NavigationStack(path: $navPath) {
                    unifiedTrendsScrollDashboard
                        .toolbar(.hidden, for: .navigationBar)
                        .navigationDestination(for: String.self) { route in
                            if route == "more" {
                                pushedExpandedDestination
                                    .toolbar(.hidden, for: .navigationBar)
                                    .background(ReportInteractivePopEnabler())
                            }
                        }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(ReportBrandTheme.canvasMidnight.ignoresSafeArea())
        .onChange(of: navPath.isEmpty) { _, isEmpty in
            ReportSubpageBridge.post(pushed: !isEmpty)
        }
        .onDisappear {
            ReportSubpageBridge.post(pushed: false)
        }
        .dismissReportSheetWhenRequested(editingRow: $editingRow)
        .sheet(item: $editingRow) { row in
            AppRoleNativeBottomSheet(
                row: row,
                displayDurationSeconds: windowDurationSeconds(for: row),
                currentRole: effectiveRole(for: row),
                splitPercent: workSplitPercent(for: row),
                onSelectRole: { chosen in
                    roleOverrides[row.stableKey] = chosen
                    // The newest choice wins over an earlier split.
                    splitOverrides.updateValue(nil, forKey: row.stableKey)
                    SharedHostConfigBridge.setAppWorkSplit(stableKey: row.stableKey, workPercent: nil)
                    ReportActivityAggregator.saveRoleOverride(
                        payload: row.payload,
                        stableKey: row.stableKey,
                        to: chosen
                    )
                },
                onSplitChange: { percent in
                    splitOverrides.updateValue(percent, forKey: row.stableKey)
                    SharedHostConfigBridge.setAppWorkSplit(
                        stableKey: row.stableKey,
                        workPercent: percent
                    )
                }
            )
        }
    }

    // MARK: - Unified Multi-Device Trends Scroll Dashboard
    private var unifiedTrendsScrollDashboard: some View {
        let workMins = Int((totalWorkSeconds / 60.0).rounded())
        let relaxMins = Int((totalRelaxSeconds / 60.0).rounded())
        let ratioInfo = ReportActivityAggregator.formatRatio(
            workSeconds: totalWorkSeconds,
            relaxSeconds: totalRelaxSeconds
        )

        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                // Editorial Display Title (Scrolls cleanly & disappears when "View More" is opened!)
                Text("Trends")
                    .font(ReportBrandTheme.displayFont(size: 34, weight: .bold))
                    .foregroundStyle(ReportBrandTheme.textPrimary)
                    .padding(.top, 4)

                // Period Range Selector Pill
                windowSelectorPill

                if selectedWindow == .custom {
                    customRangeCard
                }

                // 1. Multi-Device Average Ratio Card
                periodSummaryCard(workMins: workMins, relaxMins: relaxMins, ratioDisplay: ratioInfo.display)

                // 2. Multi-Device Daily Rhythm Split Card
                periodRhythmChartCard

                // 3. Seamless App & Site Distribution Section (No Box, No Shadow, Instant "View More")
                compactSingleRoleSection(role: selectedRoleTab, showHeaderAndToggle: true)

                // 4. Active Goals Evaluation Card
                if !configuration.hostConfig.activeGoals.isEmpty {
                    goalsAdherenceCard(workMins: workMins, relaxMins: relaxMins)
                }

                Spacer(minLength: 112)
            }
            .padding(.horizontal, ReportBrandTheme.screenGutter)
            .padding(.top, 4)
        }
        .background(ReportBrandTheme.canvasMidnight.ignoresSafeArea())
    }

    private var windowSelectorPill: some View {
        HStack(spacing: 4) {
            ForEach(ReportTrendsWindow.allCases) { win in
                let isSelected = (selectedWindow == win)
                Button {
                    selectedWindow = win
                } label: {
                    Text(win.rawValue)
                        .font(ReportBrandTheme.captionFont(size: 13, weight: isSelected ? .bold : .medium))
                        .foregroundStyle(isSelected ? BalanceDesign.onAction : ReportBrandTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(
                            Capsule()
                                .fill(isSelected ? ReportBrandTheme.accentBlue : Color.clear)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Capsule().fill(ReportBrandTheme.surfaceGraphite))
        .overlay(Capsule().strokeBorder(ReportBrandTheme.cardBorder, lineWidth: 0.5))
    }

    private var customRangeCard: some View {
        let bounds = availableDateBounds
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("FROM")
                    .font(ReportBrandTheme.telemetryFont(size: 10, weight: .bold))
                    .foregroundStyle(ReportBrandTheme.textSecondary)
                DatePicker(
                    "From",
                    selection: Binding(
                        get: { resolvedCustomStart },
                        set: { newStart in
                            let clamped = min(max(Calendar.current.startOfDay(for: newStart), bounds.lowerBound), bounds.upperBound)
                            customStartDate = clamped
                            if resolvedCustomEnd < clamped {
                                customEndDate = clamped
                            }
                        }
                    ),
                    in: bounds,
                    displayedComponents: .date
                )
                .labelsHidden()
                .datePickerStyle(.compact)
                .tint(ReportBrandTheme.accentBlue)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text("TO")
                    .font(ReportBrandTheme.telemetryFont(size: 10, weight: .bold))
                    .foregroundStyle(ReportBrandTheme.textSecondary)
                DatePicker(
                    "To",
                    selection: Binding(
                        get: { resolvedCustomEnd },
                        set: { newEnd in
                            let clamped = min(max(Calendar.current.startOfDay(for: newEnd), resolvedCustomStart), bounds.upperBound)
                            customEndDate = clamped
                        }
                    ),
                    in: resolvedCustomStart...bounds.upperBound,
                    displayedComponents: .date
                )
                .labelsHidden()
                .datePickerStyle(.compact)
                .tint(ReportBrandTheme.accentBlue)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(ReportBrandTheme.surfaceGraphite)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(ReportBrandTheme.cardBorder, lineWidth: 0.5)
        )
    }

    private func periodSummaryCard(workMins: Int, relaxMins: Int, ratioDisplay: String) -> some View {
        let total = max(1, workMins + relaxMins)
        let wFrac = Double(workMins) / Double(total)

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(ratioDisplay)
                        .font(ReportBrandTheme.roundedMetricFont(size: 44, weight: .black))
                        .foregroundStyle(ReportBrandTheme.textPrimary)

                    Text(configuration.deviceNames.count > 1
                         ? "AVERAGE RATIO · ALL \(configuration.deviceNames.count) DEVICES"
                         : "AVERAGE RATIO")
                        .font(ReportBrandTheme.displayFont(size: 10, weight: .bold))
                        .tracking(1.0)
                        .foregroundStyle(ReportBrandTheme.textSecondary)
                }
                Spacer()
            }

            GeometryReader { geo in
                let width = geo.size.width
                HStack(spacing: 3) {
                    if workMins > 0 {
                        Capsule()
                            .fill(ReportBrandTheme.workGreen)
                            .frame(width: max(6, width * wFrac - (relaxMins > 0 ? 1.5 : 0)))
                    }
                    if relaxMins > 0 {
                        Capsule()
                            .fill(ReportBrandTheme.alertRed)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .frame(height: 10)
            .background(Capsule().fill(ReportBrandTheme.raisedSurface))

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("WORK")
                        .font(ReportBrandTheme.displayFont(size: 11, weight: .bold))
                        .foregroundStyle(ReportBrandTheme.textSecondary)
                    Text(ReportActivityAggregator.formatMinutes(workMins))
                        .font(ReportBrandTheme.roundedMetricFont(size: 20, weight: .bold))
                        .foregroundStyle(ReportBrandTheme.workGreen)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(ReportBrandTheme.raisedSurface.opacity(0.6)))

                VStack(alignment: .leading, spacing: 4) {
                    Text("RELAX")
                        .font(ReportBrandTheme.displayFont(size: 11, weight: .bold))
                        .foregroundStyle(ReportBrandTheme.textSecondary)
                    Text(ReportActivityAggregator.formatMinutes(relaxMins))
                        .font(ReportBrandTheme.roundedMetricFont(size: 20, weight: .bold))
                        .foregroundStyle(ReportBrandTheme.alertRed)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(ReportBrandTheme.raisedSurface.opacity(0.6)))
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(ReportBrandTheme.surfaceGraphite)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(ReportBrandTheme.cardBorder, lineWidth: 0.5)
        )
    }

    private var periodRhythmChartCard: some View {
        let hourlyPoints = hourlySeriesPoints
        let showsHourly = selectedWindow == .today && hourlyPoints.contains { $0.workMinutes + $0.relaxMinutes > 0 }
        let points = showsHourly ? hourlyPoints : dailySeriesPoints
        let maxDay = max(30, points.map { $0.workMinutes + $0.relaxMinutes }.max() ?? 60)

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Rhythm")
                        .font(ReportBrandTheme.displayFont(size: 17, weight: .bold))
                        .foregroundStyle(ReportBrandTheme.textPrimary)
                    Text(showsHourly
                         ? "Hour-by-hour breakdown across synced devices"
                         : "Daily breakdown across synced devices")
                        .font(ReportBrandTheme.captionFont(size: 12, weight: .regular))
                        .foregroundStyle(ReportBrandTheme.textSecondary)
                }
                Spacer()
                if let idx = scrubbedDayIndex, idx >= 0 && idx < points.count {
                    let pt = points[idx]
                    Text("\(pt.shortLabel) · \(ReportActivityAggregator.formatMinutes(pt.workMinutes)) W / \(ReportActivityAggregator.formatMinutes(pt.relaxMinutes)) R")
                        .font(ReportBrandTheme.telemetryFont(size: 11, weight: .bold))
                        .foregroundStyle(ReportBrandTheme.textPrimary)
                }
            }

            if points.isEmpty {
                Text(showsHourly
                     ? "No hourly Screen Time segments recorded today yet."
                     : "No daily Screen Time segments recorded in this window yet.")
                    .font(ReportBrandTheme.captionFont(size: 13, weight: .regular))
                    .foregroundStyle(ReportBrandTheme.textSecondary)
                    .padding(.vertical, 16)
            } else {
                GeometryReader { geo in
                    let totalWidth = geo.size.width
                    let count = max(1, points.count)
                    let spacing: CGFloat = count > 14 ? 2.5 : 6.0
                    let colWidth = max(4.0, (totalWidth - spacing * CGFloat(max(0, count - 1))) / CGFloat(count))
                    let maxHeight = geo.size.height

                    HStack(alignment: .bottom, spacing: spacing) {
                        ForEach(Array(points.enumerated()), id: \.element.id) { idx, pt in
                            let tot = pt.workMinutes + pt.relaxMinutes
                            let barH: CGFloat = tot > 0
                                ? max(6.0, min(maxHeight, (CGFloat(tot) / CGFloat(maxDay)) * maxHeight))
                                : 3.0
                            let wFrac = tot > 0 ? CGFloat(pt.workMinutes) / CGFloat(tot) : 0
                            let wH = barH * wFrac
                            let rH = barH - wH

                            VStack(spacing: 0) {
                                Spacer(minLength: 0)
                                if tot > 0 {
                                    VStack(spacing: 1) {
                                        if rH > 0 {
                                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                                .fill(ReportBrandTheme.alertRed)
                                                .frame(height: max(2, rH))
                                        }
                                        if wH > 0 {
                                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                                .fill(ReportBrandTheme.workGreen)
                                                .frame(height: max(2, wH))
                                        }
                                    }
                                    .frame(width: colWidth, height: barH)
                                    .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                                } else {
                                    RoundedRectangle(cornerRadius: 1, style: .continuous)
                                        .fill(ReportBrandTheme.divider)
                                        .frame(width: colWidth, height: 2.5)
                                }
                            }
                            .frame(width: colWidth, height: maxHeight)
                            .background(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(scrubbedDayIndex == idx ? ReportBrandTheme.textPrimary.opacity(0.10) : Color.clear)
                            )
                        }
                    }
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 14)
                            .onChanged { val in
                                guard abs(val.translation.width) >= abs(val.translation.height) else { return }
                                let fraction = max(0.0, min(1.0, val.location.x / max(1, totalWidth)))
                                scrubbedDayIndex = min(count - 1, Int(fraction * CGFloat(count)))
                            }
                            .onEnded { _ in
                                scrubbedDayIndex = nil
                            }
                    )
                }
                .frame(height: 110)

                if let first = points.first, let last = points.last {
                    HStack {
                        Text(first.shortLabel)
                        if points.count > 1 {
                            Spacer()
                            if points.count > 2 {
                                Text(points[points.count / 2].shortLabel)
                                Spacer()
                            }
                            Text(last.shortLabel)
                        }
                    }
                    .font(ReportBrandTheme.telemetryFont(size: 9, weight: .bold))
                    .foregroundStyle(ReportBrandTheme.textSecondary)
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(ReportBrandTheme.surfaceGraphite)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(ReportBrandTheme.cardBorder, lineWidth: 0.5)
        )
    }

    @ViewBuilder
    private func compactSingleRoleSection(role: ReportItemRole, showHeaderAndToggle: Bool) -> some View {
        let activeRows = rows(for: role)
        let activeTotal = activeRows.reduce(0.0) { $0 + roleDurationSeconds(for: $1, role: role) }
        let activeSlices = slices(for: activeRows, totalSeconds: activeTotal, role: role)
        let colors = palette(for: role)
        let previewRows = Array(activeRows.prefix(4))

        VStack(alignment: .leading, spacing: 14) {
            if showHeaderAndToggle {
                Rectangle()
                    .fill(ReportBrandTheme.divider)
                    .frame(height: 0.5)

                HStack(alignment: .center) {
                    Text("APP & SITE DISTRIBUTION")
                        .font(ReportBrandTheme.displayFont(size: 11, weight: .bold))
                        .tracking(1.0)
                        .foregroundStyle(ReportBrandTheme.textSecondary)

                    Spacer()

                    Button {
                        navPath.append("more")
                    } label: {
                        HStack(spacing: 4) {
                            Text("View More")
                                .font(ReportBrandTheme.captionFont(size: 11, weight: .semibold))
                            Image(systemName: "chevron.right")
                                .font(.system(size: 9, weight: .bold))
                        }
                        .foregroundStyle(ReportBrandTheme.accentBlue)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(ReportBrandTheme.accentBlue.opacity(0.14)))
                    }
                    .buttonStyle(.plain)
                }

                HStack(alignment: .center) {
                    Text("% of \(role.rawValue) Screen Time (\(ReportActivityAggregator.formatDuration(activeTotal)))")
                        .font(ReportBrandTheme.captionFont(size: 11, weight: .medium))
                        .foregroundStyle(ReportBrandTheme.textSecondary)

                    Spacer()

                    HStack(spacing: 4) {
                        ForEach([ReportItemRole.work, ReportItemRole.relax]) { tabRole in
                            let isSelected = (selectedRoleTab == tabRole)
                            let fg: Color = {
                                guard isSelected else { return ReportBrandTheme.textSecondary }
                                return (tabRole == .work && colorScheme == .dark) ? .black : .white
                            }()
                            Button {
                                selectedRoleTab = tabRole
                            } label: {
                                Text(tabRole.rawValue)
                                    .font(ReportBrandTheme.captionFont(size: 11, weight: isSelected ? .bold : .medium))
                                    .foregroundStyle(fg)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Capsule().fill(isSelected ? tabRole.tintColor : ReportBrandTheme.surfaceGraphite))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            if previewRows.isEmpty || activeTotal <= 0 {
                Text("No \(role.rawValue.lowercased()) apps recorded across your devices in this period yet.")
                    .font(ReportBrandTheme.captionFont(size: 13, weight: .regular))
                    .foregroundStyle(ReportBrandTheme.textSecondary)
                    .padding(.vertical, 10)
            } else {
                proportionalBar(slices: activeSlices)

                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(previewRows.enumerated()), id: \.element.id) { idx, row in
                        let rowDur = roleDurationSeconds(for: row, role: role)
                        let pct = (rowDur / activeTotal) * 100.0
                        let rowColor = colors[min(idx, colors.count - 1)]

                        Button {
                            editingRow = row
                        } label: {
                            VStack(spacing: 0) {
                                distributionRowView(row: row, durationSeconds: rowDur, pct: pct, rowColor: rowColor)
                                    .padding(.vertical, 10)
                                    .contentShape(Rectangle())

                                if idx < previewRows.count - 1 {
                                    Rectangle()
                                        .fill(ReportBrandTheme.divider)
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

    private func goalsAdherenceCard(workMins: Int, relaxMins: Int) -> some View {
        let dayCount = max(1, activeDayKeys.count)
        let avgDailyWork = Int((Double(workMins) / Double(dayCount)).rounded())
        let avgDailyRelax = Int((Double(relaxMins) / Double(dayCount)).rounded())

        return VStack(alignment: .leading, spacing: 12) {
            Text("DAILY GOALS")
                .font(ReportBrandTheme.displayFont(size: 11, weight: .bold))
                .tracking(1.0)
                .foregroundStyle(ReportBrandTheme.textSecondary)

            ForEach(configuration.hostConfig.activeGoals) { goal in
                let statusInfo = evaluateGoal(goal, avgWork: avgDailyWork, avgRelax: avgDailyRelax)
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(statusInfo.title)
                            .font(ReportBrandTheme.displayFont(size: 15, weight: .semibold))
                            .foregroundStyle(ReportBrandTheme.textPrimary)
                        Text(statusInfo.detail)
                            .font(ReportBrandTheme.captionFont(size: 12, weight: .regular))
                            .foregroundStyle(ReportBrandTheme.textSecondary)
                    }
                    Spacer()
                    Text(statusInfo.badge)
                        .font(ReportBrandTheme.telemetryFont(size: 10, weight: .bold))
                        .foregroundStyle(statusInfo.color)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(statusInfo.color.opacity(0.14)))
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(ReportBrandTheme.surfaceGraphite)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(ReportBrandTheme.cardBorder, lineWidth: 0.5)
        )
    }

    private func evaluateGoal(
        _ goal: SharedGoalConfig,
        avgWork: Int,
        avgRelax: Int
    ) -> (title: String, detail: String, badge: String, color: Color) {
        switch goal.typeRaw {
        case "dailyWorkTarget":
            let met = avgWork >= goal.targetMinutes
            return (
                "Daily Work Target",
                "\(ReportActivityAggregator.formatMinutes(avgWork)) / day avg vs \(ReportActivityAggregator.formatMinutes(goal.targetMinutes)) target",
                met ? "ON TRACK" : "IN PROGRESS",
                met ? ReportBrandTheme.workGreen : ReportBrandTheme.accentBlue
            )
        case "dailyRelaxCeiling":
            let met = avgRelax <= goal.targetMinutes
            return (
                "Daily Relax Limit",
                "\(ReportActivityAggregator.formatMinutes(avgRelax)) / day avg vs \(ReportActivityAggregator.formatMinutes(goal.targetMinutes)) ceiling",
                met ? "TARGET MET" : "OVER LIMIT",
                met ? ReportBrandTheme.workGreen : ReportBrandTheme.alertRed
            )
        default:
            let ratio = avgRelax > 0 ? (Double(avgWork) / Double(avgRelax)) : (avgWork > 0 ? goal.minRatio : 0.0)
            let met = ratio >= goal.minRatio && ratio <= goal.maxRatio
            return (
                "Work / Relax Ratio Range",
                String(format: "Target %.1f : 1 – %.1f : 1 across devices", goal.minRatio, goal.maxRatio),
                met ? "BALANCED" : "OUTSIDE RANGE",
                met ? ReportBrandTheme.workGreen : ReportBrandTheme.textSecondary
            )
        }
    }

    // MARK: - Instant 0ms Pushed "View More" Destination (No Trends Title or Range Pill!)
    private var pushedExpandedDestination: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Button {
                    if !navPath.isEmpty {
                        navPath.removeLast()
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 15, weight: .semibold))
                        Text("Back")
                            .font(ReportBrandTheme.captionFont(size: 15, weight: .semibold))
                    }
                    .foregroundStyle(ReportBrandTheme.accentBlue)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Spacer()

                Text("App & Site Distribution")
                    .font(ReportBrandTheme.displayFont(size: 17, weight: .bold))
                    .foregroundStyle(ReportBrandTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                Spacer()

                Color.clear.frame(width: 48, height: 1)
            }
            .padding(.horizontal, ReportBrandTheme.screenGutter)
            .padding(.top, 4)
            .padding(.bottom, 10)
            .background(ReportBrandTheme.canvasMidnight)

            Rectangle()
                .fill(ReportBrandTheme.divider)
                .frame(height: 0.5)

            standaloneExpandedList
        }
        .background(ReportBrandTheme.canvasMidnight.ignoresSafeArea())
        .simultaneousGesture(
            DragGesture(minimumDistance: 18, coordinateSpace: .local)
                .onEnded { value in
                    if value.startLocation.x < 32 && value.translation.width > 55 && abs(value.translation.height) < 70 {
                        if !navPath.isEmpty {
                            navPath.removeLast()
                        }
                    }
                }
        )
    }

    private var standaloneExpandedList: some View {
        let workRows = rows(for: .work)
        let workTotal = workRows.reduce(0.0) { $0 + roleDurationSeconds(for: $1, role: .work) }
        let relaxRows = rows(for: .relax)
        let relaxTotal = relaxRows.reduce(0.0) { $0 + roleDurationSeconds(for: $1, role: .relax) }
        let otherRows = rows(for: .unclassified)
        let otherTotal = otherRows.reduce(0.0) { $0 + roleDurationSeconds(for: $1, role: .unclassified) }

        return List {
            classSection(
                title: "RELAX SCREEN TIME",
                totalSeconds: relaxTotal,
                rows: relaxRows,
                role: .relax
            )

            classSection(
                title: "WORK SCREEN TIME",
                totalSeconds: workTotal,
                rows: workRows,
                role: .work
            )

            if !otherRows.isEmpty {
                classSection(
                    title: "OTHER SCREEN TIME",
                    totalSeconds: otherTotal,
                    rows: otherRows,
                    role: .unclassified
                )
            }

            Color.clear
                .frame(height: 96)
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .listRowBackground(ReportBrandTheme.canvasMidnight)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private func classSection(
        title: String,
        totalSeconds: TimeInterval,
        rows: [ReportActivityRow],
        role: ReportItemRole
    ) -> some View {
        let colors = palette(for: role)
        let sectionSlices = slices(for: rows, totalSeconds: totalSeconds, role: role)
        let accent = role.tintColor

        Section {
            if rows.isEmpty || totalSeconds <= 0 {
                Text("No \(role.rawValue.lowercased()) apps recorded in this period.")
                    .font(ReportBrandTheme.captionFont(size: 13, weight: .regular))
                    .foregroundStyle(ReportBrandTheme.textSecondary)
                    .listRowInsets(EdgeInsets(top: 10, leading: ReportBrandTheme.screenGutter, bottom: 10, trailing: ReportBrandTheme.screenGutter))
                    .listRowSeparator(.hidden)
                    .listRowBackground(ReportBrandTheme.canvasMidnight)
            } else {
                if role != .unclassified {
                    proportionalBar(slices: sectionSlices)
                        .listRowInsets(EdgeInsets(top: 8, leading: ReportBrandTheme.screenGutter, bottom: 8, trailing: ReportBrandTheme.screenGutter))
                        .listRowSeparator(.hidden)
                        .listRowBackground(ReportBrandTheme.canvasMidnight)
                }

                ForEach(Array(rows.enumerated()), id: \.element.id) { idx, row in
                    let rowDur = roleDurationSeconds(for: row, role: role)
                    let pct = totalSeconds > 0 ? (rowDur / totalSeconds) * 100.0 : 0.0
                    let rowColor = role == .unclassified ? ReportBrandTheme.textSecondary : colors[min(idx, colors.count - 1)]

                    Button {
                        editingRow = row
                    } label: {
                        VStack(spacing: 0) {
                            distributionRowView(row: row, durationSeconds: rowDur, pct: pct, rowColor: rowColor)
                                .padding(.vertical, 9)
                                .contentShape(Rectangle())

                            if idx < rows.count - 1 {
                                Rectangle()
                                    .fill(ReportBrandTheme.divider)
                                    .frame(height: 0.5)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets(top: 0, leading: ReportBrandTheme.screenGutter, bottom: 0, trailing: ReportBrandTheme.screenGutter))
                    .listRowSeparator(.hidden)
                    .listRowBackground(ReportBrandTheme.canvasMidnight)
                }
            }
        } header: {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(ReportBrandTheme.telemetryFont(size: 11, weight: .bold))
                    .tracking(1.0)
                    .foregroundStyle(ReportBrandTheme.textSecondary)

                Spacer()

                Text(ReportActivityAggregator.formatDuration(totalSeconds))
                    .font(ReportBrandTheme.roundedMetricFont(size: 20, weight: .bold))
                    .foregroundStyle(accent)
            }
            .padding(.top, 8)
            .padding(.bottom, 4)
        }
        .listRowInsets(EdgeInsets(top: 0, leading: ReportBrandTheme.screenGutter, bottom: 0, trailing: ReportBrandTheme.screenGutter))
    }

    private func proportionalBar(slices: [TrendsDistributionSlice]) -> some View {
        GeometryReader { geo in
            let width = geo.size.width
            let spacing: CGFloat = 2
            let available = max(0, width - spacing * CGFloat(max(0, slices.count - 1)))
            HStack(spacing: spacing) {
                ForEach(slices) { slice in
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(slice.color)
                        .frame(width: max(4, available * (slice.percentageOfClass / 100.0)))
                }
            }
        }
        .frame(height: 6)
    }

    private func distributionRowView(
        row: ReportActivityRow,
        durationSeconds: TimeInterval,
        pct: Double,
        rowColor: Color
    ) -> some View {
        HStack(spacing: 10) {
            ReportActivityAggregator.tokenLabel(row.payload, titleOverride: row.displayTitleOverride)
                .foregroundStyle(ReportBrandTheme.textPrimary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 6) {
                Image(systemName: row.deviceSymbol)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(ReportBrandTheme.textSecondary)

                Text(ReportActivityAggregator.formatDuration(durationSeconds))
                    .font(ReportBrandTheme.roundedMetricFont(size: 14, weight: .bold))
                    .foregroundStyle(ReportBrandTheme.textPrimary)

                Text(String(format: "%.0f%%", pct))
                    .font(ReportBrandTheme.telemetryFont(size: 11, weight: .bold))
                    .foregroundStyle(rowColor)
                    .frame(width: 36, alignment: .trailing)
            }
        }
    }
}
