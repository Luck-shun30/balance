import WidgetKit
import SwiftUI

@main
struct BalanceWidgetsBundle: WidgetBundle {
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
        BalanceWidgetEntry(date: Date(), snapshot: WidgetBridgeStore.loadSnapshot())
    }

    func getSnapshot(in context: Context, completion: @escaping (BalanceWidgetEntry) -> Void) {
        let entry = BalanceWidgetEntry(date: Date(), snapshot: WidgetBridgeStore.loadSnapshot())
        completion(entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<BalanceWidgetEntry>) -> Void) {
        let entry = BalanceWidgetEntry(date: Date(), snapshot: WidgetBridgeStore.loadSnapshot())
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 15, to: Date()) ?? Date().addingTimeInterval(900)
        let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
        completion(timeline)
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
        let total = max(1, workMinutes + relaxMinutes)
        let workRatio = CGFloat(workMinutes) / CGFloat(total)

        GeometryReader { geo in
            let w = geo.size.width
            HStack(spacing: 2) {
                if workMinutes > 0 {
                    Capsule()
                        .fill(WidgetTheme.workGreen)
                        .frame(width: max(4, (w - 2) * workRatio))
                }
                if relaxMinutes > 0 {
                    Capsule()
                        .fill(WidgetTheme.relaxNeutral)
                        .frame(maxWidth: .infinity)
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
                Text("WORK : RELAX")
                    .font(.system(size: 9, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(WidgetTheme.textSecondary)
                Spacer()
                if snapshot.isStale {
                    Text("STALE")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(WidgetTheme.relaxNeutral)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(WidgetTheme.raised))
                }
            }

            Spacer(minLength: 0)

            Text(snapshot.ratioFormatted)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(WidgetTheme.textPrimary)

            WidgetBalanceBar(workMinutes: snapshot.workMinutes, relaxMinutes: snapshot.relaxMinutes)

            Spacer(minLength: 0)

            HStack(spacing: 8) {
                HStack(spacing: 3) {
                    Circle().fill(WidgetTheme.workGreen).frame(width: 5, height: 5)
                    Text(DurationFormatting.shortHoursMinutes(minutes: snapshot.workMinutes))
                        .font(.system(size: 10, weight: .medium).monospacedDigit())
                        .foregroundStyle(WidgetTheme.workGreen)
                }
                Spacer()
                HStack(spacing: 3) {
                    Circle().fill(WidgetTheme.relaxNeutral).frame(width: 5, height: 5)
                    Text(DurationFormatting.shortHoursMinutes(minutes: snapshot.relaxMinutes))
                        .font(.system(size: 10, weight: .medium).monospacedDigit())
                        .foregroundStyle(WidgetTheme.relaxNeutral)
                }
            }
        }
        .padding(12)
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
                Text("WORK : RELAX")
                    .font(.system(size: 9, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(WidgetTheme.textSecondary)

                Text(snapshot.ratioFormatted)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(WidgetTheme.textPrimary)

                WidgetBalanceBar(workMinutes: snapshot.workMinutes, relaxMinutes: snapshot.relaxMinutes)

                HStack(spacing: 8) {
                    Label(DurationFormatting.shortHoursMinutes(minutes: snapshot.workMinutes), systemImage: "briefcase.fill")
                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                        .foregroundStyle(WidgetTheme.workGreen)
                    Label(DurationFormatting.shortHoursMinutes(minutes: snapshot.relaxMinutes), systemImage: "cup.and.saucer.fill")
                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                        .foregroundStyle(WidgetTheme.relaxNeutral)
                }

                if let goal = snapshot.goalDetail {
                    Text(goal)
                        .font(.system(size: 9))
                        .foregroundStyle(snapshot.isOverGoalWarning ? WidgetTheme.alertRed : WidgetTheme.textSecondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Right Sparkline Bars
            if !snapshot.sevenDaySplits.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("7-DAY SPLIT")
                        .font(.system(size: 8, weight: .bold))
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
                                    .font(.system(size: 7).monospacedDigit())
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
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("WORK : RELAX RATIO")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(WidgetTheme.workGreen)
                Spacer()
                Text(snapshot.todayDateLabel)
                    .font(.system(size: 10))
                    .foregroundStyle(WidgetTheme.textSecondary)
            }

            HStack(alignment: .firstTextBaseline, spacing: 14) {
                Text(snapshot.ratioFormatted)
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(WidgetTheme.textPrimary)

                VStack(alignment: .leading, spacing: 2) {
                    Label(DurationFormatting.shortHoursMinutes(minutes: snapshot.workMinutes), systemImage: "briefcase.fill")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(WidgetTheme.workGreen)
                    Label(DurationFormatting.shortHoursMinutes(minutes: snapshot.relaxMinutes), systemImage: "cup.and.saucer.fill")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(WidgetTheme.relaxNeutral)
                }
                Spacer()
            }

            WidgetBalanceBar(workMinutes: snapshot.workMinutes, relaxMinutes: snapshot.relaxMinutes)

            if let goal = snapshot.goalHeadline, let detail = snapshot.goalDetail {
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Image(systemName: snapshot.isOverGoalWarning ? "exclamationmark.triangle.fill" : "target")
                            .font(.caption2)
                            .foregroundStyle(snapshot.isOverGoalWarning ? WidgetTheme.alertRed : WidgetTheme.workGreen)
                        Text(goal)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(WidgetTheme.textPrimary)
                    }
                    Text(detail)
                        .font(.system(size: 10))
                        .foregroundStyle(WidgetTheme.textSecondary)
                        .lineLimit(1)
                }
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 8).fill(WidgetTheme.graphite))
            }

            if !snapshot.sevenDaySplits.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("7-DAY TREND")
                        .font(.system(size: 9, weight: .bold))
                        .tracking(0.5)
                        .foregroundStyle(WidgetTheme.textSecondary)

                    HStack(alignment: .bottom, spacing: 6) {
                        let maxM = max(60, snapshot.sevenDaySplits.map { $0.workMinutes + $0.relaxMinutes }.max() ?? 120)
                        ForEach(snapshot.sevenDaySplits.suffix(7)) { d in
                            VStack(spacing: 3) {
                                GeometryReader { geo in
                                    let h = max(6, geo.size.height)
                                    let wH = h * CGFloat(d.workMinutes) / CGFloat(maxM)
                                    let rH = h * CGFloat(d.relaxMinutes) / CGFloat(maxM)
                                    VStack(spacing: 1) {
                                        Spacer(minLength: 0)
                                        if d.relaxMinutes > 0 {
                                            RoundedRectangle(cornerRadius: 2)
                                                .fill(WidgetTheme.relaxNeutral)
                                                .frame(height: max(2, rH))
                                        }
                                        if d.workMinutes > 0 {
                                            RoundedRectangle(cornerRadius: 2)
                                                .fill(WidgetTheme.workGreen)
                                                .frame(height: max(2, wH))
                                        }
                                    }
                                }
                                Text(d.label)
                                    .font(.system(size: 8).monospacedDigit())
                                    .foregroundStyle(WidgetTheme.textSecondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .frame(height: 60)
                }
            }

            Spacer(minLength: 0)

            HStack {
                if snapshot.unclassifiedMinutes > 0 {
                    Text("\(DurationFormatting.shortHoursMinutes(minutes: snapshot.unclassifiedMinutes)) unclassified")
                        .font(.system(size: 9).monospacedDigit())
                        .foregroundStyle(WidgetTheme.relaxNeutral)
                }
                Spacer()
                Text("Updated \(DateFormatter.localizedString(from: snapshot.lastUpdatedAt ?? Date(), dateStyle: .none, timeStyle: .short))")
                    .font(.system(size: 9).monospacedDigit())
                    .foregroundStyle(WidgetTheme.textSecondary)
            }
        }
        .padding(14)
    }
}
