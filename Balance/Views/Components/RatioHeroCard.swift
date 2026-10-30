import SwiftUI

public struct RatioHeroCard: View {
    public let report: PeriodReportSummary
    public var subtitleOverride: String?
    public var onTapAddAdjustment: (() -> Void)?

    public init(
        report: PeriodReportSummary,
        subtitleOverride: String? = nil,
        onTapAddAdjustment: (() -> Void)? = nil
    ) {
        self.report = report
        self.subtitleOverride = subtitleOverride
        self.onTapAddAdjustment = onTapAddAdjustment
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: BrandTheme.spacingLG) {
            // Top Row: Date label & Partial-day badge
            HStack(alignment: .center, spacing: BrandTheme.spacingSM) {
                Label {
                    Text(report.inclusiveDateRangeLabel)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(BrandTheme.textSecondary)
                } icon: {
                    Image(systemName: "calendar")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(BrandTheme.textSecondary)
                }

                Spacer(minLength: 4)

                if report.includesPartialToday && report.rangePreset == .today {
                    Text("SO FAR")
                        .font(.caption2.weight(.bold))
                        .tracking(0.6)
                        .foregroundStyle(BrandTheme.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(BrandTheme.raisedSurface))
                        .overlay(Capsule().strokeBorder(BrandTheme.divider, lineWidth: 1))
                        .accessibilityLabel("Partial day in progress, activity recorded so far today")
                }
            }

            // Primary Hero Metric: Work / Relax Ratio
            VStack(alignment: .leading, spacing: 6) {
                Text("WORK : RELAX RATIO")
                    .font(BrandTheme.captionFont(size: 11, weight: .bold))
                    .tracking(1.0)
                    .foregroundStyle(BrandTheme.textSecondary)
                    .accessibilityAddTraits(.isHeader)

                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        heroNumberText
                        ratioStatusPill
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        heroNumberText
                        ratioStatusPill
                    }
                }

                Text(subtitleOverride ?? report.ratioExplanation)
                    .font(BrandTheme.captionFont(size: 13, weight: .regular))
                    .foregroundStyle(BrandTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(accessibleRatioSummary)

            // Two-color proportional split bar with non-color icon markers
            TwoColorBalanceBar(
                workMinutes: report.totalWorkMinutes,
                relaxMinutes: report.totalRelaxMinutes
            )

            // Work & Relax Duration Columns
            ViewThatFits(in: .horizontal) {
                HStack(spacing: BrandTheme.spacingMD) {
                    workMetricPanel
                    relaxMetricPanel
                }
                VStack(spacing: BrandTheme.spacingMD) {
                    workMetricPanel
                    relaxMetricPanel
                }
            }

            // Zero-clamping disclosure when negative manual adjustments exceed source duration
            if report.wasWorkClampedAtZero || report.wasRelaxClampedAtZero {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "info.circle.fill")
                        .font(.caption)
                        .foregroundStyle(BrandTheme.relaxNeutral)
                    Text("Total adjusted to 0m while preserving signed manual records.")
                        .font(BrandTheme.captionFont(size: 11))
                        .foregroundStyle(BrandTheme.textSecondary)
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(BrandTheme.raisedSurface)
                )
            }

            // Empty-state action when both Work and Relax are zero
            if report.totalWorkMinutes == 0 && report.totalRelaxMinutes == 0,
               let onTapAddAdjustment {
                HStack(spacing: 10) {
                    Image(systemName: "plus.circle")
                        .foregroundStyle(BrandTheme.workGreen)
                    Text("No activity recorded yet.")
                        .font(BrandTheme.captionFont(size: 12))
                        .foregroundStyle(BrandTheme.textSecondary)
                    Spacer()
                    Button("Log Time") {
                        onTapAddAdjustment()
                    }
                    .font(BrandTheme.captionFont(size: 12, weight: .bold))
                    .foregroundStyle(BrandTheme.midnightFixed)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(BrandTheme.workGreen))
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(BrandTheme.raisedSurface)
                )
            }
        }
        .graphiteCard(padding: 20, cornerRadius: 22)
    }

    private var heroNumberText: some View {
        Text(report.ratioDisplay)
            .font(BrandTheme.roundedMetricFont(size: 56, weight: .bold))
            .foregroundStyle(report.unroundedRatio != nil ? BrandTheme.textPrimary : BrandTheme.textSecondary)
    }

    @ViewBuilder
    private var ratioStatusPill: some View {
        if report.totalWorkMinutes == 0 && report.totalRelaxMinutes == 0 {
            Label("No activity yet", systemImage: "circle.dashed")
                .font(.caption.weight(.semibold))
                .foregroundStyle(BrandTheme.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(BrandTheme.raisedSurface))
        } else if report.totalRelaxMinutes == 0 {
            Label("No relax time recorded", systemImage: "minus.circle")
                .font(.caption.weight(.semibold))
                .foregroundStyle(BrandTheme.relaxNeutral)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(BrandTheme.raisedSurface))
        } else {
            Label("Work / Relax", systemImage: "scalemass.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(BrandTheme.workGreen)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(BrandTheme.raisedSurface))
        }
    }

    private var workMetricPanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: AppCategoryClass.work.symbolName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BrandTheme.workGreen)
                Text(report.includesPartialToday && report.rangePreset == .today ? "Work so far" : "Work time")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BrandTheme.textSecondary)
            }

            Text(DurationFormatting.shortHoursMinutes(minutes: report.totalWorkMinutes))
                .font(BrandTheme.roundedMetricFont(size: 22, weight: .bold))
                .foregroundStyle(BrandTheme.textPrimary)

            if report.calendarDayCount > 1 {
                Text("Avg \(DurationFormatting.shortHoursMinutes(minutes: report.dailyAverageWorkMinutes)) / day")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(BrandTheme.textSecondary)
            }

            if report.manualWorkMinutes != 0 {
                Text("Includes \(DurationFormatting.signedHoursMinutes(minutes: report.manualWorkMinutes)) adjustment")
                    .font(BrandTheme.captionFont(size: 11, weight: .medium).monospacedDigit())
                    .foregroundStyle(BrandTheme.workGreen)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: BrandTheme.controlCornerRadius, style: .continuous)
                .fill(BrandTheme.raisedSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: BrandTheme.controlCornerRadius, style: .continuous)
                .strokeBorder(BrandTheme.divider, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }

    private var relaxMetricPanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: AppCategoryClass.relax.symbolName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BrandTheme.relaxNeutral)
                Text(report.includesPartialToday && report.rangePreset == .today ? "Relax so far" : "Relax time")
                    .font(BrandTheme.captionFont(size: 12, weight: .semibold))
                    .foregroundStyle(BrandTheme.textSecondary)
            }

            Text(DurationFormatting.shortHoursMinutes(minutes: report.totalRelaxMinutes))
                .font(BrandTheme.roundedMetricFont(size: 22, weight: .bold))
                .foregroundStyle(BrandTheme.textPrimary)

            if report.calendarDayCount > 1 {
                Text("Avg \(DurationFormatting.shortHoursMinutes(minutes: report.dailyAverageRelaxMinutes)) / day")
                    .font(BrandTheme.captionFont(size: 11).monospacedDigit())
                    .foregroundStyle(BrandTheme.textSecondary)
            }

            if report.manualRelaxMinutes != 0 {
                Text("Includes \(DurationFormatting.signedHoursMinutes(minutes: report.manualRelaxMinutes)) adjustment")
                    .font(BrandTheme.captionFont(size: 11, weight: .medium).monospacedDigit())
                    .foregroundStyle(BrandTheme.relaxNeutral)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: BrandTheme.controlCornerRadius, style: .continuous)
                .fill(BrandTheme.raisedSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: BrandTheme.controlCornerRadius, style: .continuous)
                .strokeBorder(BrandTheme.divider, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }

    private var accessibleRatioSummary: String {
        let workText = DurationFormatting.accessibleDuration(minutes: report.totalWorkMinutes)
        let relaxText = DurationFormatting.accessibleDuration(minutes: report.totalRelaxMinutes)
        if report.totalWorkMinutes == 0 && report.totalRelaxMinutes == 0 {
            return "Work to relax ratio not available. No activity recorded yet."
        }
        if report.totalRelaxMinutes == 0 {
            return "Work to relax ratio undefined. Work time is \(workText) and relax time is zero minutes."
        }
        return "Work to relax ratio \(report.ratioDisplay). Work time \(workText), relax time \(relaxText)."
    }
}

