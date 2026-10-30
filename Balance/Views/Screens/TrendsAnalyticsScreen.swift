import SwiftUI

public struct TrendsAnalyticsScreen: View {
    @EnvironmentObject private var store: AppDataStore

    public var onOpenAppClassification: () -> Void
    public var onOpenGoals: () -> Void
    public var onOpenManualAdjustments: () -> Void
    public var onOpenPermissionsInfo: () -> Void

    @State private var draftCustomStart: Date = Date()
    @State private var draftCustomEnd: Date = Date()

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

    public var body: some View {
        let report = store.report(for: store.selectedTrendsRange)

        ScrollView {
            VStack(alignment: .leading, spacing: BrandTheme.spacingLG) {
                // Header
                HStack {
                    Text("Trends.")
                        .font(BrandTheme.displayFont(size: 38, weight: .bold))
                        .foregroundStyle(BrandTheme.textPrimary)
                        .accessibilityAddTraits(.isHeader)

                    Spacer()

                    Button {
                        onOpenManualAdjustments()
                    } label: {
                        Label("Adjust", systemImage: "plus.forwardslash.minus")
                            .font(BrandTheme.captionFont(size: 12, weight: .semibold))
                            .foregroundStyle(BrandTheme.textPrimary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.plain)
                    .selectiveGlass(in: Capsule())
                }

                // Contextual Liquid Glass Date-Range Picker
                rangeSelectorPill

                // Custom Range Native Date Selection & Validation Card
                if store.selectedTrendsRange == .custom {
                    customRangePickerCard(report: report)
                }

                // Partial-Data / Aggregation Granularity Disclosure
                if let partialNote = report.partialDataNote {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "calendar.badge.clock")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(BrandTheme.relaxNeutral)
                            .padding(.top, 2)
                        Text(partialNote)
                            .font(.caption)
                            .foregroundStyle(BrandTheme.textSecondary)
                        Spacer()
                    }
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: BrandTheme.controlCornerRadius, style: .continuous)
                            .fill(BrandTheme.surfaceGraphite)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: BrandTheme.controlCornerRadius, style: .continuous)
                            .strokeBorder(BrandTheme.divider, lineWidth: 1)
                    )
                }

                // Hero Ratio for Selected Period
                RatioHeroCard(
                    report: report,
                    subtitleOverride: "\(report.granularity.displayName) • \(report.ratioExplanation)",
                    onTapAddAdjustment: onOpenManualAdjustments
                )

                // Separate Period Totals vs. Daily Averages Card (Required by Section 03: "Period totals and average daily values must be labeled separately.")
                periodTotalsAndDailyAveragesCard(report: report)

                // Interactive Split Chart (Today Hourly / 30D Daily / 1Y Monthly / Custom Daily or Weekly)
                InteractiveSplitChart(
                    title: "\(store.selectedTrendsRange.fullTitle) (\(report.granularity.displayName))",
                    subtitle: report.inclusiveDateRangeLabel,
                    points: report.seriesPoints,
                    style: Binding(
                        get: { store.preferences.preferredChartStyle },
                        set: { newVal in
                            store.preferences.preferredChartStyle = newVal
                            store.persistAndSync()
                        }
                    )
                )

                // Previous Period Comparison Card
                previousPeriodComparisonCard(report.baselineComparison)

                // Goal Adherence across Period
                GoalProgressCard(
                    evaluations: report.goalEvaluations,
                    onManageGoals: onOpenGoals
                )

                // Per-App Breakdown for Selected Range
                appBreakdownCard(report: report)

                Spacer(minLength: 88)
            }
            .padding(.horizontal, BrandTheme.screenGutter)
            .padding(.top, BrandTheme.spacingMD)
        }
        .background(BrandTheme.canvasMidnight.ignoresSafeArea())
        .onAppear {
            draftCustomStart = store.customRangeStart
            draftCustomEnd = store.customRangeEnd
        }
    }

    // MARK: - Contextual Liquid Glass Range Selector

    private var rangeSelectorPill: some View {
        HStack(spacing: 4) {
            ForEach(AnalyticsRangePreset.allCases) { preset in
                let isSelected = (store.selectedTrendsRange == preset)
                Button {
                    store.selectedTrendsRange = preset
                    store.triggerHaptic(.selection)
                } label: {
                    Text(preset.shortTitle)
                        .font(.subheadline.weight(isSelected ? .bold : .medium))
                        .foregroundStyle(isSelected ? BrandTheme.midnightFixed : BrandTheme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            Capsule()
                                .fill(isSelected ? BrandTheme.workGreen : Color.clear)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
        .padding(4)
        .selectiveGlass(in: Capsule())
    }

    // MARK: - Custom Date Range Picker with End-Before-Start Rejection

    private func customRangePickerCard(report: PeriodReportSummary) -> some View {
        VStack(alignment: .leading, spacing: BrandTheme.spacingMD) {
            HStack {
                Label("Custom Inclusive Date Range", systemImage: "calendar.badge.plus")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BrandTheme.textPrimary)
                Spacer()
                Text(report.granularity.displayName)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(BrandTheme.workGreen)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(BrandTheme.raisedSurface))
            }

            HStack(spacing: BrandTheme.spacingMD) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Start Date (Inclusive)")
                        .font(.caption)
                        .foregroundStyle(BrandTheme.textSecondary)
                    DatePicker(
                        "Start Date",
                        selection: $draftCustomStart,
                        displayedComponents: [.date]
                    )
                    .labelsHidden()
                    .colorScheme(.dark)
                }

                Spacer()

                VStack(alignment: .leading, spacing: 4) {
                    Text("End Date (Inclusive)")
                        .font(.caption)
                        .foregroundStyle(BrandTheme.textSecondary)
                    DatePicker(
                        "End Date",
                        selection: $draftCustomEnd,
                        displayedComponents: [.date]
                    )
                    .labelsHidden()
                    .colorScheme(.dark)
                }
            }

            // Quick Test Presets & Apply Button
            HStack(spacing: 8) {
                Button {
                    _ = store.updateCustomRange(start: draftCustomStart, end: draftCustomEnd)
                } label: {
                    Text("Apply Range")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrandTheme.midnightFixed)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(BrandTheme.workGreen))
                }
                .buttonStyle(.plain)

                Button("Last 7 Days") {
                    let cal = store.activeCalendar
                    let end = cal.startOfDay(for: Date())
                    let start = cal.date(byAdding: .day, value: -6, to: end) ?? end
                    draftCustomStart = start
                    draftCustomEnd = end
                    _ = store.updateCustomRange(start: start, end: end)
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(BrandTheme.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Capsule().fill(BrandTheme.raisedSurface))

                Button("Last 90 Days") {
                    let cal = store.activeCalendar
                    let end = cal.startOfDay(for: Date())
                    let start = cal.date(byAdding: .day, value: -89, to: end) ?? end
                    draftCustomStart = start
                    draftCustomEnd = end
                    _ = store.updateCustomRange(start: start, end: end)
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(BrandTheme.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Capsule().fill(BrandTheme.raisedSurface))
            }

            if let errorMessage = store.customRangeErrorMessage {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(BrandTheme.alertRed)
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(BrandTheme.alertRed)
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(BrandTheme.raisedSurface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(BrandTheme.alertRed, lineWidth: 1)
                )
            } else {
                Text("Inclusive boundary: \(report.inclusiveDateRangeLabel). Ranges up to 45 days use daily bars; longer ranges aggregate by week.")
                    .font(.caption2)
                    .foregroundStyle(BrandTheme.textSecondary)
            }
        }
        .graphiteCard()
    }

    // MARK: - Separate Period Totals vs. Daily Averages Card

    private func periodTotalsAndDailyAveragesCard(report: PeriodReportSummary) -> some View {
        VStack(alignment: .leading, spacing: BrandTheme.spacingMD) {
            HStack {
                Text("Period Totals vs. Daily Averages")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(BrandTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("\(report.calendarDayCount) \(report.calendarDayCount == 1 ? "day" : "days")")
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(BrandTheme.textSecondary)
            }

            HStack(spacing: BrandTheme.spacingMD) {
                // Column 1: Period Totals
                VStack(alignment: .leading, spacing: 8) {
                    Text("PERIOD TOTAL")
                        .font(.caption2.weight(.bold))
                        .tracking(0.5)
                        .foregroundStyle(BrandTheme.textSecondary)

                    metricLine(
                        label: "Work Total",
                        value: DurationFormatting.shortHoursMinutes(minutes: report.totalWorkMinutes),
                        color: BrandTheme.workGreen
                    )
                    metricLine(
                        label: "Relax Total",
                        value: DurationFormatting.shortHoursMinutes(minutes: report.totalRelaxMinutes),
                        color: BrandTheme.relaxNeutral
                    )
                    metricLine(
                        label: "Unclassified",
                        value: DurationFormatting.shortHoursMinutes(minutes: report.totalUnclassifiedMinutes),
                        color: BrandTheme.textSecondary
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: BrandTheme.controlCornerRadius, style: .continuous)
                        .fill(BrandTheme.raisedSurface)
                )

                // Column 2: Daily Averages
                VStack(alignment: .leading, spacing: 8) {
                    Text("DAILY AVERAGE")
                        .font(.caption2.weight(.bold))
                        .tracking(0.5)
                        .foregroundStyle(BrandTheme.textSecondary)

                    metricLine(
                        label: "Work / Day",
                        value: DurationFormatting.shortHoursMinutes(minutes: report.dailyAverageWorkMinutes),
                        color: BrandTheme.workGreen
                    )
                    metricLine(
                        label: "Relax / Day",
                        value: DurationFormatting.shortHoursMinutes(minutes: report.dailyAverageRelaxMinutes),
                        color: BrandTheme.relaxNeutral
                    )
                    metricLine(
                        label: "Period Ratio",
                        value: report.ratioDisplay,
                        color: BrandTheme.textPrimary
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: BrandTheme.controlCornerRadius, style: .continuous)
                        .fill(BrandTheme.raisedSurface)
                )
            }
        }
        .graphiteCard()
    }

    private func metricLine(label: String, value: String, color: Color) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundStyle(BrandTheme.textSecondary)
            Spacer()
            Text(value)
                .font(.caption.weight(.bold).monospacedDigit())
                .foregroundStyle(color)
        }
    }

    private func previousPeriodComparisonCard(_ comparison: BaselineComparisonSummary) -> some View {
        VStack(alignment: .leading, spacing: BrandTheme.spacingSM) {
            HStack {
                Label("Comparison vs. \(comparison.baselineName.capitalized)", systemImage: "chart.line.uptrend.xyaxis")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(BrandTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
            }

            Text(comparison.workComparisonSentence)
                .font(.subheadline)
                .foregroundStyle(BrandTheme.textPrimary)

            Text(comparison.relaxComparisonSentence)
                .font(.caption)
                .foregroundStyle(BrandTheme.textSecondary)
        }
        .graphiteCard()
    }

    private func appBreakdownCard(report: PeriodReportSummary) -> some View {
        let nonZeroApps = report.appSummaries.filter { $0.durationMinutes > 0 }

        return VStack(alignment: .leading, spacing: BrandTheme.spacingMD) {
            HStack {
                Text("Apps in Selected Period")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(BrandTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Classify All") {
                    onOpenAppClassification()
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(BrandTheme.workGreen)
            }

            if nonZeroApps.isEmpty {
                Text("No per-app source buckets recorded for this range.")
                    .font(.caption)
                    .foregroundStyle(BrandTheme.textSecondary)
            } else {
                VStack(spacing: 8) {
                    ForEach(nonZeroApps.prefix(8)) { item in
                        HStack(spacing: 10) {
                            Image(systemName: item.symbolName)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(BrandTheme.color(for: item.classification))
                                .frame(width: 28, height: 28)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(BrandTheme.raisedSurface)
                                )

                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.displayName)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(BrandTheme.textPrimary)
                                HStack(spacing: 4) {
                                    Image(systemName: item.classification.symbolName)
                                        .font(.system(size: 10))
                                    Text(item.classification.displayName)
                                        .font(.caption2.weight(.semibold))
                                }
                                .foregroundStyle(BrandTheme.color(for: item.classification))
                            }

                            Spacer()

                            Text(DurationFormatting.shortHoursMinutes(minutes: item.durationMinutes))
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(BrandTheme.textPrimary)
                        }
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(BrandTheme.raisedSurface)
                        )
                    }
                }
            }
        }
        .graphiteCard()
    }
}
