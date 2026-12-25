import WidgetKit
import SwiftUI

@main
struct BalanceWidgetsBundle: WidgetBundle {
    init() {
        FontRegistration.registerFontsIfNeeded()
    }

    @WidgetBundleBuilder
    var body: some Widget {
        BalanceWidget()
    }
}

// MARK: - Timeline Provider

struct BalanceTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> BalanceWidgetEntry {
        BalanceWidgetEntry(date: Date(), snapshot: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (BalanceWidgetEntry) -> Void) {
        let snapshot = LiveWidgetSnapshot.load()
        // Show real data in the gallery too. Sample numbers appear only when the
        // app has never written a snapshot, so a new install still looks complete.
        if context.isPreview && snapshot.workMinutes + snapshot.relaxMinutes == 0 {
            completion(BalanceWidgetEntry(date: Date(), snapshot: .sample))
        } else {
            completion(BalanceWidgetEntry(date: Date(), snapshot: snapshot))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<BalanceWidgetEntry>) -> Void) {
        // Read the shared Screen Time monitor data again for every timeline, so the
        // widget keeps moving while the app is closed. The monitor extension also
        // reloads timelines each time a Work/Relax milestone is reached.
        let now = Date()
        var entries = [BalanceWidgetEntry(date: now, snapshot: LiveWidgetSnapshot.load(now: now))]
        // Roll over at midnight even if WidgetKit grants no reload around then.
        if let midnight = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: now)) {
            entries.append(BalanceWidgetEntry(date: midnight, snapshot: LiveWidgetSnapshot.load(now: midnight)))
        }
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 15, to: now)
            ?? now.addingTimeInterval(900)
        completion(Timeline(entries: entries, policy: .after(nextUpdate)))
    }
}

struct BalanceWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

/// Merges the snapshot the app wrote with the live Screen Time monitor totals
/// while preserving both positive and negative manual adjustments and sharing
/// the same calendar-day freshness rule as the app header.
enum LiveWidgetSnapshot {
    static func load(now: Date = Date(), calendar: Calendar = .current) -> WidgetSnapshot {
        var snapshot = WidgetBridgeStore.loadSnapshot()
        let todayKey = ScreenTimeMonitorBridge.dayKey(for: now, calendar: calendar)
        let live = ScreenTimeMonitorBridge.liveTotals(now: now, calendar: calendar)
        let todayAdjustment = SharedHostConfigBridge.load().adjustmentsByDayKey[todayKey]

        let merged = WidgetLiveMerge.merge(
            input: WidgetLiveMergeInput(
                rawWorkMinutes: snapshot.rawWorkMinutes,
                rawRelaxMinutes: snapshot.rawRelaxMinutes,
                manualWorkAdjustmentMinutes: snapshot.manualWorkAdjustmentMinutes,
                manualRelaxAdjustmentMinutes: snapshot.manualRelaxAdjustmentMinutes,
                lastUpdatedAt: snapshot.lastUpdatedAt,
                todayDateLabel: snapshot.todayDateLabel,
                explicitlyStale: snapshot.isStale,
                allowsLiveScreenTimeOverlay: snapshot.dataSource == "liveScreenTime"
            ),
            liveTotals: live,
            todayAdjustment: todayAdjustment,
            now: now,
            calendar: calendar,
            rollsOverToNewDay: true
        )

        // Yesterday's chart and goal copy do not describe a new day.
        if snapshot.dataSource == "liveScreenTime",
           let previous = snapshot.lastUpdatedAt, !calendar.isDate(previous, inSameDayAs: now) {
            snapshot.hourlySplits = []
            snapshot.unclassifiedMinutes = 0
            snapshot.goalHeadline = nil
            snapshot.goalDetail = nil
            snapshot.isOverGoalWarning = false
        }

        snapshot.rawWorkMinutes = merged.rawWorkMinutes
        snapshot.rawRelaxMinutes = merged.rawRelaxMinutes
        snapshot.manualWorkAdjustmentMinutes = merged.manualWorkAdjustmentMinutes
        snapshot.manualRelaxAdjustmentMinutes = merged.manualRelaxAdjustmentMinutes
        snapshot.workMinutes = merged.workMinutes
        snapshot.relaxMinutes = merged.relaxMinutes
        snapshot.ratioFormatted = merged.ratioFormatted
        snapshot.todayDateLabel = merged.todayDateLabel
        snapshot.lastUpdatedAt = merged.lastUpdatedAt
        snapshot.isStale = merged.isStale
        return snapshot
    }
}

extension WidgetSnapshot {
    var face: WidgetFaceData {
        WidgetFaceData(
            ratioText: ratioFormatted,
            dateLabel: todayDateLabel,
            workMinutes: workMinutes,
            relaxMinutes: relaxMinutes,
            unclassifiedMinutes: unclassifiedMinutes,
            goalHeadline: goalHeadline,
            goalDetail: goalDetail,
            isOverGoalWarning: isOverGoalWarning,
            isStale: showsStaleBadge,
            lastUpdatedAt: lastUpdatedAt,
            scopeLabel: dataSource == "liveScreenTime" ? "This iPhone" : nil,
            hidesValues: privacyMode == .hiddenValues,
            hourly: hourlySplits.map {
                WidgetFaceSplit(id: $0.id, label: $0.label, workMinutes: $0.workMinutes, relaxMinutes: $0.relaxMinutes)
            },
            sevenDay: sevenDaySplits.map {
                WidgetFaceSplit(id: $0.id, label: $0.label, workMinutes: $0.workMinutes, relaxMinutes: $0.relaxMinutes)
            }
        )
    }
}

// MARK: - Widget Configuration

struct BalanceWidget: Widget {
    // Keep the original small-widget kind so a widget already on the Home Screen
    // updates instead of turning into an unavailable placeholder. This kind now
    // offers all three sizes.
    let kind: String = "WorkRelaxSmallWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: BalanceTimelineProvider()) { entry in
            BalanceWidgetEntryView(snapshot: entry.snapshot)
                .containerBackground(BalanceWidgetFaceTheme.background, for: .widget)
                .widgetURL(URL(string: "workrelax://overview"))
        }
        .configurationDisplayName("Balance")
        .description("Your daily Work to Relax ratio. Choose Small, Medium, or Large.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct BalanceWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let snapshot: WidgetSnapshot

    var body: some View {
        switch family {
        case .systemMedium:
            BalanceWidgetMediumFace(face: snapshot.face)
        case .systemLarge:
            BalanceWidgetLargeFace(face: snapshot.face)
        default:
            BalanceWidgetSmallFace(face: snapshot.face)
        }
    }
}
