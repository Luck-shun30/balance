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
    public var dataSource: String
    public var todayDateLabel: String
    public var workMinutes: Int
    public var relaxMinutes: Int
    public var rawWorkMinutes: Int
    public var rawRelaxMinutes: Int
    public var manualWorkAdjustmentMinutes: Int
    public var manualRelaxAdjustmentMinutes: Int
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

    public init(
        version: Int = 1,
        lastUpdatedAt: Date? = Date(),
        dataSource: String = "liveScreenTime",
        todayDateLabel: String = "Today",
        workMinutes: Int = 144,
        relaxMinutes: Int = 60,
        rawWorkMinutes: Int? = nil,
        rawRelaxMinutes: Int? = nil,
        manualWorkAdjustmentMinutes: Int = 0,
        manualRelaxAdjustmentMinutes: Int = 0,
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
        self.dataSource = dataSource
        self.todayDateLabel = todayDateLabel
        self.workMinutes = workMinutes
        self.relaxMinutes = relaxMinutes
        self.manualWorkAdjustmentMinutes = manualWorkAdjustmentMinutes
        self.manualRelaxAdjustmentMinutes = manualRelaxAdjustmentMinutes
        self.rawWorkMinutes = rawWorkMinutes ?? max(0, workMinutes - manualWorkAdjustmentMinutes)
        self.rawRelaxMinutes = rawRelaxMinutes ?? max(0, relaxMinutes - manualRelaxAdjustmentMinutes)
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

    /// Stale at render time using the shared calendar-day freshness rule.
    public var showsStaleBadge: Bool {
        guard workMinutes + relaxMinutes > 0 else { return false }
        return DataFreshness.isStale(
            lastUpdatedAt: lastUpdatedAt,
            explicitlyStale: isStale,
            now: Date(),
            calendar: .current
        )
    }

    /// Empty state used until the app writes its first snapshot.
    public static let empty = WidgetSnapshot(
        lastUpdatedAt: nil,
        dataSource: "liveScreenTime",
        workMinutes: 0,
        relaxMinutes: 0,
        rawWorkMinutes: 0,
        rawRelaxMinutes: 0,
        manualWorkAdjustmentMinutes: 0,
        manualRelaxAdjustmentMinutes: 0,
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
        self.dataSource = (try? container.decode(String.self, forKey: .dataSource)) ?? "liveScreenTime"
        self.todayDateLabel = (try? container.decode(String.self, forKey: .todayDateLabel)) ?? "Today"
        let decodedWork = (try? container.decode(Int.self, forKey: .workMinutes)) ?? 0
        let decodedRelax = (try? container.decode(Int.self, forKey: .relaxMinutes)) ?? 0
        let decodedManualWork = (try? container.decode(Int.self, forKey: .manualWorkAdjustmentMinutes)) ?? 0
        let decodedManualRelax = (try? container.decode(Int.self, forKey: .manualRelaxAdjustmentMinutes)) ?? 0
        self.workMinutes = decodedWork
        self.relaxMinutes = decodedRelax
        self.manualWorkAdjustmentMinutes = decodedManualWork
        self.manualRelaxAdjustmentMinutes = decodedManualRelax
        self.rawWorkMinutes = (try? container.decode(Int.self, forKey: .rawWorkMinutes)) ?? max(0, decodedWork - decodedManualWork)
        self.rawRelaxMinutes = (try? container.decode(Int.self, forKey: .rawRelaxMinutes)) ?? max(0, decodedRelax - decodedManualRelax)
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
    }

    private enum CodingKeys: String, CodingKey {
        case version
        case lastUpdatedAt
        case dataSource
        case todayDateLabel
        case workMinutes
        case relaxMinutes
        case rawWorkMinutes
        case rawRelaxMinutes
        case manualWorkAdjustmentMinutes
        case manualRelaxAdjustmentMinutes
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

    /// Reads the snapshot the app writes. The app already merges every synced device and owns
    /// the single ratio calculation, so the widget shows exactly the same numbers as the app.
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


