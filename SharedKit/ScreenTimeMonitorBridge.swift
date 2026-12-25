import notify
import os
import Foundation
import SwiftUI

// MARK: - Shared App Group Constants & Monitor Data Bridge

public enum ScreenTimeSharedConstants {
    public static let appGroupIdentifier = "group.com.projectstreak.balance.dev"

    public static let workSelectionKey = "com.projectstreak.workrelaxratio.familySelection.work.v2"
    public static let relaxSelectionKey = "com.projectstreak.workrelaxratio.familySelection.relax.v2"
    public static let excludedSelectionKey = "com.projectstreak.workrelaxratio.familySelection.excluded.v2"

    public static let monitorLogFileName = "monitor_daily_log_v1.json"
    public static let monitorLogDefaultsKey = "com.projectstreak.workrelaxratio.monitorDailyLog.v1"
    public static let widgetReloadThrottleFileName = "widget_reload_throttle_v1.json"
    public static let widgetReloadThrottleDefaultsKey = "com.projectstreak.workrelaxratio.widgetReloadThrottle.v1"
    public static let monitorDiagnosticsFileName = "monitor_schedule_diagnostics_v1.json"
    public static let monitorDiagnosticsDefaultsKey = "com.projectstreak.workrelaxratio.monitorDiagnostics.v1"

    public static let legacyDailyActivityName = "com.projectstreak.balance.dailyBalance"
    public static let workDailyActivityName = "com.projectstreak.balance.dailyWorkBalance"
    public static let relaxDailyActivityName = "com.projectstreak.balance.dailyRelaxBalance"
    public static let workDailyActivityNames: [String] = [
        workDailyActivityName,
        "com.projectstreak.balance.dailyWorkBalance.t2",
        "com.projectstreak.balance.dailyWorkBalance.t3"
    ]
    public static let relaxDailyActivityNames: [String] = [
        relaxDailyActivityName,
        "com.projectstreak.balance.dailyRelaxBalance.t2",
        "com.projectstreak.balance.dailyRelaxBalance.t3"
    ]
    public static let reportContextName = "com.projectstreak.workrelaxratio.dailyOverview"
    /// Same reports, used where no floating tab bar covers the sheet's bottom
    /// edge. They tell the extension to drop the empty strip it keeps clear.
    public static let reportFlushContextName = "com.projectstreak.workrelaxratio.dailyOverviewFlush"
    public static let appClassesContextName = "com.projectstreak.workrelaxratio.appClasses"
    public static let fullReportContextName = "com.projectstreak.workrelaxratio.dailyFullReport"
    public static let fullReportFlushContextName = "com.projectstreak.workrelaxratio.dailyFullReportFlush"
    public static let trendsDistributionContextName = "com.projectstreak.workrelaxratio.trendsDistribution"
    public static let trendsWorkDistributionContextName = "com.projectstreak.workrelaxratio.trendsWorkDistribution"
    public static let trendsRelaxDistributionContextName = "com.projectstreak.workrelaxratio.trendsRelaxDistribution"
    public static let trendsFullDistributionContextName = "com.projectstreak.workrelaxratio.trendsFullDistribution"
    public static let roleOverridesKey = "com.projectstreak.workrelaxratio.reportRoleOverrides.v1"
    public static let selectionsUpdatedNotificationName = "com.projectstreak.balance.selectionsUpdated"
    public static let multiDeviceSnapshotsFileName = "multi_device_snapshots_v1.json"
    public static let multiDeviceSnapshotsDefaultsKey = "com.projectstreak.workrelaxratio.multiDeviceSnapshots.v1"
    public static let hostConfigDefaultsKey = "com.projectstreak.workrelaxratio.hostConfig.v1"

    /// Split across 3 schedules per side so each schedule stays within Apple's
    /// 20-event DeviceActivityCenter cap while giving 5-minute resolution up to
    /// 3 hours and 10–30 minute steps up to 10 hours.
    public static let monitoringMilestoneTiers: [[Int]] = [
        [1, 2, 3, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55, 60, 65, 70, 75, 80, 85],
        [90, 95, 100, 105, 110, 115, 120, 125, 130, 135, 140, 145, 150, 155, 160, 165, 170, 175, 180, 190],
        [200, 210, 220, 230, 240, 250, 260, 270, 280, 290, 300, 315, 330, 345, 360, 390, 420, 480, 540, 600]
    ]

    public static var monitoringMilestonesMinutes: [Int] {
        monitoringMilestoneTiers.flatMap { $0 }
    }
}

public enum MonitorSampleKind: String, Codable, Sendable {
    case work
    case relax
}

public struct MonitorMilestoneEvent: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let dayKey: String
    public let kind: MonitorSampleKind
    public let cumulativeMinutes: Int
    public let deltaMinutes: Int
    public let recordedAt: Date

    public init(
        id: String,
        dayKey: String,
        kind: MonitorSampleKind,
        cumulativeMinutes: Int,
        deltaMinutes: Int,
        recordedAt: Date
    ) {
        self.id = id
        self.dayKey = dayKey
        self.kind = kind
        self.cumulativeMinutes = cumulativeMinutes
        self.deltaMinutes = deltaMinutes
        self.recordedAt = recordedAt
    }
}

public struct MonitorDailyLog: Codable, Equatable, Sendable {
    public var dayKey: String
    public var highestWorkMinutes: Int
    public var highestRelaxMinutes: Int
    public var lastUpdatedAt: Date
    public var events: [MonitorMilestoneEvent]

    public init(
        dayKey: String,
        highestWorkMinutes: Int = 0,
        highestRelaxMinutes: Int = 0,
        lastUpdatedAt: Date = Date(),
        events: [MonitorMilestoneEvent] = []
    ) {
        self.dayKey = dayKey
        self.highestWorkMinutes = highestWorkMinutes
        self.highestRelaxMinutes = highestRelaxMinutes
        self.lastUpdatedAt = lastUpdatedAt
        self.events = events
    }
}

public enum ScreenTimeMonitorBridge {
    public static var defaultContainerDirectoryURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: ScreenTimeSharedConstants.appGroupIdentifier)
    }

    /// Hour bucket for a Screen Time segment, taken from the segment start time.
    public static func hourIndex(for date: Date, calendar: Calendar = .current) -> Int {
        max(0, min(23, calendar.component(.hour, from: date)))
    }

    public static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", comps.year ?? 2026, comps.month ?? 1, comps.day ?? 1)
    }

    public static func parseEventName(_ rawName: String) -> (MonitorSampleKind, Int)? {
        let kind: MonitorSampleKind
        let suffixPart: Substring
        if rawName.hasPrefix("work_") {
            kind = .work
            suffixPart = rawName.dropFirst("work_".count)
        } else if rawName.hasPrefix("relax_") {
            kind = .relax
            suffixPart = rawName.dropFirst("relax_".count)
        } else {
            return nil
        }

        guard suffixPart.hasSuffix("m"),
              let minutes = Int(suffixPart.dropLast()),
              minutes > 0 else {
            return nil
        }
        return (kind, minutes)
    }

    public static func loadLog(from directoryURL: URL? = defaultContainerDirectoryURL) -> MonitorDailyLog? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let isDefault = (directoryURL == defaultContainerDirectoryURL)

        if let directoryURL {
            let fileURL = directoryURL.appendingPathComponent(ScreenTimeSharedConstants.monitorLogFileName)
            if let data = try? Data(contentsOf: fileURL),
               let log = try? decoder.decode(MonitorDailyLog.self, from: data) {
                return log
            }
            if !isDefault {
                return nil
            }
        }
        if isDefault,
           let groupDefaults = UserDefaults(suiteName: ScreenTimeSharedConstants.appGroupIdentifier),
           let data = groupDefaults.data(forKey: ScreenTimeSharedConstants.monitorLogDefaultsKey),
           let log = try? decoder.decode(MonitorDailyLog.self, from: data) {
            return log
        }
        return nil
    }

    @discardableResult
    public static func recordIntervalStart(
        at date: Date = Date(),
        calendar: Calendar = .current,
        in directoryURL: URL? = defaultContainerDirectoryURL
    ) -> MonitorDailyLog? {
        guard let directoryURL else { return nil }
        let currentDay = dayKey(for: date, calendar: calendar)
        if let existing = loadLog(from: directoryURL), existing.dayKey == currentDay {
            return existing
        }
        let fresh = MonitorDailyLog(
            dayKey: currentDay,
            highestWorkMinutes: 0,
            highestRelaxMinutes: 0,
            lastUpdatedAt: date,
            events: []
        )
        saveLog(fresh, to: directoryURL)
        return fresh
    }

    /// Resets today's cumulative monitor watermarks when the user changes their
    /// Work/Relax app selections so `includesPastActivity` recalculates cleanly
    /// instead of remaining stuck at a removed app's earlier high watermark.
    @discardableResult
    public static func resetTodayLog(
        at date: Date = Date(),
        calendar: Calendar = .current,
        in directoryURL: URL? = defaultContainerDirectoryURL
    ) -> MonitorDailyLog? {
        guard let directoryURL else { return nil }
        let currentDay = dayKey(for: date, calendar: calendar)
        let fresh = MonitorDailyLog(
            dayKey: currentDay,
            highestWorkMinutes: 0,
            highestRelaxMinutes: 0,
            lastUpdatedAt: date,
            events: []
        )
        saveLog(fresh, to: directoryURL)
        return fresh
    }

    @discardableResult
    public static func recordThresholdReached(
        eventName: String,
        at date: Date = Date(),
        calendar: Calendar = .current,
        in directoryURL: URL? = defaultContainerDirectoryURL
    ) -> MonitorDailyLog? {
        recordThresholdReachedWithOutcome(
            eventName: eventName,
            at: date,
            calendar: calendar,
            in: directoryURL
        )?.log
    }

    public static func recordThresholdReachedWithOutcome(
        eventName: String,
        at date: Date = Date(),
        calendar: Calendar = .current,
        in directoryURL: URL? = defaultContainerDirectoryURL
    ) -> (log: MonitorDailyLog, didAdvance: Bool)? {
        guard let directoryURL,
              let (kind, cumulativeMinutes) = parseEventName(eventName) else {
            return nil
        }

        let currentDay = dayKey(for: date, calendar: calendar)
        var log = loadLog(from: directoryURL) ?? MonitorDailyLog(dayKey: currentDay, lastUpdatedAt: date)

        // Reset counters seamlessly on a new calendar day
        if log.dayKey != currentDay {
            log = MonitorDailyLog(dayKey: currentDay, lastUpdatedAt: date)
        }

        let previousHighest: Int = switch kind {
        case .work: log.highestWorkMinutes
        case .relax: log.highestRelaxMinutes
        }

        guard cumulativeMinutes > previousHighest else {
            return (log, false)
        }

        let delta = cumulativeMinutes - previousHighest
        let eventID = "\(currentDay)_\(kind.rawValue)_\(cumulativeMinutes)"

        if !log.events.contains(where: { $0.id == eventID }) {
            let entry = MonitorMilestoneEvent(
                id: eventID,
                dayKey: currentDay,
                kind: kind,
                cumulativeMinutes: cumulativeMinutes,
                deltaMinutes: delta,
                recordedAt: date
            )
            log.events.append(entry)
        }

        switch kind {
        case .work:
            log.highestWorkMinutes = cumulativeMinutes
        case .relax:
            log.highestRelaxMinutes = cumulativeMinutes
        }
        log.lastUpdatedAt = date

        saveLog(log, to: directoryURL)
        return (log, true)
    }

    private static func saveLog(_ log: MonitorDailyLog, to directoryURL: URL) {
        let fileURL = directoryURL.appendingPathComponent(ScreenTimeSharedConstants.monitorLogFileName)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(log) else { return }
        try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        try? data.write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        if directoryURL == defaultContainerDirectoryURL,
           let groupDefaults = UserDefaults(suiteName: ScreenTimeSharedConstants.appGroupIdentifier) {
            groupDefaults.set(data, forKey: ScreenTimeSharedConstants.monitorLogDefaultsKey)
            groupDefaults.synchronize()
        }
    }
}

// MARK: - Multi-Device Screen Time Totals & Hourly Rhythm Bridge

public struct SyncedReportAppItem: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let displayName: String
    public let deviceLabel: String
    public let roleRawValue: String
    public let durationSeconds: Int

    public init(
        id: String,
        displayName: String,
        deviceLabel: String,
        roleRawValue: String,
        durationSeconds: Int
    ) {
        self.id = id
        self.displayName = displayName
        self.deviceLabel = deviceLabel
        self.roleRawValue = roleRawValue
        self.durationSeconds = durationSeconds
    }
}

public struct MultiDeviceDailyReportSnapshot: Codable, Equatable, Sendable {
    public var dayKey: String
    public var updatedAt: Date
    public var totalWorkSeconds: Int
    public var totalRelaxSeconds: Int
    public var totalOtherSeconds: Int
    public var hourlyWorkSeconds: [Int]
    public var hourlyRelaxSeconds: [Int]
    public var deviceNames: [String]
    public var topItems: [SyncedReportAppItem]

    public init(
        dayKey: String,
        updatedAt: Date = Date(),
        totalWorkSeconds: Int,
        totalRelaxSeconds: Int,
        totalOtherSeconds: Int,
        hourlyWorkSeconds: [Int],
        hourlyRelaxSeconds: [Int],
        deviceNames: [String],
        topItems: [SyncedReportAppItem]
    ) {
        self.dayKey = dayKey
        self.updatedAt = updatedAt
        self.totalWorkSeconds = totalWorkSeconds
        self.totalRelaxSeconds = totalRelaxSeconds
        self.totalOtherSeconds = totalOtherSeconds
        self.hourlyWorkSeconds = hourlyWorkSeconds.count == 24 ? hourlyWorkSeconds : Array(repeating: 0, count: 24)
        self.hourlyRelaxSeconds = hourlyRelaxSeconds.count == 24 ? hourlyRelaxSeconds : Array(repeating: 0, count: 24)
        self.deviceNames = deviceNames
        self.topItems = topItems
    }
}

/// Splits one app's seconds into work and relax shares.
/// A split percent is the share of that app's time that counts as Work (0...100).
public enum WorkSplitMath {
    public static func fractions(isWorkRole: Bool, percent: Double?) -> (work: Double, relax: Double) {
        guard let percent else { return isWorkRole ? (1, 0) : (0, 1) }
        let share = min(100.0, max(0.0, percent)) / 100.0
        return (share, 1.0 - share)
    }
}

/// The role an app's time has before a Split Time share is applied.
public enum SplitRole {
    case work
    case relax
    case unclassified
}

/// Split-aware builders used by the report surfaces and the app's saved totals.
/// Each surface has its own entry point so a test can pin it.
/// Seconds are allocated with one rule: work = round(seconds × work share),
/// relax = seconds − work. A split therefore always adds up to the full seconds.
public enum SplitSurfaceMath {
    public struct Entry {
        public let seconds: Double
        public let role: SplitRole
        public let workSplitPercent: Double?
        public let hourlySeconds: [Int]

        public init(
            seconds: Double,
            role: SplitRole,
            workSplitPercent: Double?,
            hourlySeconds: [Int] = []
        ) {
            self.seconds = seconds
            self.role = role
            self.workSplitPercent = workSplitPercent
            self.hourlySeconds = hourlySeconds
        }
    }

    /// Whole-second allocation for one value. Matches the app engine's `allocateSeconds`.
    public static func allocation(
        seconds: Int,
        role: SplitRole,
        workSplitPercent: Double?
    ) -> (work: Int, relax: Int) {
        guard seconds > 0, role != .unclassified else { return (0, 0) }
        let share = WorkSplitMath.fractions(isWorkRole: role == .work, percent: workSplitPercent)
        let work = Int((Double(seconds) * share.work).rounded())
        return (work, seconds - work)
    }

    /// Totals behind the Overview dial.
    public static func dialTotals(
        _ entries: [Entry],
        adjustmentWorkSeconds: Double = 0,
        adjustmentRelaxSeconds: Double = 0
    ) -> (work: Double, relax: Double) {
        totals(entries, adjustmentWorkSeconds, adjustmentRelaxSeconds)
    }

    /// Totals behind the Trends dial for the selected window.
    public static func trendsTotals(
        _ entries: [Entry],
        adjustmentWorkSeconds: Double = 0,
        adjustmentRelaxSeconds: Double = 0
    ) -> (work: Double, relax: Double) {
        totals(entries, adjustmentWorkSeconds, adjustmentRelaxSeconds)
    }

    /// The 24 hour bars. Each hour is allocated whole seconds, so work + relax = the hour's seconds.
    public static func hourlyBars(_ entries: [Entry]) -> (work: [Int], relax: [Int]) {
        var work = Array(repeating: 0, count: 24)
        var relax = Array(repeating: 0, count: 24)
        for entry in entries {
            for hour in 0..<min(24, entry.hourlySeconds.count) {
                let parts = allocation(
                    seconds: entry.hourlySeconds[hour],
                    role: entry.role,
                    workSplitPercent: entry.workSplitPercent
                )
                work[hour] += parts.work
                relax[hour] += parts.relax
            }
        }
        return (work, relax)
    }

    private static func totals(
        _ entries: [Entry],
        _ adjustmentWorkSeconds: Double,
        _ adjustmentRelaxSeconds: Double
    ) -> (work: Double, relax: Double) {
        var work: Double = 0
        var relax: Double = 0
        for entry in entries {
            let seconds = max(0, Int(entry.seconds.rounded()))
            let parts = allocation(seconds: seconds, role: entry.role, workSplitPercent: entry.workSplitPercent)
            work += Double(parts.work)
            relax += Double(parts.relax)
        }
        return (max(0, work + adjustmentWorkSeconds), max(0, relax + adjustmentRelaxSeconds))
    }
}

public enum MultiDeviceReportBridge {
    public static func loadAllSnapshots(
        from directoryURL: URL? = ScreenTimeMonitorBridge.defaultContainerDirectoryURL
    ) -> [String: MultiDeviceDailyReportSnapshot] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let isDefaultContainer = (directoryURL == ScreenTimeMonitorBridge.defaultContainerDirectoryURL)

        if let directoryURL {
            let fileURL = directoryURL.appendingPathComponent(ScreenTimeSharedConstants.multiDeviceSnapshotsFileName)
            if let data = try? Data(contentsOf: fileURL),
               let map = try? decoder.decode([String: MultiDeviceDailyReportSnapshot].self, from: data) {
                return map
            }
            if !isDefaultContainer {
                return [:]
            }
        }

        if isDefaultContainer,
           let groupDefaults = UserDefaults(suiteName: ScreenTimeSharedConstants.appGroupIdentifier),
           let data = groupDefaults.data(forKey: ScreenTimeSharedConstants.multiDeviceSnapshotsDefaultsKey),
           let map = try? decoder.decode([String: MultiDeviceDailyReportSnapshot].self, from: data) {
            return map
        }

        return [:]
    }

    public static func loadSnapshot(
        forDayKey dayKey: String,
        from directoryURL: URL? = ScreenTimeMonitorBridge.defaultContainerDirectoryURL
    ) -> MultiDeviceDailyReportSnapshot? {
        loadAllSnapshots(from: directoryURL)[dayKey]
    }

    public static func saveSnapshot(
        _ snapshot: MultiDeviceDailyReportSnapshot,
        in directoryURL: URL? = ScreenTimeMonitorBridge.defaultContainerDirectoryURL
    ) {
        var existing = loadAllSnapshots(from: directoryURL)
        existing[snapshot.dayKey] = snapshot

        // Retain at most 30 recent day snapshots
        if existing.count > 30 {
            let sortedKeys = existing.keys.sorted(by: >)
            let keepKeys = Set(sortedKeys.prefix(30))
            existing = existing.filter { keepKeys.contains($0.key) }
        }

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(existing) else { return }

        if let directoryURL {
            let fileURL = directoryURL.appendingPathComponent(ScreenTimeSharedConstants.multiDeviceSnapshotsFileName)
            try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
            try? data.write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }

        if directoryURL == ScreenTimeMonitorBridge.defaultContainerDirectoryURL,
           let groupDefaults = UserDefaults(suiteName: ScreenTimeSharedConstants.appGroupIdentifier) {
            groupDefaults.set(data, forKey: ScreenTimeSharedConstants.multiDeviceSnapshotsDefaultsKey)
        }

    }

    public static func saveRoleOverrideFromHostApp(stableKey: String, roleRawValue: String) {
        if let groupDefaults = UserDefaults(suiteName: ScreenTimeSharedConstants.appGroupIdentifier) {
            var groupDict = (groupDefaults.dictionary(forKey: ScreenTimeSharedConstants.roleOverridesKey) as? [String: String]) ?? [:]
            groupDict[stableKey] = roleRawValue
            groupDefaults.set(groupDict, forKey: ScreenTimeSharedConstants.roleOverridesKey)
        }

        var standardDict = (UserDefaults.standard.dictionary(forKey: ScreenTimeSharedConstants.roleOverridesKey) as? [String: String]) ?? [:]
        standardDict[stableKey] = roleRawValue
        UserDefaults.standard.set(standardDict, forKey: ScreenTimeSharedConstants.roleOverridesKey)

        let center = CFNotificationCenterGetDarwinNotifyCenter()
        CFNotificationCenterPostNotification(
            center,
            CFNotificationName(ScreenTimeSharedConstants.selectionsUpdatedNotificationName as CFString),
            nil,
            nil,
            true
        )
    }
}

// MARK: - Host App -> Activity Report Configuration Bridge (One-Way Allowed App Group Sync)

public struct SharedDayAdjustment: Codable, Equatable, Sendable {
    public var workSeconds: Int
    public var relaxSeconds: Int

    public init(workSeconds: Int = 0, relaxSeconds: Int = 0) {
        self.workSeconds = workSeconds
        self.relaxSeconds = relaxSeconds
    }
}

public struct SharedGoalConfig: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var typeRaw: String
    public var targetMinutes: Int
    public var minRatio: Double
    public var maxRatio: Double

    public init(
        id: String,
        typeRaw: String,
        targetMinutes: Int,
        minRatio: Double,
        maxRatio: Double
    ) {
        self.id = id
        self.typeRaw = typeRaw
        self.targetMinutes = targetMinutes
        self.minRatio = minRatio
        self.maxRatio = maxRatio
    }
}

public struct SharedHostConfigPayload: Codable, Equatable, Sendable {
    public var updatedAt: Date
    public var adjustmentsByDayKey: [String: SharedDayAdjustment]
    public var activeGoals: [SharedGoalConfig]
    public var preferredChartStyleRaw: String
    /// Share of each app's time that counts as Work, 0...100. Keyed by stable token ID.
    public var appWorkSplits: [String: Double]?
    public var hapticsEnabled: Bool?

    public init(
        updatedAt: Date = Date(),
        adjustmentsByDayKey: [String: SharedDayAdjustment] = [:],
        activeGoals: [SharedGoalConfig] = [],
        preferredChartStyleRaw: String = "bars",
        appWorkSplits: [String: Double]? = nil,
        hapticsEnabled: Bool? = true
    ) {
        self.updatedAt = updatedAt
        self.adjustmentsByDayKey = adjustmentsByDayKey
        self.activeGoals = activeGoals
        self.preferredChartStyleRaw = preferredChartStyleRaw
        self.appWorkSplits = appWorkSplits
        self.hapticsEnabled = hapticsEnabled
    }
}

// MARK: - App class list filtering (shared by the report extension and unit tests)

/// One row of the App Classes list, reduced to what search and filtering need.
/// The class list is rendered inside the report extension, where the real names live,
/// so this filter runs in that same process.
public struct AppClassListEntry: Equatable, Sendable {
    public var stableKey: String
    public var name: String
    /// "Work", "Relax" or "Other".
    public var role: String

    public init(stableKey: String, name: String, role: String) {
        self.stableKey = stableKey
        self.name = name
        self.role = role
    }
}

public enum AppClassListFilter {
    /// The only mapping from a report row to a searchable entry. A unit test drives it
    /// with the fields the report supplies (real name in `displayTitleHint`), so a
    /// change that stops feeding real names fails that test.
    public static func entries(
        from rows: [(stableKey: String, displayTitleHint: String, role: String)]
    ) -> [AppClassListEntry] {
        rows.map {
            AppClassListEntry(stableKey: $0.stableKey, name: $0.displayTitleHint, role: $0.role)
        }
    }

    public static func normalize(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// `role` nil means All. The query matches the real app name, case-insensitive.
    public static func filter(
        _ entries: [AppClassListEntry],
        query: String,
        role: String?
    ) -> [AppClassListEntry] {
        let needle = normalize(query)
        return entries.filter { entry in
            let roleMatches = role == nil || entry.role == role
            let nameMatches = needle.isEmpty || normalize(entry.name).contains(needle)
            return roleMatches && nameMatches
        }
    }
}

public enum SharedHostConfigBridge {
    /// Saves one app's Work/Relax split. `nil` clears the split.
    public static func setAppWorkSplit(stableKey: String, workPercent: Double?) {
        var payload = load()
        var splits = payload.appWorkSplits ?? [:]
        if let workPercent {
            splits[stableKey] = min(100.0, max(0.0, workPercent))
        } else {
            splits.removeValue(forKey: stableKey)
        }
        payload.appWorkSplits = splits
        payload.updatedAt = Date()
        save(payload)
    }

    // App names are resolved inside the report extension. Nothing is copied across
    // processes: on device the extension cannot write the App Group container.

    public static func save(_ payload: SharedHostConfigPayload) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(payload) else { return }

        if let groupDefaults = UserDefaults(suiteName: ScreenTimeSharedConstants.appGroupIdentifier) {
            groupDefaults.set(data, forKey: ScreenTimeSharedConstants.hostConfigDefaultsKey)
        }
        UserDefaults.standard.set(data, forKey: ScreenTimeSharedConstants.hostConfigDefaultsKey)
    }

    public static func load() -> SharedHostConfigPayload {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        if let groupDefaults = UserDefaults(suiteName: ScreenTimeSharedConstants.appGroupIdentifier),
           let data = groupDefaults.data(forKey: ScreenTimeSharedConstants.hostConfigDefaultsKey),
           let decoded = try? decoder.decode(SharedHostConfigPayload.self, from: data) {
            return decoded
        }

        if let data = UserDefaults.standard.data(forKey: ScreenTimeSharedConstants.hostConfigDefaultsKey),
           let decoded = try? decoder.decode(SharedHostConfigPayload.self, from: data) {
            return decoded
        }

        return SharedHostConfigPayload()
    }
}

// MARK: - Report Sheet Dismissal (app -> extension)

/// The classify/split sheet is presented by the report extension, so the host
/// cannot close it directly. When a bottom-bar button is chosen, the host
/// advances this shared token and the report view closes its own sheet.
public enum ReportSheetSignal {
    private static let dismissTokenKey = "com.projectstreak.workrelaxratio.reportSheetDismissToken"

    /// How often the report extension checks for a dismiss request.
    public static let pollInterval: TimeInterval = 0.12

    /// How long the host waits before opening Log Session. It must exceed
    /// `pollInterval`, so the report sheet closes before the app sheet opens.
    public static let logSessionDelay: TimeInterval = 0.4

    private static let defaults = UserDefaults(suiteName: ScreenTimeSharedConstants.appGroupIdentifier)

    public static func requestDismiss() {
        guard let defaults else { return }
        defaults.set(defaults.integer(forKey: dismissTokenKey) + 1, forKey: dismissTokenKey)
        defaults.synchronize()
    }

    public static func dismissToken() -> Int {
        guard let defaults else { return 0 }
        defaults.synchronize()
        return defaults.integer(forKey: dismissTokenKey)
    }
}

// MARK: - Widget Reload Throttling & Monitor Schedule Diagnostics

public struct WidgetReloadThrottleState: Codable, Equatable, Sendable {
    public var dayKey: String
    public var lastReloadAt: Date
    public var lastReloadTotalMinutes: Int
    public var reloadsToday: Int

    public init(dayKey: String, lastReloadAt: Date, lastReloadTotalMinutes: Int, reloadsToday: Int) {
        self.dayKey = dayKey
        self.lastReloadAt = lastReloadAt
        self.lastReloadTotalMinutes = lastReloadTotalMinutes
        self.reloadsToday = reloadsToday
    }
}

public enum WidgetReloadThrottle {
    public static let defaultMinimumInterval: TimeInterval = 120
    public static let defaultCatchUpJumpMinutes: Int = 15
    public static let defaultCatchUpMinimumInterval: TimeInterval = 1.5
    public static let defaultMaxReloadsPerDay: Int = 45

    public static func loadState(
        from directoryURL: URL? = ScreenTimeMonitorBridge.defaultContainerDirectoryURL
    ) -> WidgetReloadThrottleState? {
        guard let directoryURL else { return nil }
        let fileURL = directoryURL.appendingPathComponent(ScreenTimeSharedConstants.widgetReloadThrottleFileName)
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(WidgetReloadThrottleState.self, from: data)
    }

    /// Decides whether `BalanceDeviceMonitorExtension` should call
    /// `WidgetCenter.shared.reloadAllTimelines()` now and records the decision
    /// when allowed. Collapses rapid catch-up milestone bursts while allowing
    /// one trailing catch-up reload once the burst settles and enforcing a daily cap.
    public static func shouldReload(
        now: Date = Date(),
        totalMinutes: Int,
        minimumInterval: TimeInterval = defaultMinimumInterval,
        catchUpJumpMinutes: Int = defaultCatchUpJumpMinutes,
        catchUpMinimumInterval: TimeInterval = defaultCatchUpMinimumInterval,
        maxReloadsPerDay: Int = defaultMaxReloadsPerDay,
        calendar: Calendar = .current,
        in directoryURL: URL? = ScreenTimeMonitorBridge.defaultContainerDirectoryURL
    ) -> Bool {
        let todayKey = ScreenTimeMonitorBridge.dayKey(for: now, calendar: calendar)
        let existing = loadState(from: directoryURL)

        let reloadsToday: Int
        let allowed: Bool

        if let existing, existing.dayKey == todayKey {
            if existing.reloadsToday >= maxReloadsPerDay {
                return false
            }
            let elapsed = now.timeIntervalSince(existing.lastReloadAt)
            let minuteJump = totalMinutes - existing.lastReloadTotalMinutes
            if elapsed >= minimumInterval {
                allowed = true
            } else if minuteJump >= catchUpJumpMinutes && elapsed >= catchUpMinimumInterval {
                allowed = true
            } else {
                allowed = false
            }
            reloadsToday = existing.reloadsToday + 1
        } else {
            allowed = true
            reloadsToday = 1
        }

        if allowed, let directoryURL {
            let next = WidgetReloadThrottleState(
                dayKey: todayKey,
                lastReloadAt: now,
                lastReloadTotalMinutes: totalMinutes,
                reloadsToday: reloadsToday
            )
            saveState(next, to: directoryURL)
        }
        return allowed
    }

    private static func saveState(_ state: WidgetReloadThrottleState, to directoryURL: URL) {
        let fileURL = directoryURL.appendingPathComponent(ScreenTimeSharedConstants.widgetReloadThrottleFileName)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(state) else { return }
        try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        try? data.write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        if directoryURL == ScreenTimeMonitorBridge.defaultContainerDirectoryURL,
           let groupDefaults = UserDefaults(suiteName: ScreenTimeSharedConstants.appGroupIdentifier) {
            groupDefaults.set(data, forKey: ScreenTimeSharedConstants.widgetReloadThrottleDefaultsKey)
            groupDefaults.synchronize()
        }
    }
}

public struct MonitorScheduleDiagnostics: Codable, Equatable, Sendable {
    public var updatedAt: Date
    public var attemptedSchedules: [String]
    public var succeededSchedules: [String]
    public var failedSchedules: [String: String]
    public var activeCenterActivities: [String]
    public var workEventCount: Int
    public var relaxEventCount: Int

    public init(
        updatedAt: Date = Date(),
        attemptedSchedules: [String],
        succeededSchedules: [String],
        failedSchedules: [String: String],
        activeCenterActivities: [String],
        workEventCount: Int,
        relaxEventCount: Int
    ) {
        self.updatedAt = updatedAt
        self.attemptedSchedules = attemptedSchedules
        self.succeededSchedules = succeededSchedules
        self.failedSchedules = failedSchedules
        self.activeCenterActivities = activeCenterActivities
        self.workEventCount = workEventCount
        self.relaxEventCount = relaxEventCount
    }

    public static func save(
        _ diagnostics: MonitorScheduleDiagnostics,
        in directoryURL: URL? = ScreenTimeMonitorBridge.defaultContainerDirectoryURL
    ) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(diagnostics) else { return }

        if let directoryURL {
            let fileURL = directoryURL.appendingPathComponent(ScreenTimeSharedConstants.monitorDiagnosticsFileName)
            try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
            try? data.write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
        if directoryURL == ScreenTimeMonitorBridge.defaultContainerDirectoryURL,
           let groupDefaults = UserDefaults(suiteName: ScreenTimeSharedConstants.appGroupIdentifier) {
            groupDefaults.set(data, forKey: ScreenTimeSharedConstants.monitorDiagnosticsDefaultsKey)
            groupDefaults.synchronize()
        }
    }

    public static func load(
        from directoryURL: URL? = ScreenTimeMonitorBridge.defaultContainerDirectoryURL
    ) -> MonitorScheduleDiagnostics? {
        guard let directoryURL else { return nil }
        let fileURL = directoryURL.appendingPathComponent(ScreenTimeSharedConstants.monitorDiagnosticsFileName)
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(MonitorScheduleDiagnostics.self, from: data)
    }
}

// MARK: - Unified Freshness Rule (shared by app header and widget)

public enum DataFreshness {
    /// Data updated on today's local calendar day stays fresh all day unless an
    /// explicit stale state (such as revoked permission or a diagnostic override)
    /// is active.
    public static func isStale(
        lastUpdatedAt: Date?,
        explicitlyStale: Bool = false,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Bool {
        if explicitlyStale { return true }
        guard let lastUpdatedAt else { return true }
        return !calendar.isDate(lastUpdatedAt, inSameDayAs: now)
    }
}

// MARK: - Live Widget Totals & Merge (Screen Time monitor -> widget while the app is closed)

public struct MonitorLiveTotals: Equatable, Sendable {
    public let dayKey: String
    public let workMinutes: Int
    public let relaxMinutes: Int
    public let updatedAt: Date

    public init(dayKey: String, workMinutes: Int, relaxMinutes: Int, updatedAt: Date) {
        self.dayKey = dayKey
        self.workMinutes = workMinutes
        self.relaxMinutes = relaxMinutes
        self.updatedAt = updatedAt
    }
}

public struct WidgetLiveMergeInput: Equatable, Sendable {
    public var rawWorkMinutes: Int
    public var rawRelaxMinutes: Int
    public var manualWorkAdjustmentMinutes: Int
    public var manualRelaxAdjustmentMinutes: Int
    public var lastUpdatedAt: Date?
    public var todayDateLabel: String
    public var explicitlyStale: Bool
    public var allowsLiveScreenTimeOverlay: Bool

    public init(
        rawWorkMinutes: Int,
        rawRelaxMinutes: Int,
        manualWorkAdjustmentMinutes: Int,
        manualRelaxAdjustmentMinutes: Int,
        lastUpdatedAt: Date?,
        todayDateLabel: String,
        explicitlyStale: Bool,
        allowsLiveScreenTimeOverlay: Bool
    ) {
        self.rawWorkMinutes = max(0, rawWorkMinutes)
        self.rawRelaxMinutes = max(0, rawRelaxMinutes)
        self.manualWorkAdjustmentMinutes = manualWorkAdjustmentMinutes
        self.manualRelaxAdjustmentMinutes = manualRelaxAdjustmentMinutes
        self.lastUpdatedAt = lastUpdatedAt
        self.todayDateLabel = todayDateLabel
        self.explicitlyStale = explicitlyStale
        self.allowsLiveScreenTimeOverlay = allowsLiveScreenTimeOverlay
    }
}

public struct WidgetLiveMergeResult: Equatable, Sendable {
    public var rawWorkMinutes: Int
    public var rawRelaxMinutes: Int
    public var manualWorkAdjustmentMinutes: Int
    public var manualRelaxAdjustmentMinutes: Int
    public var workMinutes: Int
    public var relaxMinutes: Int
    public var ratioFormatted: String
    public var todayDateLabel: String
    public var lastUpdatedAt: Date?
    public var isStale: Bool
}

public enum WidgetLiveMerge {
    /// Merges the app's saved snapshot with live Screen Time monitor totals while
    /// keeping both positive and negative manual adjustments intact and applying
    /// the same calendar-day freshness rule used by the app header.
    public static func merge(
        input: WidgetLiveMergeInput,
        liveTotals: MonitorLiveTotals?,
        todayAdjustment: SharedDayAdjustment? = nil,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> WidgetLiveMergeResult {
        let todayKey = ScreenTimeMonitorBridge.dayKey(for: now, calendar: calendar)
        let appSnapshotIsFromToday = input.lastUpdatedAt.map {
            calendar.isDate($0, inSameDayAs: now)
        } ?? false

        let manualWorkForToday: Int
        let manualRelaxForToday: Int
        if let todayAdjustment {
            manualWorkForToday = Int((Double(todayAdjustment.workSeconds) / 60.0).rounded())
            manualRelaxForToday = Int((Double(todayAdjustment.relaxSeconds) / 60.0).rounded())
        } else if appSnapshotIsFromToday {
            manualWorkForToday = input.manualWorkAdjustmentMinutes
            manualRelaxForToday = input.manualRelaxAdjustmentMinutes
        } else {
            manualWorkForToday = 0
            manualRelaxForToday = 0
        }

        if input.allowsLiveScreenTimeOverlay,
           let live = liveTotals,
           live.dayKey == todayKey {
            let mergedRawWork: Int
            let mergedRawRelax: Int
            let mergedUpdatedAt: Date
            let stillExplicitlyStale: Bool

            if appSnapshotIsFromToday {
                mergedRawWork = max(input.rawWorkMinutes, live.workMinutes)
                mergedRawRelax = max(input.rawRelaxMinutes, live.relaxMinutes)
                let previousUpdated = input.lastUpdatedAt ?? live.updatedAt
                mergedUpdatedAt = max(previousUpdated, live.updatedAt)
                stillExplicitlyStale = input.explicitlyStale && live.updatedAt <= previousUpdated
            } else {
                mergedRawWork = live.workMinutes
                mergedRawRelax = live.relaxMinutes
                mergedUpdatedAt = live.updatedAt
                stillExplicitlyStale = false
            }

            let finalWork = max(0, mergedRawWork + manualWorkForToday)
            let finalRelax = max(0, mergedRawRelax + manualRelaxForToday)

            let formatter = DateFormatter()
            formatter.calendar = calendar
            formatter.timeZone = calendar.timeZone
            formatter.dateFormat = "EEE, MMM d"

            return WidgetLiveMergeResult(
                rawWorkMinutes: mergedRawWork,
                rawRelaxMinutes: mergedRawRelax,
                manualWorkAdjustmentMinutes: manualWorkForToday,
                manualRelaxAdjustmentMinutes: manualRelaxForToday,
                workMinutes: finalWork,
                relaxMinutes: finalRelax,
                ratioFormatted: WidgetFaceFormatting.ratio(work: finalWork, relax: finalRelax),
                todayDateLabel: formatter.string(from: now),
                lastUpdatedAt: mergedUpdatedAt,
                isStale: DataFreshness.isStale(
                    lastUpdatedAt: mergedUpdatedAt,
                    explicitlyStale: stillExplicitlyStale,
                    now: now,
                    calendar: calendar
                )
            )
        }

        let appliedManualWork = appSnapshotIsFromToday ? manualWorkForToday : input.manualWorkAdjustmentMinutes
        let appliedManualRelax = appSnapshotIsFromToday ? manualRelaxForToday : input.manualRelaxAdjustmentMinutes
        let finalWork = max(0, input.rawWorkMinutes + appliedManualWork)
        let finalRelax = max(0, input.rawRelaxMinutes + appliedManualRelax)
        let hasActivity = (finalWork + finalRelax) > 0

        let isStale: Bool = if hasActivity {
            DataFreshness.isStale(
                lastUpdatedAt: input.lastUpdatedAt,
                explicitlyStale: input.explicitlyStale,
                now: now,
                calendar: calendar
            )
        } else {
            input.explicitlyStale
        }

        return WidgetLiveMergeResult(
            rawWorkMinutes: input.rawWorkMinutes,
            rawRelaxMinutes: input.rawRelaxMinutes,
            manualWorkAdjustmentMinutes: appliedManualWork,
            manualRelaxAdjustmentMinutes: appliedManualRelax,
            workMinutes: finalWork,
            relaxMinutes: finalRelax,
            ratioFormatted: WidgetFaceFormatting.ratio(work: finalWork, relax: finalRelax),
            todayDateLabel: input.todayDateLabel,
            lastUpdatedAt: input.lastUpdatedAt,
            isStale: isStale
        )
    }
}

public extension ScreenTimeMonitorBridge {
    /// The freshest real Screen Time totals for today in the shared container.
    /// The widget builds its timeline from this, so it keeps moving after the app closes.
    static func liveTotals(
        now: Date = Date(),
        calendar: Calendar = .current,
        in directoryURL: URL? = defaultContainerDirectoryURL
    ) -> MonitorLiveTotals? {
        let today = dayKey(for: now, calendar: calendar)

        // A full multi-device report carries every device and exact totals.
        let report = MultiDeviceReportBridge.loadSnapshot(forDayKey: today, from: directoryURL)
        var work = report.map { Int((Double($0.totalWorkSeconds) / 60.0).rounded()) } ?? 0
        var relax = report.map { Int((Double($0.totalRelaxSeconds) / 60.0).rounded()) } ?? 0
        var updatedAt = report?.updatedAt ?? .distantPast

        // The monitor log is written by the DeviceActivityMonitor extension on
        // every Work/Relax milestone, even when the host app is not running.
        if let log = loadLog(from: directoryURL), log.dayKey == today {
            let eventWork = log.events.filter { $0.kind == .work }.map(\.cumulativeMinutes).max() ?? 0
            let eventRelax = log.events.filter { $0.kind == .relax }.map(\.cumulativeMinutes).max() ?? 0
            let logWork = max(log.highestWorkMinutes, eventWork)
            let logRelax = max(log.highestRelaxMinutes, eventRelax)
            if logWork + logRelax > 0 {
                // Neither source is always ahead: keep the larger total for each
                // side and the freshest timestamp.
                work = max(work, logWork)
                relax = max(relax, logRelax)
                updatedAt = max(updatedAt, log.lastUpdatedAt)
            }
        }

        guard work + relax > 0, updatedAt > .distantPast else { return nil }
        return MonitorLiveTotals(
            dayKey: today,
            workMinutes: work,
            relaxMinutes: relax,
            updatedAt: updatedAt
        )
    }
}

// MARK: - Shared Widget Faces (one source for the widget and the Settings preview)

public struct WidgetFaceSplit: Identifiable, Equatable, Sendable {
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

public struct WidgetFaceData: Equatable, Sendable {
    public var ratioText: String
    public var dateLabel: String
    public var workMinutes: Int
    public var relaxMinutes: Int
    public var unclassifiedMinutes: Int
    public var goalHeadline: String?
    public var goalDetail: String?
    public var isOverGoalWarning: Bool
    public var isStale: Bool
    public var lastUpdatedAt: Date?
    public var scopeLabel: String?
    public var hidesValues: Bool
    public var hourly: [WidgetFaceSplit]
    public var sevenDay: [WidgetFaceSplit]

    public init(
        ratioText: String = "—",
        dateLabel: String = "Today",
        workMinutes: Int = 0,
        relaxMinutes: Int = 0,
        unclassifiedMinutes: Int = 0,
        goalHeadline: String? = nil,
        goalDetail: String? = nil,
        isOverGoalWarning: Bool = false,
        isStale: Bool = false,
        lastUpdatedAt: Date? = nil,
        scopeLabel: String? = nil,
        hidesValues: Bool = false,
        hourly: [WidgetFaceSplit] = [],
        sevenDay: [WidgetFaceSplit] = []
    ) {
        self.ratioText = ratioText
        self.dateLabel = dateLabel
        self.workMinutes = workMinutes
        self.relaxMinutes = relaxMinutes
        self.unclassifiedMinutes = unclassifiedMinutes
        self.goalHeadline = goalHeadline
        self.goalDetail = goalDetail
        self.isOverGoalWarning = isOverGoalWarning
        self.isStale = isStale
        self.lastUpdatedAt = lastUpdatedAt
        self.scopeLabel = scopeLabel
        self.hidesValues = hidesValues
        self.hourly = hourly
        self.sevenDay = sevenDay
    }

    public var hasActivity: Bool { workMinutes + relaxMinutes > 0 }

    public var workText: String { WidgetFaceFormatting.duration(minutes: workMinutes) }
    public var relaxText: String { WidgetFaceFormatting.duration(minutes: relaxMinutes) }

    public var updatedText: String {
        guard hasActivity, let lastUpdatedAt else { return "No data yet" }
        let time = WidgetFaceFormatting.time(lastUpdatedAt)
        return isStale ? "Stale • \(time)" : "Updated \(time)"
    }

    public func updatedText(includeScope: Bool) -> String {
        guard includeScope, hasActivity, let scopeLabel, !scopeLabel.isEmpty else {
            return updatedText
        }
        return "\(scopeLabel) • \(updatedText)"
    }

    public var updatedSymbol: String {
        isStale ? "clock.badge.exclamationmark" : "clock"
    }
}

public enum WidgetFaceFormatting {
    public static func time(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    public static func duration(minutes: Int) -> String {
        let value = abs(minutes)
        let hours = value / 60
        let mins = value % 60
        if hours == 0 { return "\(mins)m" }
        if mins == 0 { return "\(hours)h" }
        return "\(hours)h \(mins)m"
    }

    public static func ratio(work: Int, relax: Int) -> String {
        guard work + relax > 0 else { return "—" }
        guard relax > 0 else { return "—" }
        guard work > 0 else { return "0.0 : 1" }
        let value = Double(work) / Double(relax)
        if value < 0.1 { return "< 0.1 : 1" }
        let rounded = (value * 10.0).rounded() / 10.0
        return String(format: "%.1f : 1", rounded)
    }
}

public enum BalanceWidgetFaceTheme {
    public static let background = Color.black
    public static let raised = Color(red: 28.0 / 255.0, green: 28.0 / 255.0, blue: 30.0 / 255.0)
    public static let work = Color(red: 48.0 / 255.0, green: 209.0 / 255.0, blue: 88.0 / 255.0)
    /// Relax carries the alert red, the same signal the app uses for Relax time and warnings.
    public static let relax = Color(red: 255.0 / 255.0, green: 69.0 / 255.0, blue: 58.0 / 255.0)
    public static let alert = relax
    public static let accent = Color(red: 10.0 / 255.0, green: 132.0 / 255.0, blue: 255.0 / 255.0)
    public static let textPrimary = Color.white
    public static let textSecondary = Color(red: 160.0 / 255.0, green: 165.0 / 255.0, blue: 175.0 / 255.0)
    public static let border = Color.white.opacity(0.12)
    public static let divider = Color.white.opacity(0.08)

    public static func label(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        let name: String
        switch weight {
        case .black, .heavy, .bold: name = "Inter-Bold"
        case .semibold: name = "Inter-SemiBold"
        case .medium: name = "Inter-Medium"
        default: name = "Inter-Regular"
        }
        return Font.custom(name, size: size)
    }

    public static func metric(size: CGFloat) -> Font {
        Font.custom("BarlowCondensed-Bold", size: size).monospacedDigit()
    }
}

public struct BalanceWidgetFaceBar: View {
    public let workMinutes: Int
    public let relaxMinutes: Int
    public var barHeight: CGFloat

    public init(workMinutes: Int, relaxMinutes: Int, barHeight: CGFloat = 5) {
        self.workMinutes = workMinutes
        self.relaxMinutes = relaxMinutes
        self.barHeight = barHeight
    }

    public var body: some View {
        GeometryReader { geo in
            let total = workMinutes + relaxMinutes
            if total == 0 {
                Capsule().fill(BalanceWidgetFaceTheme.border)
            } else {
                let spacing: CGFloat = (workMinutes > 0 && relaxMinutes > 0) ? 2 : 0
                let available = max(0, geo.size.width - spacing)
                HStack(spacing: spacing) {
                    if workMinutes > 0 {
                        Capsule()
                            .fill(BalanceWidgetFaceTheme.work)
                            .frame(width: max(4, available * CGFloat(workMinutes) / CGFloat(total)))
                    }
                    if relaxMinutes > 0 {
                        Capsule()
                            .fill(BalanceWidgetFaceTheme.relax)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .frame(height: barHeight)
    }
}

public struct BalanceWidgetUpdatedLabel: View {
    public let face: WidgetFaceData
    public var size: CGFloat
    public var includeScope: Bool

    public init(face: WidgetFaceData, size: CGFloat = 9, includeScope: Bool = false) {
        self.face = face
        self.size = size
        self.includeScope = includeScope
    }

    public var body: some View {
        HStack(spacing: 3) {
            Image(systemName: face.updatedSymbol)
                .font(.system(size: size - 1))
            Text(face.updatedText(includeScope: includeScope))
                .font(BalanceWidgetFaceTheme.label(size: size, weight: .regular).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .foregroundStyle(BalanceWidgetFaceTheme.textSecondary)
    }
}

private struct BalanceWidgetStaleChip: View {
    var body: some View {
        Text("STALE")
            .font(BalanceWidgetFaceTheme.label(size: 8))
            .foregroundStyle(BalanceWidgetFaceTheme.alert)
            .padding(.horizontal, 4)
            .padding(.vertical, 1)
            .background(Capsule().fill(BalanceWidgetFaceTheme.raised))
            .lineLimit(1)
    }
}

public struct BalanceWidgetSmallFace: View {
    public let face: WidgetFaceData

    public init(face: WidgetFaceData) {
        self.face = face
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Text("DAILY RATIO")
                    .font(BalanceWidgetFaceTheme.label(size: 9))
                    .tracking(1.0)
                    .foregroundStyle(BalanceWidgetFaceTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                Spacer(minLength: 2)

                if face.isStale {
                    BalanceWidgetStaleChip()
                } else {
                    Image(systemName: "sparkle")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(BalanceWidgetFaceTheme.accent)
                }
            }

            Spacer(minLength: 0)

            Text(face.hidesValues ? "• : •" : face.ratioText)
                .font(BalanceWidgetFaceTheme.metric(size: 32))
                .foregroundStyle(BalanceWidgetFaceTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            BalanceWidgetFaceBar(workMinutes: face.workMinutes, relaxMinutes: face.relaxMinutes)

            Spacer(minLength: 0)

            HStack(spacing: 6) {
                Text("W \(face.workText)")
                    .font(BalanceWidgetFaceTheme.label(size: 10, weight: .semibold).monospacedDigit())
                    .foregroundStyle(BalanceWidgetFaceTheme.work)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 2)
                Text("R \(face.relaxText)")
                    .font(BalanceWidgetFaceTheme.label(size: 10, weight: .semibold).monospacedDigit())
                    .foregroundStyle(BalanceWidgetFaceTheme.relax)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            BalanceWidgetUpdatedLabel(face: face, size: 8.5)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

public struct BalanceWidgetMediumFace: View {
    public let face: WidgetFaceData

    public init(face: WidgetFaceData) {
        self.face = face
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("DAILY RATIO • \(face.dateLabel.uppercased())")
                    .font(BalanceWidgetFaceTheme.label(size: 9))
                    .tracking(1.0)
                    .foregroundStyle(BalanceWidgetFaceTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                Spacer(minLength: 2)

                if face.isStale {
                    BalanceWidgetStaleChip()
                } else {
                    Image(systemName: "sparkle")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(BalanceWidgetFaceTheme.accent)
                }
            }

            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(face.hidesValues ? "• : •" : face.ratioText)
                        .font(BalanceWidgetFaceTheme.metric(size: 34))
                        .foregroundStyle(BalanceWidgetFaceTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)

                    BalanceWidgetFaceBar(workMinutes: face.workMinutes, relaxMinutes: face.relaxMinutes)

                    HStack(spacing: 10) {
                        Label(face.workText, systemImage: "briefcase.fill")
                            .font(BalanceWidgetFaceTheme.label(size: 10, weight: .semibold).monospacedDigit())
                            .foregroundStyle(BalanceWidgetFaceTheme.work)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)

                        Label(face.relaxText, systemImage: "cup.and.saucer.fill")
                            .font(BalanceWidgetFaceTheme.label(size: 10, weight: .semibold).monospacedDigit())
                            .foregroundStyle(BalanceWidgetFaceTheme.relax)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }

                    BalanceWidgetUpdatedLabel(face: face, size: 9, includeScope: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if !face.sevenDay.isEmpty {
                    BalanceWidgetSevenDayChart(face: face)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

private struct BalanceWidgetSevenDayChart: View {
    let face: WidgetFaceData

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("7-DAY SPLIT")
                .font(BalanceWidgetFaceTheme.label(size: 8))
                .tracking(0.5)
                .foregroundStyle(BalanceWidgetFaceTheme.textSecondary)

            HStack(alignment: .bottom, spacing: 5) {
                let maxValue = max(30, face.sevenDay.map { $0.workMinutes + $0.relaxMinutes }.max() ?? 60)
                ForEach(face.sevenDay.suffix(7)) { point in
                    VStack(spacing: 2) {
                        GeometryReader { geo in
                            let height = max(4, geo.size.height)
                            let workHeight = height * CGFloat(point.workMinutes) / CGFloat(maxValue)
                            let relaxHeight = height * CGFloat(point.relaxMinutes) / CGFloat(maxValue)
                            VStack(spacing: 1) {
                                Spacer(minLength: 0)
                                if point.relaxMinutes > 0 {
                                    RoundedRectangle(cornerRadius: 1.5)
                                        .fill(BalanceWidgetFaceTheme.relax)
                                        .frame(height: max(2, relaxHeight))
                                }
                                if point.workMinutes > 0 {
                                    RoundedRectangle(cornerRadius: 1.5)
                                        .fill(BalanceWidgetFaceTheme.work)
                                        .frame(height: max(2, workHeight))
                                }
                            }
                        }
                        Text(Self.dayLabel(point.label))
                            .font(BalanceWidgetFaceTheme.label(size: 7, weight: .semibold).monospacedDigit())
                            .foregroundStyle(BalanceWidgetFaceTheme.textSecondary)
                            .lineLimit(1)
                    }
                }
            }
        }
        .frame(width: 110, height: 74)
    }

    /// The app labels days as "Dec 7"; the widget needs one compact token.
    private static func dayLabel(_ raw: String) -> String {
        if let last = raw.split(separator: " ").last, Int(last) != nil {
            return String(last)
        }
        return String(raw.prefix(1))
    }
}

public struct BalanceWidgetLargeFace: View {
    public let face: WidgetFaceData

    public init(face: WidgetFaceData) {
        self.face = face
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Text("DAILY RATIO")
                    .font(BalanceWidgetFaceTheme.label(size: 11))
                    .tracking(1.2)
                    .foregroundStyle(BalanceWidgetFaceTheme.textSecondary)

                Spacer()

                if face.isStale {
                    BalanceWidgetStaleChip()
                } else {
                    HStack(spacing: 5) {
                        Image(systemName: "sparkle")
                            .font(.caption2)
                            .foregroundStyle(BalanceWidgetFaceTheme.accent)
                        Text(face.dateLabel)
                            .font(BalanceWidgetFaceTheme.label(size: 11, weight: .medium))
                            .foregroundStyle(BalanceWidgetFaceTheme.textSecondary)
                    }
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(face.hidesValues ? "• : •" : face.ratioText)
                    .font(BalanceWidgetFaceTheme.metric(size: 46))
                    .foregroundStyle(BalanceWidgetFaceTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                Text("Work to Relax")
                    .font(BalanceWidgetFaceTheme.label(size: 13, weight: .medium))
                    .foregroundStyle(BalanceWidgetFaceTheme.textSecondary)

                Spacer()
            }

            BalanceWidgetFaceBar(workMinutes: face.workMinutes, relaxMinutes: face.relaxMinutes)

            HStack(spacing: 14) {
                Label("\(face.workText) Work", systemImage: "briefcase.fill")
                    .font(BalanceWidgetFaceTheme.label(size: 13, weight: .semibold).monospacedDigit())
                    .foregroundStyle(BalanceWidgetFaceTheme.work)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Spacer()

                Label("\(face.relaxText) Relax", systemImage: "cup.and.saucer.fill")
                    .font(BalanceWidgetFaceTheme.label(size: 13, weight: .semibold).monospacedDigit())
                    .foregroundStyle(BalanceWidgetFaceTheme.relax)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            if let headline = face.goalHeadline, let detail = face.goalDetail, !face.hidesValues {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: face.isOverGoalWarning ? "exclamationmark.triangle.fill" : "target")
                            .font(.caption)
                            .foregroundStyle(face.isOverGoalWarning ? BalanceWidgetFaceTheme.alert : BalanceWidgetFaceTheme.work)

                        Text(headline)
                            .font(BalanceWidgetFaceTheme.label(size: 12))
                            .foregroundStyle(BalanceWidgetFaceTheme.textPrimary)
                            .lineLimit(1)

                        Spacer()
                    }

                    Text(detail)
                        .font(BalanceWidgetFaceTheme.label(size: 11, weight: .regular))
                        .foregroundStyle(BalanceWidgetFaceTheme.textSecondary)
                        .lineLimit(2)
                }
                .padding(12)
                .background(BalanceWidgetFaceTheme.raised)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(BalanceWidgetFaceTheme.divider, lineWidth: 1)
                )
            }

            if !face.sevenDay.isEmpty && !face.hidesValues {
                BalanceWidgetLargeSevenDayChart(face: face)
            }

            Spacer(minLength: 0)

            HStack(spacing: 8) {
                if face.unclassifiedMinutes > 0 && !face.hidesValues {
                    Label("\(WidgetFaceFormatting.duration(minutes: face.unclassifiedMinutes)) other", systemImage: "square.grid.2x2.fill")
                        .font(BalanceWidgetFaceTheme.label(size: 10, weight: .medium).monospacedDigit())
                        .foregroundStyle(BalanceWidgetFaceTheme.textSecondary)
                        .lineLimit(1)
                }

                Spacer()

                BalanceWidgetUpdatedLabel(face: face, size: 10, includeScope: true)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

private struct BalanceWidgetLargeSevenDayChart: View {
    let face: WidgetFaceData

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("7-DAY SPLIT")
                    .font(BalanceWidgetFaceTheme.label(size: 9))
                    .tracking(0.8)
                    .foregroundStyle(BalanceWidgetFaceTheme.textSecondary)

                Spacer()

                HStack(spacing: 8) {
                    HStack(spacing: 3) {
                        Circle().fill(BalanceWidgetFaceTheme.work).frame(width: 5, height: 5)
                        Text("Work")
                    }
                    HStack(spacing: 3) {
                        Circle().fill(BalanceWidgetFaceTheme.relax).frame(width: 5, height: 5)
                        Text("Relax")
                    }
                }
                .font(BalanceWidgetFaceTheme.label(size: 9, weight: .medium))
                .foregroundStyle(BalanceWidgetFaceTheme.textSecondary)
            }

            HStack(alignment: .bottom, spacing: 8) {
                let maxValue = max(30, face.sevenDay.map { $0.workMinutes + $0.relaxMinutes }.max() ?? 60)
                ForEach(face.sevenDay.suffix(7)) { point in
                    VStack(spacing: 4) {
                        GeometryReader { geo in
                            let height = max(6, geo.size.height)
                            let workHeight = height * CGFloat(point.workMinutes) / CGFloat(maxValue)
                            let relaxHeight = height * CGFloat(point.relaxMinutes) / CGFloat(maxValue)
                            VStack(spacing: 1.5) {
                                Spacer(minLength: 0)
                                if point.relaxMinutes > 0 {
                                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                        .fill(BalanceWidgetFaceTheme.relax)
                                        .frame(height: max(3, relaxHeight))
                                }
                                if point.workMinutes > 0 {
                                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                        .fill(BalanceWidgetFaceTheme.work)
                                        .frame(height: max(3, workHeight))
                                }
                            }
                        }
                        Text(Self.dayLabel(point.label))
                            .font(BalanceWidgetFaceTheme.label(size: 9, weight: .semibold).monospacedDigit())
                            .foregroundStyle(BalanceWidgetFaceTheme.textSecondary)
                            .lineLimit(1)
                    }
                }
            }
            .frame(height: 62)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(BalanceWidgetFaceTheme.raised)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(BalanceWidgetFaceTheme.divider, lineWidth: 1)
        )
    }

    private static func dayLabel(_ raw: String) -> String {
        if let last = raw.split(separator: " ").last, Int(last) != nil {
            return String(last)
        }
        return String(raw.prefix(2))
    }
}

// MARK: - Darwin Bridges Between DeviceActivityReport Extension & Host App

public enum ReportHapticKind: String, CaseIterable {
    case grab = "com.projectstreak.balance.dialHaptic.grab"
    case detent = "com.projectstreak.balance.dialHaptic.detent"
    case boundary = "com.projectstreak.balance.dialHaptic.boundary"
    case endStop = "com.projectstreak.balance.dialHaptic.endStop"
    case release = "com.projectstreak.balance.dialHaptic.release"

    public var logName: String { String(describing: self) }
}

/// Console: subsystem com.projectstreak.balance, category haptics. Never log usage data here.
public enum HapticLog {
    public static let logger = Logger(subsystem: "com.projectstreak.balance", category: "haptics")
}

/// Detent rules shared by the report extension's dial and the host's dial.
public enum DialHaptics {
    public static let minDegrees = -300.0
    public static let maxDegrees = 330.0
    public static let detentDegrees = 10.0

    /// The feedback owed for moving the dial from `old` to `new`, or nil for none.
    /// An end stop wins over the 1:1 boundary, which wins over a plain detent.
    public static func event(from old: Double, to new: Double) -> ReportHapticKind? {
        if (new >= maxDegrees && old < maxDegrees) || (new <= minDegrees && old > minDegrees) {
            return .endStop
        }
        if (old >= 0) != (new >= 0) { return .boundary }
        if floor(old / detentDegrees) != floor(new / detentDegrees) { return .detent }
        return nil
    }
}

/// Keeps a fast spin feeling like texture: ticks closer together than the Taptic Engine
/// can separate are dropped, so they do not smear into each other.
public struct DialHapticThrottle {
    public static let detentInterval: TimeInterval = 0.035
    public static let bumpInterval: TimeInterval = 0.12

    private var lastPlayed: [ReportHapticKind: TimeInterval] = [:]
    private var lastAny: TimeInterval = -.infinity

    public init() {}

    public mutating func admit(_ kind: ReportHapticKind, at time: TimeInterval) -> Bool {
        switch kind {
        case .detent:
            guard time - lastAny >= Self.detentInterval else { return false }
        case .boundary, .endStop:
            guard time - (lastPlayed[kind] ?? -.infinity) >= Self.bumpInterval else { return false }
        case .grab, .release:
            break
        }
        lastPlayed[kind] = time
        lastAny = time
        return true
    }
}

/// The report extension cannot play haptics, so it asks the host to. The signal is a
/// bare Darwin notification name: no payload, no state, no Screen Time data.
public enum ReportHapticBridge {
    private static var isListening = false
    private static var handler: ((ReportHapticKind) -> Void)?

    public static func post(_ kind: ReportHapticKind) {
        // notify_post reaches the same observers as the CF Darwin center and returns a status.
        let status = notify_post(kind.rawValue)
        HapticLog.logger.log("send \(kind.logName, privacy: .public) status=\(status)")
    }

    public static func startHostListener(onEvent: @escaping (ReportHapticKind) -> Void) {
        handler = onEvent
        guard !isListening else { return }
        isListening = true
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        HapticLog.logger.log("host listener started")
        for kind in ReportHapticKind.allCases {
            CFNotificationCenterAddObserver(
                center,
                nil,
                { _, _, name, _, _ in
                    guard let raw = name?.rawValue as String?,
                          let parsed = ReportHapticKind(rawValue: raw) else { return }
                    HapticLog.logger.log("receive \(parsed.logName, privacy: .public)")
                    DispatchQueue.main.async {
                        ReportHapticBridge.handler?(parsed)
                    }
                },
                kind.rawValue as CFString,
                nil,
                .deliverImmediately
            )
        }
    }
}

public enum ReportSubpageBridge {
    public static let pushedName = "com.projectstreak.balance.reportSubpage.pushed"
    public static let poppedName = "com.projectstreak.balance.reportSubpage.popped"
    private static var isListening = false
    private static var listeners: [UUID: (Bool) -> Void] = [:]

    public static func post(pushed: Bool) {
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        CFNotificationCenterPostNotification(
            center,
            CFNotificationName((pushed ? pushedName : poppedName) as CFString),
            nil,
            nil,
            true
        )
    }

    @discardableResult
    public static func addObserver(_ onChange: @escaping (Bool) -> Void) -> UUID {
        let id = UUID()
        listeners[id] = onChange
        if !isListening {
            isListening = true
            let center = CFNotificationCenterGetDarwinNotifyCenter()
            for name in [pushedName, poppedName] {
                CFNotificationCenterAddObserver(
                    center,
                    nil,
                    { _, _, cfName, _, _ in
                        guard let raw = cfName?.rawValue as String? else { return }
                        let isPushed = (raw == ReportSubpageBridge.pushedName)
                        DispatchQueue.main.async {
                            for callback in ReportSubpageBridge.listeners.values {
                                callback(isPushed)
                            }
                        }
                    },
                    name as CFString,
                    nil,
                    .deliverImmediately
                )
            }
        }
        return id
    }

    public static func removeObserver(_ id: UUID) {
        listeners.removeValue(forKey: id)
    }
}
