import Foundation
import SwiftUI

// MARK: - Shared Widget Models for Home Screen Widgets

public enum WidgetPrivacyMode: String, Codable, CaseIterable, Sendable {
    case full
    case summaryOnly
    case hiddenValues
}

public enum WidgetRangePreference: String, Codable, CaseIterable, Sendable {
    case todayHourly
    case sevenDayTrend
}

public struct WidgetCompactBucket: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let label: String
    public let workMinutes: Int
    public let relaxMinutes: Int

    public init(id: String, label: String, workMinutes: Int, relaxMinutes: Int) {
        self.id = id
        self.label = label
        self.workMinutes = workMinutes
        self.relaxMinutes = relaxMinutes
    }
}

public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public var version: Int
    public var lastUpdatedAt: Date?
    public var todayDateLabel: String
    public var workMinutes: Int
    public var relaxMinutes: Int
    public var unclassifiedMinutes: Int
    public var ratioFormatted: String
    public var privacyMode: WidgetPrivacyMode
    public var rangePreference: WidgetRangePreference
    public var isStale: Bool
    public var isPartial: Bool
    public var goalHeadline: String?
    public var goalDetail: String?
    public var isOverGoalWarning: Bool
    public var hourlySplits: [WidgetCompactBucket]
    public var sevenDaySplits: [WidgetCompactBucket]
    public var baseline: WidgetTotalsBaseline?
    /// Set when the widget is drawn, never stored: part of the time came from monitor steps.
    public var isApproximate: Bool = false

    public init(
        version: Int = 1,
        lastUpdatedAt: Date? = Date(),
        todayDateLabel: String = "Today",
        workMinutes: Int = 144,
        relaxMinutes: Int = 60,
        unclassifiedMinutes: Int = 18,
        ratioFormatted: String = "2.4 : 1",
        privacyMode: WidgetPrivacyMode = .full,
        rangePreference: WidgetRangePreference = .sevenDayTrend,
        isStale: Bool = false,
        isPartial: Bool = false,
        goalHeadline: String? = "Daily Work Target",
        goalDetail: String? = "36m left to reach 3h target",
        isOverGoalWarning: Bool = false,
        hourlySplits: [WidgetCompactBucket] = [],
        sevenDaySplits: [WidgetCompactBucket] = []
    ) {
        self.version = version
        self.lastUpdatedAt = lastUpdatedAt
        self.todayDateLabel = todayDateLabel
        self.workMinutes = workMinutes
        self.relaxMinutes = relaxMinutes
        self.unclassifiedMinutes = unclassifiedMinutes
        self.ratioFormatted = ratioFormatted
        self.privacyMode = privacyMode
        self.rangePreference = rangePreference
        self.isStale = isStale
        self.isPartial = isPartial
        self.goalHeadline = goalHeadline
        self.goalDetail = goalDetail
        self.isOverGoalWarning = isOverGoalWarning
        self.hourlySplits = hourlySplits
        self.sevenDaySplits = sevenDaySplits
    }

    public static let sample = WidgetSnapshot(
        version: 1,
        lastUpdatedAt: Date(),
        todayDateLabel: "Today",
        workMinutes: 144, // 2h 24m
        relaxMinutes: 60,  // 1h 00m
        unclassifiedMinutes: 18,
        ratioFormatted: "2.4 : 1",
        privacyMode: .full,
        rangePreference: .todayHourly,
        isStale: false,
        isPartial: false,
        goalHeadline: "Daily Work Target",
        goalDetail: "42m left to reach 3h 06m target",
        isOverGoalWarning: false,
        hourlySplits: [
            WidgetCompactBucket(id: "h8", label: "8a", workMinutes: 30, relaxMinutes: 0),
            WidgetCompactBucket(id: "h9", label: "9a", workMinutes: 28, relaxMinutes: 12),
            WidgetCompactBucket(id: "h10", label: "10a", workMinutes: 32, relaxMinutes: 0),
            WidgetCompactBucket(id: "h11", label: "11a", workMinutes: 21, relaxMinutes: 0),
            WidgetCompactBucket(id: "h12", label: "12p", workMinutes: 0, relaxMinutes: 36),
            WidgetCompactBucket(id: "h13", label: "1p", workMinutes: 0, relaxMinutes: 0),
            WidgetCompactBucket(id: "h14", label: "2p", workMinutes: 18, relaxMinutes: 0),
            WidgetCompactBucket(id: "h18", label: "6p", workMinutes: 0, relaxMinutes: 18),
            WidgetCompactBucket(id: "h20", label: "8p", workMinutes: 0, relaxMinutes: 12)
        ],
        sevenDaySplits: [
            WidgetCompactBucket(id: "d1", label: "M", workMinutes: 144, relaxMinutes: 60),
            WidgetCompactBucket(id: "d2", label: "T", workMinutes: 156, relaxMinutes: 65),
            WidgetCompactBucket(id: "d3", label: "W", workMinutes: 138, relaxMinutes: 58),
            WidgetCompactBucket(id: "d4", label: "T", workMinutes: 162, relaxMinutes: 70),
            WidgetCompactBucket(id: "d5", label: "F", workMinutes: 140, relaxMinutes: 62),
            WidgetCompactBucket(id: "d6", label: "S", workMinutes: 80, relaxMinutes: 110),
            WidgetCompactBucket(id: "d7", label: "S", workMinutes: 144, relaxMinutes: 60)
        ]
    )

    /// Stale at render time: a snapshot written on an earlier day is not today's ratio,
    /// even before the app has a chance to rewrite it.
    public var showsStaleBadge: Bool {
        guard workMinutes + relaxMinutes > 0 else { return false }
        if isStale { return true }
        guard let lastUpdatedAt else { return false }
        return !Calendar.current.isDateInToday(lastUpdatedAt)
    }

    /// Empty state used until the app writes its first snapshot.
    public static let empty = WidgetSnapshot(
        workMinutes: 0,
        relaxMinutes: 0,
        unclassifiedMinutes: 0,
        ratioFormatted: "—",
        goalHeadline: nil,
        goalDetail: nil,
        hourlySplits: [],
        sevenDaySplits: []
    )

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.version = (try? container.decode(Int.self, forKey: .version)) ?? 1
        self.lastUpdatedAt = try? container.decode(Date.self, forKey: .lastUpdatedAt)
        self.todayDateLabel = (try? container.decode(String.self, forKey: .todayDateLabel)) ?? "Today"
        self.workMinutes = (try? container.decode(Int.self, forKey: .workMinutes)) ?? 0
        self.relaxMinutes = (try? container.decode(Int.self, forKey: .relaxMinutes)) ?? 0
        self.unclassifiedMinutes = (try? container.decode(Int.self, forKey: .unclassifiedMinutes)) ?? 0
        self.ratioFormatted = (try? container.decode(String.self, forKey: .ratioFormatted)) ?? "—"
        self.privacyMode = (try? container.decode(WidgetPrivacyMode.self, forKey: .privacyMode)) ?? .full
        self.rangePreference = (try? container.decode(WidgetRangePreference.self, forKey: .rangePreference)) ?? .todayHourly
        self.isStale = (try? container.decode(Bool.self, forKey: .isStale)) ?? false
        self.isPartial = (try? container.decode(Bool.self, forKey: .isPartial)) ?? false
        self.goalHeadline = try? container.decode(String.self, forKey: .goalHeadline)
        self.goalDetail = try? container.decode(String.self, forKey: .goalDetail)
        self.isOverGoalWarning = (try? container.decode(Bool.self, forKey: .isOverGoalWarning)) ?? false
        self.hourlySplits = (try? container.decode([WidgetCompactBucket].self, forKey: .hourlySplits)) ?? []
        self.sevenDaySplits = (try? container.decode([WidgetCompactBucket].self, forKey: .sevenDaySplits)) ?? []
        self.baseline = try? container.decode(WidgetTotalsBaseline.self, forKey: .baseline)
    }

    private enum CodingKeys: String, CodingKey {
        case version
        case lastUpdatedAt
        case todayDateLabel
        case workMinutes
        case relaxMinutes
        case unclassifiedMinutes
        case ratioFormatted
        case privacyMode
        case rangePreference
        case isStale
        case isPartial
        case goalHeadline
        case goalDetail
        case isOverGoalWarning
        case hourlySplits
        case sevenDaySplits
        case baseline
    }

    /// The snapshot to draw at `date`: the app's numbers plus any minutes the background
    /// monitor recorded since, and a fresh start on a day the app has not been opened.
    public func resolved(
        at date: Date,
        monitorLog: MonitorDailyLog?,
        hostConfig: SharedHostConfigPayload,
        calendar: Calendar = .current
    ) -> WidgetSnapshot {
        var copy = self
        guard let baseline, let live = WidgetLiveTotalsResolver.resolve(
            baseline: baseline,
            snapshotUpdatedAt: lastUpdatedAt,
            monitorLog: monitorLog,
            adjustmentsByDayKey: hostConfig.adjustmentsByDayKey,
            at: date,
            calendar: calendar
        ) else {
            if let lastUpdatedAt, !calendar.isDate(lastUpdatedAt, inSameDayAs: date) {
                copy.isStale = true
            }
            return copy
        }

        copy.workMinutes = live.workMinutes
        copy.relaxMinutes = live.relaxMinutes
        copy.ratioFormatted = live.ratioDisplay
        copy.lastUpdatedAt = live.updatedAt
        copy.isApproximate = live.isApproximate
        copy.isStale = false

        if live.isNewDay {
            copy.unclassifiedMinutes = 0
            copy.hourlySplits = []
            let formatter = DateFormatter()
            formatter.calendar = calendar
            formatter.timeZone = calendar.timeZone
            formatter.dateFormat = "EEE, MMM d"
            copy.todayDateLabel = formatter.string(from: date)
        }

        // The app writes its first active goal into the snapshot, and the same list here.
        if goalHeadline != nil, let goal = hostConfig.activeGoals.first {
            copy.goalDetail = SharedGoalCopy.detail(
                typeRaw: goal.typeRaw,
                targetMinutes: goal.targetMinutes,
                minRatio: goal.minRatio,
                maxRatio: goal.maxRatio,
                workMinutes: live.workMinutes,
                relaxMinutes: live.relaxMinutes,
                ratio: live.unroundedRatio
            )
            copy.isOverGoalWarning = goal.typeRaw == SharedGoalCopy.relaxCeilingType
                && live.relaxMinutes > max(1, goal.targetMinutes)
        }

        if !sevenDaySplits.isEmpty {
            let today = ScreenTimeMonitorBridge.dayKey(for: date, calendar: calendar)
            copy.sevenDaySplits = WidgetLiveTotalsResolver.lastSevenDays(endingAt: date, calendar: calendar).map { day in
                let saved = sevenDaySplits.first { $0.id == day.dayKey }
                return WidgetCompactBucket(
                    id: day.dayKey,
                    label: day.label,
                    workMinutes: day.dayKey == today ? live.workMinutes : saved?.workMinutes ?? 0,
                    relaxMinutes: day.dayKey == today ? live.relaxMinutes : saved?.relaxMinutes ?? 0
                )
            }
        }
        return copy
    }
}

public enum WidgetBridgeStore {
    public static let appGroupIdentifier = "group.com.projectstreak.balance.dev"
    public static let snapshotKey = "com.projectstreak.workrelaxratio.widgetSnapshot.v1"
    public static let snapshotFileName = "widget_snapshot.json"

    private static var simulatorSharedFileURL: URL {
        URL(fileURLWithPath: "/tmp/com.projectstreak.balance.widget_snapshot.json")
    }

    private static var sharedContainerFileURL: URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroupIdentifier)?
            .appendingPathComponent(snapshotFileName)
    }

    /// The snapshots to draw at `dates`, each brought up to date from the background monitor.
    public static func displaySnapshots(at dates: [Date]) -> [WidgetSnapshot] {
        let snapshot = loadSnapshot()
        let log = ScreenTimeMonitorBridge.loadLog()
        let config = SharedHostConfigBridge.load()
        return dates.map { snapshot.resolved(at: $0, monitorLog: log, hostConfig: config) }
    }

    /// Reads the snapshot as the app last wrote it.
    public static func loadSnapshot() -> WidgetSnapshot {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        // 1. Try Shared Container File
        if let fileURL = sharedContainerFileURL,
           let data = try? Data(contentsOf: fileURL),
           let snapshot = try? decoder.decode(WidgetSnapshot.self, from: data) {
            return snapshot
        }

        // 2. Try Simulator Shared File
        if let data = try? Data(contentsOf: simulatorSharedFileURL),
           let snapshot = try? decoder.decode(WidgetSnapshot.self, from: data) {
            return snapshot
        }

        // 3. Try App Group UserDefaults
        if let groupDefaults = UserDefaults(suiteName: appGroupIdentifier),
           let data = groupDefaults.data(forKey: snapshotKey),
           let snapshot = try? decoder.decode(WidgetSnapshot.self, from: data) {
            return snapshot
        }

        // 4. Try Standard UserDefaults
        if let data = UserDefaults.standard.data(forKey: snapshotKey),
           let snapshot = try? decoder.decode(WidgetSnapshot.self, from: data) {
            return snapshot
        }

        // 5. No snapshot yet: show an honest empty state, never demo numbers
        return WidgetSnapshot.empty
    }
}

public enum DurationFormatting {
    public static func shortHoursMinutes(minutes: Int) -> String {
        let absMins = abs(minutes)
        let hrs = absMins / 60
        let rem = absMins % 60
        if hrs == 0 { return "\(rem)m" }
        if rem == 0 { return "\(hrs)h" }
        return "\(hrs)h \(rem)m"
    }
}

public enum WidgetTheme {
    public static let midnight = Color.black
    public static let raised = Color(red: 28.0 / 255.0, green: 28.0 / 255.0, blue: 30.0 / 255.0)
    public static let workGreen = Color(red: 48.0 / 255.0, green: 209.0 / 255.0, blue: 88.0 / 255.0)
    /// Relax stays neutral. Red is reserved for a goal warning, same as the app.
    public static let relaxNeutral = Color(red: 142.0 / 255.0, green: 142.0 / 255.0, blue: 147.0 / 255.0)
    public static let textPrimary = Color.white
    public static let textSecondary = Color(red: 160.0 / 255.0, green: 165.0 / 255.0, blue: 175.0 / 255.0)
    public static let cardBorder = Color.white.opacity(0.12)
    public static let alertRed = Color(red: 255.0 / 255.0, green: 69.0 / 255.0, blue: 58.0 / 255.0)
}
