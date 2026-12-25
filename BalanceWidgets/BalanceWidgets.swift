import WidgetKit
import SwiftUI

@main
struct BalanceWidgetsBundle: WidgetBundle {
    init() {
        FontRegistration.registerFontsIfNeeded()
    }

    @WidgetBundleBuilder
    var body: some Widget {
        WorkRelaxSmallWidget()
        WorkRelaxMediumWidget()
        WorkRelaxLargeWidget()
    }
}

// MARK: - Timeline Provider

struct BalanceTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> BalanceWidgetEntry {
        BalanceWidgetEntry(date: Date(), snapshot: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (BalanceWidgetEntry) -> Void) {
        if context.isPreview {
            completion(BalanceWidgetEntry(date: Date(), snapshot: .sample))
        } else {
            completion(entries(at: [Date()])[0])
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<BalanceWidgetEntry>) -> Void) {
        let now = Date()
        var dates = [now]
        // Clears yesterday's totals at midnight even if nothing wakes the widget.
        if let midnight = Calendar.current.nextDate(
            after: now,
            matching: DateComponents(hour: 0, minute: 0, second: 0),
            matchingPolicy: .nextTime
        ) {
            dates.append(midnight)
        }
        // The monitor extension asks for a reload at each milestone. This hourly reload is only
        // a fallback, so it leaves most of WidgetKit's daily budget for those.
        let timeline = Timeline(entries: entries(at: dates), policy: .after(now.addingTimeInterval(3600)))
        completion(timeline)
    }

    private func entries(at dates: [Date]) -> [BalanceWidgetEntry] {
        zip(dates, WidgetBridgeStore.displaySnapshots(at: dates)).map {
            BalanceWidgetEntry(date: $0, snapshot: $1)
        }
    }
}

struct BalanceWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

// MARK: - Two-Color Balance Bar

struct WidgetBalanceBar: View {
    let workMinutes: Int
    let relaxMinutes: Int

    var body: some View {
        GeometryReader { geo in
            let total = workMinutes + relaxMinutes
            let width = geo.size.width

            if total == 0 {
                Capsule().fill(WidgetTheme.cardBorder)
            } else {
                let spacing: CGFloat = (workMinutes > 0 && relaxMinutes > 0) ? 2 : 0
                let available = max(0, width - spacing)

                HStack(spacing: spacing) {
                    if workMinutes > 0 {
                        Capsule()
                            .fill(WidgetTheme.workGreen)
                            .frame(width: max(4, available * CGFloat(workMinutes) / CGFloat(total)))
                    }
                    if relaxMinutes > 0 {
                        Capsule()
                            .fill(WidgetTheme.relaxNeutral)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .frame(height: 5)
    }
}

// MARK: - Small Widget

struct WorkRelaxSmallWidget: Widget {
    let kind: String = "WorkRelaxSmallWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: BalanceTimelineProvider()) { entry in
            SmallWidgetView(snapshot: entry.snapshot)
                .containerBackground(WidgetTheme.midnight, for: .widget)
        }
        .configurationDisplayName("Balance")
        .description("Your daily Work to Relax ratio.")
        .supportedFamilies([.systemSmall])
    }
}

struct SmallWidgetView: View {
    let snapshot: WidgetSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("DAILY RATIO")
                    .font(Font.custom("Inter-Bold", size: 9))
                    .tracking(1.0)
                    .foregroundStyle(WidgetTheme.textSecondary)
                Spacer()
                if snapshot.showsStaleBadge || snapshot.isApproximate {
                    Text(snapshot.showsStaleBadge ? "STALE" : "APPROX")
                        .accessibilityLabel(snapshot.showsStaleBadge ? "Stale" : "Approximate. Open Balance for the full report.")
                        .font(Font.custom("Inter-Bold", size: 8))
                        .foregroundStyle(WidgetTheme.relaxNeutral)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(WidgetTheme.raised))
                }
            }

            Spacer(minLength: 0)

            Text(snapshot.ratioFormatted)
                .font(Font.custom("BarlowCondensed-Bold", size: 32))
                .monospacedDigit()
                .foregroundStyle(WidgetTheme.textPrimary)

            WidgetBalanceBar(workMinutes: snapshot.workMinutes, relaxMinutes: snapshot.relaxMinutes)

            Spacer(minLength: 0)

            HStack(spacing: 8) {
                Text("W \(DurationFormatting.shortHoursMinutes(minutes: snapshot.workMinutes))")
                    .font(Font.custom("Inter-SemiBold", size: 10).monospacedDigit())
                    .foregroundStyle(WidgetTheme.workGreen)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer()
                Text("R \(DurationFormatting.shortHoursMinutes(minutes: snapshot.relaxMinutes))")
                    .font(Font.custom("Inter-SemiBold", size: 10).monospacedDigit())
                    .foregroundStyle(WidgetTheme.relaxNeutral)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
        .padding(12)
        .widgetURL(URL(string: "workrelax://overview"))
    }
}

// MARK: - Medium Widget

struct WorkRelaxMediumWidget: Widget {
    let kind: String = "WorkRelaxMediumWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: BalanceTimelineProvider()) { entry in
            MediumWidgetView(snapshot: entry.snapshot)
                .containerBackground(WidgetTheme.midnight, for: .widget)
        }
        .configurationDisplayName("Balance (Trends)")
        .description("Daily ratio with 7-day trend history.")
        .supportedFamilies([.systemMedium])
    }
}

struct MediumWidgetView: View {
    let snapshot: WidgetSnapshot

    var body: some View {
        HStack(spacing: 16) {
            // Left Hero
            VStack(alignment: .leading, spacing: 6) {
                Text("DAILY RATIO • \(snapshot.todayDateLabel.uppercased())")
                    .font(Font.custom("Inter-Bold", size: 9))
                    .tracking(1.0)
                    .foregroundStyle(WidgetTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                Text(snapshot.ratioFormatted)
                    .font(Font.custom("BarlowCondensed-Bold", size: 34))
                    .monospacedDigit()
                    .foregroundStyle(WidgetTheme.textPrimary)

                WidgetBalanceBar(workMinutes: snapshot.workMinutes, relaxMinutes: snapshot.relaxMinutes)

                HStack(spacing: 8) {
                    Label(DurationFormatting.shortHoursMinutes(minutes: snapshot.workMinutes), systemImage: "briefcase.fill")
                        .font(Font.custom("Inter-SemiBold", size: 10).monospacedDigit())
                        .foregroundStyle(WidgetTheme.workGreen)
                    Label(DurationFormatting.shortHoursMinutes(minutes: snapshot.relaxMinutes), systemImage: "cup.and.saucer.fill")
                        .font(Font.custom("Inter-SemiBold", size: 10).monospacedDigit())
                        .foregroundStyle(WidgetTheme.relaxNeutral)
                }

                if snapshot.isApproximate {
                    Text("Approximate. Full report in app.")
                        .font(Font.custom("Inter-Medium", size: 9))
                        .foregroundStyle(WidgetTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                if let goal = snapshot.goalDetail {
                    Text(goal)
                        .font(Font.custom("Inter-Medium", size: 9))
                        .foregroundStyle(snapshot.isOverGoalWarning ? WidgetTheme.alertRed : WidgetTheme.textSecondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Right Sparkline Bars
            if !snapshot.sevenDaySplits.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("7-DAY SPLIT")
                        .font(Font.custom("Inter-Bold", size: 8))
                        .tracking(0.5)
                        .foregroundStyle(WidgetTheme.textSecondary)

                    HStack(alignment: .bottom, spacing: 5) {
                        let maxVal = max(30, snapshot.sevenDaySplits.map { $0.workMinutes + $0.relaxMinutes }.max() ?? 60)
                        ForEach(snapshot.sevenDaySplits.suffix(7)) { pt in
                            VStack(spacing: 2) {
                                GeometryReader { geo in
                                    let h = max(4, geo.size.height)
                                    let wH = h * CGFloat(pt.workMinutes) / CGFloat(maxVal)
                                    let rH = h * CGFloat(pt.relaxMinutes) / CGFloat(maxVal)
                                    VStack(spacing: 1) {
                                        Spacer(minLength: 0)
                                        if pt.relaxMinutes > 0 {
                                            RoundedRectangle(cornerRadius: 1.5)
                                                .fill(WidgetTheme.relaxNeutral)
                                                .frame(height: max(2, rH))
                                        }
                                        if pt.workMinutes > 0 {
                                            RoundedRectangle(cornerRadius: 1.5)
                                                .fill(WidgetTheme.workGreen)
                                                .frame(height: max(2, wH))
                                        }
                                    }
                                }
                                Text(String(pt.label.prefix(2)))
                                    .font(Font.custom("Inter-SemiBold", size: 7).monospacedDigit())
                                    .foregroundStyle(WidgetTheme.textSecondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
                .frame(width: 110, height: 68)
            }
        }
        .padding(14)
        .widgetURL(URL(string: "workrelax://overview"))
    }
}

// MARK: - Large Widget

struct WorkRelaxLargeWidget: Widget {
    let kind: String = "WorkRelaxLargeWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: BalanceTimelineProvider()) { entry in
            LargeWidgetView(snapshot: entry.snapshot)
                .containerBackground(WidgetTheme.midnight, for: .widget)
        }
        .configurationDisplayName("Balance (Overview)")
        .description("Comprehensive Work / Relax dashboard.")
        .supportedFamilies([.systemLarge])
    }
}

struct LargeWidgetView: View {
    let snapshot: WidgetSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header: DAILY RATIO + Sparkle
            HStack {
                Text("DAILY RATIO")
                    .font(Font.custom("Inter-Bold", size: 11))
                    .tracking(1.2)
                    .foregroundStyle(WidgetTheme.textSecondary)

                Spacer()

                Text(snapshot.todayDateLabel)
                    .font(Font.custom("Inter-Medium", size: 11))
                    .foregroundStyle(WidgetTheme.textSecondary)
            }

            // Hero Ratio: large Barlow Condensed numerals
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(snapshot.ratioFormatted)
                    .font(Font.custom("BarlowCondensed-Bold", size: 48))
                    .monospacedDigit()
                    .foregroundStyle(WidgetTheme.textPrimary)

                Text("Work to Relax")
                    .font(Font.custom("Inter-Medium", size: 13))
                    .foregroundStyle(WidgetTheme.textSecondary)

                Spacer()
            }

            // Two Color Balance Bar
            WidgetBalanceBar(workMinutes: snapshot.workMinutes, relaxMinutes: snapshot.relaxMinutes)

            // Durations Row with Icons
            HStack(spacing: 16) {
                Label("\(DurationFormatting.shortHoursMinutes(minutes: snapshot.workMinutes)) Work", systemImage: "briefcase.fill")
                    .font(Font.custom("Inter-SemiBold", size: 13).monospacedDigit())
                    .foregroundStyle(WidgetTheme.workGreen)

                Spacer()

                Label("\(DurationFormatting.shortHoursMinutes(minutes: snapshot.relaxMinutes)) Relax", systemImage: "cup.and.saucer.fill")
                    .font(Font.custom("Inter-SemiBold", size: 13).monospacedDigit())
                    .foregroundStyle(WidgetTheme.relaxNeutral)
            }

            // Personal Goal Status Card (Uncluttered)
            if let goalHeadline = snapshot.goalHeadline, let goalDetail = snapshot.goalDetail {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: snapshot.isOverGoalWarning ? "exclamationmark.triangle.fill" : "target")
                            .font(.caption)
                            .foregroundStyle(snapshot.isOverGoalWarning ? WidgetTheme.alertRed : WidgetTheme.workGreen)

                        Text(goalHeadline)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(WidgetTheme.textPrimary)

                        Spacer()
                    }

                    Text(goalDetail)
                        .font(.system(size: 11, weight: .regular))
                        .foregroundStyle(WidgetTheme.textSecondary)
                        .lineLimit(2)
                }
                .padding(12)
                .background(WidgetTheme.raised)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

            Spacer(minLength: 0)

            if snapshot.isApproximate {
                Text("Approximate: iOS sends Screen Time here in steps. Open Balance for the full report.")
                    .font(.system(size: 10, weight: .regular))
                    .foregroundStyle(WidgetTheme.textSecondary)
                    .lineLimit(2)
            }

            // Clean Footer
            HStack {
                if snapshot.unclassifiedMinutes > 0 {
                    Label("\(DurationFormatting.shortHoursMinutes(minutes: snapshot.unclassifiedMinutes)) other", systemImage: "square.grid.2x2.fill")
                        .font(.system(size: 10, weight: .medium).monospacedDigit())
                        .foregroundStyle(WidgetTheme.relaxNeutral)
                }

                Spacer()

                HStack(spacing: 4) {
                    Image(systemName: snapshot.showsStaleBadge ? "clock.badge.exclamationmark" : "clock")
                        .font(.system(size: 9))
                    Text(updatedLabelText)
                        .font(.system(size: 10, weight: .regular).monospacedDigit())
                }
                .foregroundStyle(WidgetTheme.textSecondary)
            }
        }
        .padding(18)
        .widgetURL(URL(string: "workrelax://overview"))
    }

    private var updatedLabelText: String {
        guard let date = snapshot.lastUpdatedAt else { return "No data yet" }
        let time = DateFormatter.localizedString(from: date, dateStyle: .none, timeStyle: .short)
        return snapshot.showsStaleBadge ? "Stale • Updated \(time)" : "Updated \(time)"
    }
}
