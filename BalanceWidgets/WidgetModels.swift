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

public struct WidgetTrendSplitPoint: Identifiable, Codable, Equatable, Sendable {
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
    public var version: Int = 1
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
    public var hourlySplits: [WidgetTrendSplitPoint]
    public var sevenDaySplits: [WidgetTrendSplitPoint]

    public init(
        version: Int = 1,
        lastUpdatedAt: Date? = nil,
        todayDateLabel: String = "Today",
        workMinutes: Int = 0,
        relaxMinutes: Int = 0,
        unclassifiedMinutes: Int = 0,
        ratioFormatted: String = "0.0 : 1",
        privacyMode: WidgetPrivacyMode = .full,
        rangePreference: WidgetRangePreference = .sevenDayTrend,
        isStale: Bool = false,
        isPartial: Bool = false,
        goalHeadline: String? = nil,
        goalDetail: String? = nil,
        isOverGoalWarning: Bool = false,
        hourlySplits: [WidgetTrendSplitPoint] = [],
        sevenDaySplits: [WidgetTrendSplitPoint] = []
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
}

public enum WidgetBridgeStore {
    public static let appGroupIdentifier = "group.com.projectstreak.workrelaxratio"
    public static let snapshotKey = "com.projectstreak.workrelaxratio.widgetSnapshot.v1"

    public static func loadSnapshot() -> WidgetSnapshot {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let groupDefaults = UserDefaults(suiteName: appGroupIdentifier),
           let data = groupDefaults.data(forKey: snapshotKey),
           let snapshot = try? decoder.decode(WidgetSnapshot.self, from: data) {
            return snapshot
        }
        if let data = UserDefaults.standard.data(forKey: snapshotKey),
           let snapshot = try? decoder.decode(WidgetSnapshot.self, from: data) {
            return snapshot
        }
        return WidgetSnapshot(
            lastUpdatedAt: Date(),
            todayDateLabel: "Today",
            workMinutes: 0,
            relaxMinutes: 0,
            ratioFormatted: "0.0 : 1"
        )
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
    public static let midnight = Color(red: 9.0 / 255.0, green: 11.0 / 255.0, blue: 13.0 / 255.0)
    public static let graphite = Color(red: 20.0 / 255.0, green: 24.0 / 255.0, blue: 27.0 / 255.0)
    public static let raised = Color(red: 27.0 / 255.0, green: 32.0 / 255.0, blue: 36.0 / 255.0)
    public static let workGreen = Color(red: 56.0 / 255.0, green: 217.0 / 255.0, blue: 138.0 / 255.0)
    public static let relaxNeutral = Color(red: 170.0 / 255.0, green: 178.0 / 255.0, blue: 184.0 / 255.0)
    public static let textPrimary = Color(red: 244.0 / 255.0, green: 246.0 / 255.0, blue: 247.0 / 255.0)
    public static let textSecondary = Color(red: 152.0 / 255.0, green: 161.0 / 255.0, blue: 168.0 / 255.0)
    public static let alertRed = Color(red: 255.0 / 255.0, green: 90.0 / 255.0, blue: 95.0 / 255.0)
}
