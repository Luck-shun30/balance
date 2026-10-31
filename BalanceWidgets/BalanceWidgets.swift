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
        VStack(alignment: .leading, spacing: 14) {
            // Header: DAILY RATIO + Sparkle
            HStack {
                Text("DAILY RATIO")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(WidgetTheme.textSecondary)

                Spacer()

                HStack(spacing: 5) {
                    Image(systemName: "sparkle")
                        .font(.caption2)
                        .foregroundStyle(WidgetTheme.workGreen)
                    Text(snapshot.todayDateLabel)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(WidgetTheme.textSecondary)
                }
            }

            // Hero Ratio: large numerals like Onboarding card
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(snapshot.ratioFormatted)
                    .font(.system(size: 46, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(WidgetTheme.textPrimary)

                Text("Work to Relax")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(WidgetTheme.textSecondary)

                Spacer()
            }

            // Two Color Balance Bar
            WidgetBalanceBar(workMinutes: snapshot.workMinutes, relaxMinutes: snapshot.relaxMinutes)

            // Durations Row with Icons
            HStack(spacing: 16) {
                Label("\(DurationFormatting.shortHoursMinutes(minutes: snapshot.workMinutes)) Work", systemImage: "briefcase.fill")
                    .font(.system(size: 13, weight: .semibold).monospacedDigit())
                    .foregroundStyle(WidgetTheme.workGreen)

                Spacer()

                Label("\(DurationFormatting.shortHoursMinutes(minutes: snapshot.relaxMinutes)) Relax", systemImage: "cup.and.saucer.fill")
                    .font(.system(size: 13, weight: .semibold).monospacedDigit())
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

            // Clean Footer
            HStack {
                if snapshot.unclassifiedMinutes > 0 {
                    Label("\(DurationFormatting.shortHoursMinutes(minutes: snapshot.unclassifiedMinutes)) unclassified", systemImage: "questionmark.square.dashed")
                        .font(.system(size: 10, weight: .medium).monospacedDigit())
                        .foregroundStyle(WidgetTheme.relaxNeutral)
                }

                Spacer()

                HStack(spacing: 4) {
                    Image(systemName: snapshot.isStale ? "clock.badge.exclamationmark" : "clock")
                        .font(.system(size: 9))
                    Text(snapshot.isStale ? "Stale • Updated \(DateFormatter.localizedString(from: snapshot.lastUpdatedAt ?? Date(), dateStyle: .none, timeStyle: .short))" : "Updated \(DateFormatter.localizedString(from: snapshot.lastUpdatedAt ?? Date(), dateStyle: .none, timeStyle: .short))")
                        .font(.system(size: 10, weight: .regular).monospacedDigit())
                }
                .foregroundStyle(WidgetTheme.textSecondary)
            }
        }
        .padding(18)
    }
}
