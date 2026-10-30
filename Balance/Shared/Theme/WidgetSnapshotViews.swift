import SwiftUI

public struct WorkRelaxSmallWidgetView: View {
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
        VStack(alignment: .leading, spacing: 8) {
            // Top Header
            HStack {
                Text("WORK / RELAX")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.5)
                    .foregroundStyle(BrandTheme.textSecondaryFixed)
                Spacer()
                if snapshot.isStale {
                    Text("STALE")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(BrandTheme.relaxNeutralFixed)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(BrandTheme.raisedFixed))
                }
            }

            if snapshot.permissionState == .denied && snapshot.dataSource == .liveScreenTime {
                Spacer()
                VStack(alignment: .leading, spacing: 4) {
                    Image(systemName: "lock.shield")
                        .font(.subheadline)
                        .foregroundStyle(BrandTheme.workGreenFixed)
                    Text("Screen Time Access Needed")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrandTheme.textPrimaryFixed)
                    Text("Tap to configure in app.")
                        .font(.caption2)
                        .foregroundStyle(BrandTheme.textSecondaryFixed)
                }
                Spacer()
            } else if snapshot.workMinutes == 0 && snapshot.relaxMinutes == 0 {
                Spacer()
                VStack(alignment: .leading, spacing: 4) {
                    Image(systemName: "sparkles")
                        .font(.subheadline)
                        .foregroundStyle(BrandTheme.workGreenFixed)
                    Text("Open app to get started.")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(BrandTheme.textPrimaryFixed)
                }
                Spacer()
            } else {
                Spacer(minLength: 2)

                // Hero Ratio or Hidden Privacy state
                switch effectivePrivacy {
                case .full, .summaryOnly:
                    Text(snapshot.ratioFormatted)
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(BrandTheme.textPrimaryFixed)

                case .hiddenValues:
                    HStack(spacing: 6) {
                        Image(systemName: snapshot.isOverGoalWarning ? "exclamationmark.triangle.fill" : "checkmark.Seal.fill")
                            .foregroundStyle(snapshot.isOverGoalWarning ? BrandTheme.alertRedFixed : BrandTheme.workGreenFixed)
                        Text(snapshot.isOverGoalWarning ? "Over Ceiling" : "On Track")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(BrandTheme.textPrimaryFixed)
                    }
                }

                // Compact split bar
                TwoColorBalanceBar(
                    workMinutes: snapshot.workMinutes,
                    relaxMinutes: snapshot.relaxMinutes
                )

                Spacer(minLength: 2)

                // Footer Updated Time
                HStack(spacing: 4) {
                    Image(systemName: snapshot.isStale ? "clock.badge.exclamationmark" : "clock")
                        .font(.system(size: 9))
                    Text(updatedLabelText)
                        .font(.system(size: 10).monospacedDigit())
                        .lineLimit(1)
                }
                .foregroundStyle(BrandTheme.textSecondaryFixed)
            }
        }
        .padding(14)
        .background(BrandTheme.midnightFixed)
    }

    private var updatedLabelText: String {
        guard let date = snapshot.lastUpdatedAt else { return "Not updated" }
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        let t = formatter.string(from: date)
        return snapshot.isStale ? "Updated \(t) (Stale)" : "Updated \(t)"
    }
}

public struct WorkRelaxMediumWidgetView: View {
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

    private var effectiveRange: WidgetRangePreference {
        rangeOverride ?? snapshot.rangePreference
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("WORK : RELAX • \(snapshot.todayDateLabel.uppercased())")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.5)
                    .foregroundStyle(BrandTheme.textSecondaryFixed)
                Spacer()
                Text(updatedLabelText)
                    .font(.system(size: 10).monospacedDigit())
                    .foregroundStyle(BrandTheme.textSecondaryFixed)
            }

            if snapshot.workMinutes == 0 && snapshot.relaxMinutes == 0 {
                Spacer()
                HStack(spacing: 10) {
                    Image(systemName: "sparkles")
                        .foregroundStyle(BrandTheme.workGreenFixed)
                    Text("Open app to get started.")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(BrandTheme.textPrimaryFixed)
                }
                Spacer()
            } else {
                HStack(alignment: .center, spacing: 16) {
                    // Left Column: Ratio, Durations & Goal Progress
                    VStack(alignment: .leading, spacing: 6) {
                        switch effectivePrivacy {
                        case .full:
                            Text(snapshot.ratioFormatted)
                                .font(.system(size: 30, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(BrandTheme.textPrimaryFixed)

                            HStack(spacing: 10) {
                                Label(DurationFormatting.shortHoursMinutes(minutes: snapshot.workMinutes), systemImage: "briefcase.fill")
                                    .font(.caption2.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(BrandTheme.workGreenFixed)
                                Label(DurationFormatting.shortHoursMinutes(minutes: snapshot.relaxMinutes), systemImage: "cup.and.saucer.fill")
                                    .font(.caption2.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(BrandTheme.relaxNeutralFixed)
                            }

                        case .summaryOnly:
                            Text(snapshot.ratioFormatted)
                                .font(.system(size: 30, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(BrandTheme.textPrimaryFixed)
                            Text("Durations hidden by privacy mode")
                                .font(.caption2)
                                .foregroundStyle(BrandTheme.textSecondaryFixed)

                        case .hiddenValues:
                            Label(snapshot.isOverGoalWarning ? "Over Limit" : "Balance On Track", systemImage: "eye.slash.fill")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(BrandTheme.workGreenFixed)
                            Text("Values hidden on Home Screen")
                                .font(.caption2)
                                .foregroundStyle(BrandTheme.textSecondaryFixed)
                        }

                        if let goalDetail = snapshot.goalDetail, effectivePrivacy != .hiddenValues {
                            Text(goalDetail)
                                .font(.system(size: 10))
                                .foregroundStyle(snapshot.isOverGoalWarning ? BrandTheme.alertRedFixed : BrandTheme.textSecondaryFixed)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    // Right Column: Compact 7-Day or Hourly Mini Bars
                    if effectivePrivacy == .full {
                        miniSparkBars
                            .frame(width: 120, height: 64)
                    }
                }
            }
        }
        .padding(14)
        .background(BrandTheme.midnightFixed)
    }

    private var miniSparkBars: some View {
        let items = effectiveRange == .sevenDayTrend
            ? Array(snapshot.sevenDaySplits.suffix(7))
            : Array(snapshot.hourlySplits.suffix(7))
        let maxVal = max(30, items.map { $0.workMinutes + $0.relaxMinutes }.max() ?? 60)

        return VStack(alignment: .leading, spacing: 4) {
            Text(effectiveRange == .sevenDayTrend ? "7-Day Split" : "Today Hourly")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(BrandTheme.textSecondaryFixed)

            HStack(alignment: .bottom, spacing: 5) {
                ForEach(items) { bucket in
                    VStack(spacing: 2) {
                        GeometryReader { geo in
                            let h = max(4, geo.size.height)
                            let wH = h * CGFloat(bucket.workMinutes) / CGFloat(maxVal)
                            let rH = h * CGFloat(bucket.relaxMinutes) / CGFloat(maxVal)
                            VStack(spacing: 1) {
                                Spacer(minLength: 0)
                                if bucket.relaxMinutes > 0 {
                                    RoundedRectangle(cornerRadius: 2)
                                        .fill(BrandTheme.relaxNeutralFixed)
                                        .frame(height: max(2, rH))
                                }
                                if bucket.workMinutes > 0 {
                                    RoundedRectangle(cornerRadius: 2)
                                        .fill(BrandTheme.workGreenFixed)
                                        .frame(height: max(2, wH))
                                }
                            }
                        }
                        Text(String(bucket.label.prefix(3)))
                            .font(.system(size: 8).monospacedDigit())
                            .foregroundStyle(BrandTheme.textSecondaryFixed)
                            .lineLimit(1)
                    }
                }
            }
        }
    }

    private var updatedLabelText: String {
        guard let date = snapshot.lastUpdatedAt else { return "Not updated" }
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        let t = formatter.string(from: date)
        return snapshot.isStale ? "Stale • \(t)" : "Updated \(t)"
    }
}

public struct WorkRelaxLargeWidgetView: View {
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
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                Label("Work / Relax Ratio", systemImage: "scalemass.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(BrandTheme.workGreenFixed)
                Spacer()
                Text(snapshot.todayDateLabel)
                    .font(.caption2)
                    .foregroundStyle(BrandTheme.textSecondaryFixed)
            }

            // Primary Today Summary
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                Text(effectivePrivacy == .hiddenValues ? "• : •" : snapshot.ratioFormatted)
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(BrandTheme.textPrimaryFixed)

                if effectivePrivacy == .full {
                    VStack(alignment: .leading, spacing: 2) {
                        Label("Work: \(DurationFormatting.shortHoursMinutes(minutes: snapshot.workMinutes))", systemImage: "briefcase.fill")
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(BrandTheme.workGreenFixed)
                        Label("Relax: \(DurationFormatting.shortHoursMinutes(minutes: snapshot.relaxMinutes))", systemImage: "cup.and.saucer.fill")
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(BrandTheme.relaxNeutralFixed)
                    }
                }
                Spacer()
            }

            TwoColorBalanceBar(
                workMinutes: snapshot.workMinutes,
                relaxMinutes: snapshot.relaxMinutes
            )

            // Goal Status Row
            if let goalHeadline = snapshot.goalHeadline, let goalDetail = snapshot.goalDetail {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Image(systemName: snapshot.isOverGoalWarning ? "exclamationmark.triangle.fill" : "target")
                            .font(.caption2)
                            .foregroundStyle(snapshot.isOverGoalWarning ? BrandTheme.alertRedFixed : BrandTheme.workGreenFixed)
                        Text(goalHeadline)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(BrandTheme.textPrimaryFixed)
                        Spacer()
                    }
                    Text(goalDetail)
                        .font(.caption2)
                        .foregroundStyle(BrandTheme.textSecondaryFixed)
                        .lineLimit(2)
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(BrandTheme.graphiteFixed)
                )
            }

            // 7-Day Trend Section
            if effectivePrivacy == .full && !snapshot.sevenDaySplits.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("7-DAY WORK / RELAX TREND")
                        .font(.system(size: 9, weight: .bold))
                        .tracking(0.5)
                        .foregroundStyle(BrandTheme.textSecondaryFixed)

                    HStack(alignment: .bottom, spacing: 8) {
                        let maxMins = max(60, snapshot.sevenDaySplits.map { $0.workMinutes + $0.relaxMinutes }.max() ?? 120)
                        ForEach(snapshot.sevenDaySplits.suffix(7)) { day in
                            VStack(spacing: 4) {
                                GeometryReader { geo in
                                    let h = max(8, geo.size.height)
                                    let wH = h * CGFloat(day.workMinutes) / CGFloat(maxMins)
                                    let rH = h * CGFloat(day.relaxMinutes) / CGFloat(maxMins)
                                    VStack(spacing: 2) {
                                        Spacer(minLength: 0)
                                        if day.relaxMinutes > 0 {
                                            RoundedRectangle(cornerRadius: 3)
                                                .fill(BrandTheme.relaxNeutralFixed)
                                                .frame(height: max(3, rH))
                                        }
                                        if day.workMinutes > 0 {
                                            RoundedRectangle(cornerRadius: 3)
                                                .fill(BrandTheme.workGreenFixed)
                                                .frame(height: max(3, wH))
                                        }
                                    }
                                }
                                Text(day.label)
                                    .font(.system(size: 9).monospacedDigit())
                                    .foregroundStyle(BrandTheme.textSecondaryFixed)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .frame(height: 68)
                }
            }

            Spacer(minLength: 0)

            // Footer: Unclassified & Stale Status
            HStack {
                if snapshot.unclassifiedMinutes > 0 && effectivePrivacy == .full {
                    Label("\(DurationFormatting.shortHoursMinutes(minutes: snapshot.unclassifiedMinutes)) unclassified", systemImage: "questionmark.square.dashed")
                        .font(.system(size: 10).monospacedDigit())
                        .foregroundStyle(BrandTheme.relaxNeutralFixed)
                }
                Spacer()
                Text(updatedLabelText)
                    .font(.system(size: 10).monospacedDigit())
                    .foregroundStyle(BrandTheme.textSecondaryFixed)
            }
        }
        .padding(16)
        .background(BrandTheme.midnightFixed)
    }

    private var updatedLabelText: String {
        guard let date = snapshot.lastUpdatedAt else { return "Not updated yet" }
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        let t = formatter.string(from: date)
        return snapshot.isStale ? "Updated \(t) • Stale" : "Updated \(t)"
    }
}
