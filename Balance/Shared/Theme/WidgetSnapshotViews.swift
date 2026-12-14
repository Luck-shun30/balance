import SwiftUI

public struct WorkRelaxSmallWidgetView: View {
    @Environment(\.colorScheme) private var colorScheme
    public let snapshot: WidgetSnapshot
    public var privacyOverride: WidgetPrivacyMode? = nil

    public init(snapshot: WidgetSnapshot, privacyOverride: WidgetPrivacyMode? = nil) {
        self.snapshot = snapshot
        self.privacyOverride = privacyOverride
    }

    private var effectivePrivacy: WidgetPrivacyMode {
        privacyOverride ?? snapshot.privacyMode
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Header
            HStack {
                Text("DAILY RATIO")
                    .font(BrandTheme.captionFont(size: 9, weight: .bold))
                    .tracking(1.0)
                    .foregroundStyle(BrandTheme.textSecondary)
                Spacer()
                if snapshot.showsStaleBadge {
                    Text("STALE")
                        .font(BrandTheme.captionFont(size: 8, weight: .bold))
                        .foregroundStyle(BrandTheme.relaxNeutral)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(BrandTheme.raisedSurface))
                } else {
                    Image(systemName: "sparkle")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(BrandTheme.accentBlue)
                }
            }

            Spacer(minLength: 0)

            // Hero Ratio
            switch effectivePrivacy {
            case .full, .summaryOnly:
                Text(snapshot.ratioFormatted)
                    .font(BrandTheme.roundedMetricFont(size: 30, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            case .hiddenValues:
                HStack(spacing: 5) {
                    Image(systemName: snapshot.isOverGoalWarning ? "exclamationmark.triangle.fill" : "checkmark.seal.fill")
                        .font(.caption)
                        .foregroundStyle(snapshot.isOverGoalWarning ? BrandTheme.alertRed : BrandTheme.workGreen)
                    Text(snapshot.isOverGoalWarning ? "Over Limit" : "On Track")
                        .font(BrandTheme.captionFont(size: 12, weight: .bold))
                        .foregroundStyle(BrandTheme.textPrimary)
                }
            }

            // Proportional Balance Bar
            TwoColorBalanceBar(
                workMinutes: snapshot.workMinutes,
                relaxMinutes: snapshot.relaxMinutes,
                showPercentageLabels: false
            )

            Spacer(minLength: 0)

            // Stats with icons
            HStack(spacing: 6) {
                Label(DurationFormatting.shortHoursMinutes(minutes: snapshot.workMinutes), systemImage: "briefcase.fill")
                    .font(BrandTheme.captionFont(size: 10, weight: .semibold).monospacedDigit())
                    .foregroundStyle(BrandTheme.workGreen)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer()
                Label(DurationFormatting.shortHoursMinutes(minutes: snapshot.relaxMinutes), systemImage: "cup.and.saucer.fill")
                    .font(BrandTheme.captionFont(size: 10, weight: .semibold).monospacedDigit())
                    .foregroundStyle(BrandTheme.relaxNeutral)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(BrandTheme.surfaceGraphite)
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(BrandTheme.cardBorder, lineWidth: 0.8)
        )
    }
}

public struct WorkRelaxMediumWidgetView: View {
    @Environment(\.colorScheme) private var colorScheme
    public let snapshot: WidgetSnapshot
    public var privacyOverride: WidgetPrivacyMode? = nil
    public var rangeOverride: WidgetRangePreference? = nil

    public init(
        snapshot: WidgetSnapshot,
        privacyOverride: WidgetPrivacyMode? = nil,
        rangeOverride: WidgetRangePreference? = nil
    ) {
        self.snapshot = snapshot
        self.privacyOverride = privacyOverride
        self.rangeOverride = rangeOverride
    }

    private var effectivePrivacy: WidgetPrivacyMode {
        privacyOverride ?? snapshot.privacyMode
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Header
            HStack {
                Text("DAILY RATIO • \(snapshot.todayDateLabel.uppercased())")
                    .font(BrandTheme.captionFont(size: 10, weight: .bold))
                    .tracking(1.0)
                    .foregroundStyle(BrandTheme.textSecondary)
                Spacer()
                Image(systemName: "sparkle")
                    .font(.caption2)
                    .foregroundStyle(BrandTheme.accentBlue)
            }

            HStack(alignment: .center, spacing: 18) {
                // Left: Main Ratio & Split
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(effectivePrivacy == .hiddenValues ? "• : •" : snapshot.ratioFormatted)
                            .font(BrandTheme.roundedMetricFont(size: 32, weight: .bold))
                            .foregroundStyle(BrandTheme.textPrimary)

                        Text("Work to Relax")
                            .font(BrandTheme.captionFont(size: 11, weight: .medium))
                            .foregroundStyle(BrandTheme.textSecondary)
                    }

                    TwoColorBalanceBar(
                        workMinutes: snapshot.workMinutes,
                        relaxMinutes: snapshot.relaxMinutes,
                        showPercentageLabels: false
                    )

                    HStack(spacing: 12) {
                        Label(DurationFormatting.shortHoursMinutes(minutes: snapshot.workMinutes), systemImage: "briefcase.fill")
                            .font(BrandTheme.captionFont(size: 11, weight: .semibold).monospacedDigit())
                            .foregroundStyle(BrandTheme.workGreen)
                        Label(DurationFormatting.shortHoursMinutes(minutes: snapshot.relaxMinutes), systemImage: "cup.and.saucer.fill")
                            .font(BrandTheme.captionFont(size: 11, weight: .semibold).monospacedDigit())
                            .foregroundStyle(BrandTheme.relaxNeutral)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                // Right: Target Goal Card or Updated Status
                VStack(alignment: .leading, spacing: 4) {
                    if let headline = snapshot.goalHeadline, let detail = snapshot.goalDetail, effectivePrivacy != .hiddenValues {
                        HStack(spacing: 4) {
                            Image(systemName: snapshot.isOverGoalWarning ? "exclamationmark.triangle.fill" : "target")
                                .font(.caption2)
                                .foregroundStyle(snapshot.isOverGoalWarning ? BrandTheme.alertRed : BrandTheme.workGreen)
                            Text(headline)
                                .font(BrandTheme.captionFont(size: 11, weight: .bold))
                                .foregroundStyle(BrandTheme.textPrimary)
                                .lineLimit(1)
                        }
                        Text(detail)
                            .font(BrandTheme.captionFont(size: 10, weight: .regular))
                            .foregroundStyle(BrandTheme.textSecondary)
                            .lineLimit(2)
                    } else {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.caption2)
                                .foregroundStyle(BrandTheme.workGreen)
                            Text("On Track")
                                .font(BrandTheme.captionFont(size: 11, weight: .bold))
                                .foregroundStyle(BrandTheme.textPrimary)
                        }
                        Text("Balanced focus & rest")
                            .font(BrandTheme.captionFont(size: 10, weight: .regular))
                            .foregroundStyle(BrandTheme.textSecondary)
                    }

                    Spacer(minLength: 0)

                    HStack(spacing: 3) {
                        Image(systemName: "clock")
                            .font(.system(size: 8))
                        Text(updatedLabelText)
                            .font(.system(size: 9).monospacedDigit())
                    }
                    .foregroundStyle(BrandTheme.textSecondary)
                }
                .padding(10)
                .frame(width: 124, height: 74)
                .background(BrandTheme.raisedSurface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(BrandTheme.divider, lineWidth: 1)
                )
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(BrandTheme.surfaceGraphite)
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(BrandTheme.cardBorder, lineWidth: 0.8)
        )
    }

    private var updatedLabelText: String {
        guard let date = snapshot.lastUpdatedAt else { return "No data yet" }
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter.string(from: date)
    }
}

public struct WorkRelaxLargeWidgetView: View {
    @Environment(\.colorScheme) private var colorScheme
    public let snapshot: WidgetSnapshot
    public var privacyOverride: WidgetPrivacyMode? = nil

    public init(snapshot: WidgetSnapshot, privacyOverride: WidgetPrivacyMode? = nil) {
        self.snapshot = snapshot
        self.privacyOverride = privacyOverride
    }

    private var effectivePrivacy: WidgetPrivacyMode {
        privacyOverride ?? snapshot.privacyMode
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header: DAILY RATIO + Sparkle
            HStack {
                Text("DAILY RATIO")
                    .font(BrandTheme.captionFont(size: 11, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(BrandTheme.textSecondary)

                Spacer()

                HStack(spacing: 5) {
                    Image(systemName: "sparkle")
                        .font(.caption2)
                        .foregroundStyle(BrandTheme.accentBlue)
                    Text(snapshot.todayDateLabel)
                        .font(BrandTheme.captionFont(size: 11, weight: .medium))
                        .foregroundStyle(BrandTheme.textSecondary)
                }
            }

            // Hero Ratio: large numerals like Onboarding card
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(effectivePrivacy == .hiddenValues ? "• : •" : snapshot.ratioFormatted)
                    .font(BrandTheme.roundedMetricFont(size: 46, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)

                Text("Work to Relax")
                    .font(BrandTheme.captionFont(size: 13, weight: .medium))
                    .foregroundStyle(BrandTheme.textSecondary)

                Spacer()
            }

            // Two Color Balance Bar
            TwoColorBalanceBar(
                workMinutes: snapshot.workMinutes,
                relaxMinutes: snapshot.relaxMinutes,
                showPercentageLabels: false
            )

            // Durations Row with Icons
            HStack(spacing: BrandTheme.spacingMD) {
                Label("\(DurationFormatting.shortHoursMinutes(minutes: snapshot.workMinutes)) Work", systemImage: "briefcase.fill")
                    .font(BrandTheme.captionFont(size: 13, weight: .semibold).monospacedDigit())
                    .foregroundStyle(BrandTheme.workGreen)

                Spacer()

                Label("\(DurationFormatting.shortHoursMinutes(minutes: snapshot.relaxMinutes)) Relax", systemImage: "cup.and.saucer.fill")
                    .font(BrandTheme.captionFont(size: 13, weight: .semibold).monospacedDigit())
                    .foregroundStyle(BrandTheme.relaxNeutral)
            }

            // Personal Goal Status Card (Uncluttered)
            if let goalHeadline = snapshot.goalHeadline, let goalDetail = snapshot.goalDetail, effectivePrivacy != .hiddenValues {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: snapshot.isOverGoalWarning ? "exclamationmark.triangle.fill" : "target")
                            .font(.caption)
                            .foregroundStyle(snapshot.isOverGoalWarning ? BrandTheme.alertRed : BrandTheme.workGreen)

                        Text(goalHeadline)
                            .font(BrandTheme.captionFont(size: 12, weight: .bold))
                            .foregroundStyle(BrandTheme.textPrimary)

                        Spacer()
                    }

                    Text(goalDetail)
                        .font(BrandTheme.captionFont(size: 11, weight: .regular))
                        .foregroundStyle(BrandTheme.textSecondary)
                        .lineLimit(2)
                }
                .padding(12)
                .background(BrandTheme.raisedSurface)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(BrandTheme.divider, lineWidth: 1)
                )
            }

            Spacer(minLength: 0)

            // Clean Footer
            HStack {
                if snapshot.unclassifiedMinutes > 0 && effectivePrivacy == .full {
                    Label("\(DurationFormatting.shortHoursMinutes(minutes: snapshot.unclassifiedMinutes)) unclassified", systemImage: "questionmark.square.dashed")
                        .font(BrandTheme.captionFont(size: 10, weight: .medium).monospacedDigit())
                        .foregroundStyle(BrandTheme.relaxNeutral)
                }

                Spacer()

                HStack(spacing: 4) {
                    Image(systemName: snapshot.showsStaleBadge ? "clock.badge.exclamationmark" : "clock")
                        .font(.system(size: 9))
                    Text(updatedLabelText)
                        .font(BrandTheme.captionFont(size: 10, weight: .regular).monospacedDigit())
                }
                .foregroundStyle(BrandTheme.textSecondary)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(BrandTheme.surfaceGraphite)
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(BrandTheme.cardBorder, lineWidth: 0.8)
        )
    }

    private var updatedLabelText: String {
        guard let date = snapshot.lastUpdatedAt else { return "No data yet" }
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        let t = formatter.string(from: date)
        return snapshot.showsStaleBadge ? "Stale • \(t)" : "Updated \(t)"
    }
}
