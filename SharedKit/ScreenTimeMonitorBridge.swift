import os
import Foundation
import CryptoKit
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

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
        "com.projectstreak.balance.dailyWorkBalance.t3",
        "com.projectstreak.balance.dailyWorkBalance.t4",
        "com.projectstreak.balance.dailyWorkBalance.t5",
        "com.projectstreak.balance.dailyWorkBalance.t6"
    ]
    public static let relaxDailyActivityNames: [String] = [
        relaxDailyActivityName,
        "com.projectstreak.balance.dailyRelaxBalance.t2",
        "com.projectstreak.balance.dailyRelaxBalance.t3",
        "com.projectstreak.balance.dailyRelaxBalance.t4",
        "com.projectstreak.balance.dailyRelaxBalance.t5",
        "com.projectstreak.balance.dailyRelaxBalance.t6"
    ]
    public static let reportContextName = "com.projectstreak.workrelaxratio.dailyOverview"
    /// Same reports, used where no floating tab bar covers the sheet's bottom
    /// edge. They tell the extension to drop the empty strip it keeps clear.
    public static let reportFlushContextName = "com.projectstreak.workrelaxratio.dailyOverviewFlush"
    public static let appClassesContextName = "com.projectstreak.workrelaxratio.appClasses"
    /// The pinned dial card alone; the live Overview shows it above the rest.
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

    /// Uniform 5-minute steps up to 8 hours per side, then 10-minute steps to 11h30.
    /// Apple documents a cap on monitored activities (20), not on events per
    /// activity; 20 events per schedule is kept as a conservative chunk size.
    /// 6 work + 6 relax + 6 split schedules = 18 activities.
    public static let monitoringMilestoneTiers: [[Int]] = chunked(
        [1, 2, 3] + Array(stride(from: 5, through: 480, by: 5)) + Array(stride(from: 490, through: 690, by: 10))
    )

    /// Milestones for one Split Time group: 5-minute steps to 4h, then 10-minute to 5h50.
    public static let splitMilestoneTiers: [[Int]] = chunked(
        [1] + Array(stride(from: 5, through: 240, by: 5)) + Array(stride(from: 250, through: 350, by: 10))
    )

    public static let maxSplitGroups = 2
    public static let splitDailyActivityNames: [[String]] = (1...maxSplitGroups).map { group in
        (1...3).map { "com.projectstreak.balance.dailySplitBalance.g\(group)t\($0)" }
    }

    /// Bump when milestones or event layout change so active schedules re-register.
    public static let monitoringSchemeVersion = 2
    public static let monitoringSchemeSignatureKey = "com.projectstreak.workrelaxratio.monitorScheme.v1"
    public static let monitoringMembershipSignatureKey = "com.projectstreak.workrelaxratio.monitorMembership.v1"

    public static var monitoringMilestonesMinutes: [Int] {
        monitoringMilestoneTiers.flatMap { $0 }
    }

    private static func chunked(_ values: [Int]) -> [[Int]] {
        stride(from: 0, to: values.count, by: 20).map { Array(values[$0..<min($0 + 20, values.count)]) }
    }
}

/// Which stable token IDs each monitor group counts, mirroring how the dial
/// classifies them: role override first, then the selection, then Split Time.
public struct MonitorTokenPlan: Equatable, Sendable {
    public var work: Set<String> = []
    public var relax: Set<String> = []
    /// Keyed by Work percent, 1...99.
    public var splits: [Int: Set<String>] = [:]

    public var signature: String {
        var lines = work.map { "work:\($0)" } + relax.map { "relax:\($0)" }
        for (percent, ids) in splits { lines += ids.map { "split\(percent):\($0)" } }
        return lines.sorted().joined(separator: "|")
    }

    public static func make(
        work: Set<String>,
        relax: Set<String>,
        excluded: Set<String>,
        roleOverrides: [String: String],
        workSplits: [String: Double],
        maxSplitGroups: Int = ScreenTimeSharedConstants.maxSplitGroups
    ) -> MonitorTokenPlan {
        var plan = MonitorTokenPlan()
        var splitByID: [String: Int] = [:]
        for id in work.union(relax).union(excluded) {
            // The dial applies overrides and splits to apps and websites, not category tokens.
            let isItem = !id.hasPrefix("token.fc.cat.")
            var isWork: Bool? = excluded.contains(id) ? nil : (work.contains(id) ? true : false)
            if isItem, let raw = roleOverrides[id] {
                switch raw {
                case "Work": isWork = true
                case "Relax": isWork = false
                case "Untagged", "Tags", "Tag", "Other", "Unclassified": isWork = nil
                default: break
                }
            }
            guard let isWork else { continue }
            let percent = isItem ? workSplits[id].map { Int(min(100, max(0, $0)).rounded()) } : nil
            switch percent ?? (isWork ? 100 : 0) {
            case 100: plan.work.insert(id)
            case 0: plan.relax.insert(id)
            case let value: splitByID[id] = value
            }
        }
        // Only so many schedules exist: keep the most used percentages and fold
        // any others into the nearest one.
        let counts = Dictionary(grouping: splitByID.values, by: { $0 }).mapValues(\.count)
        let kept = counts.keys
            .sorted { counts[$0]! != counts[$1]! ? counts[$0]! > counts[$1]! : $0 < $1 }
            .prefix(maxSplitGroups)
        for (id, percent) in splitByID {
            guard let nearest = kept.min(by: { (abs($0 - percent), $0) < (abs($1 - percent), $1) }) else { continue }
            plan.splits[nearest, default: []].insert(id)
        }
        return plan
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
    /// Watermarks of the Split Time groups, keyed by Work percent.
    public var splitMinutes: [String: Int]?

    /// Work minutes including the Work share of every split group.
    public var totalWorkMinutes: Int { highestWorkMinutes + splitShares.work }
    public var totalRelaxMinutes: Int { highestRelaxMinutes + splitShares.relax }

    private var splitShares: (work: Int, relax: Int) {
        (splitMinutes ?? [:]).reduce((0, 0)) { total, entry in
            let parts = SplitSurfaceMath.allocation(seconds: entry.value, role: .work, workSplitPercent: Double(entry.key))
            return (total.0 + parts.work, total.1 + parts.relax)
        }
    }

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
        guard let directoryURL else { return nil }
        if let (percent, minutes) = parseSplitEventName(eventName) {
            return recordSplit(percent: percent, minutes: minutes, at: date, calendar: calendar, in: directoryURL)
        }
        guard let (kind, cumulativeMinutes) = parseEventName(eventName) else {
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

    public static func parseSplitEventName(_ rawName: String) -> (percent: Int, minutes: Int)? {
        let parts = rawName.split(separator: "_")
        guard parts.count == 2, parts[0].hasPrefix("split"), parts[1].hasSuffix("m"),
              let percent = Int(parts[0].dropFirst("split".count)), (1...99).contains(percent),
              let minutes = Int(parts[1].dropLast()), minutes > 0 else { return nil }
        return (percent, minutes)
    }

    /// Screen Time usage since midnight cannot exceed the time since midnight.
    /// Some iOS releases fire thresholds early; those callbacks are ignored.
    public static func isPlausibleThreshold(
        eventName: String,
        at date: Date = Date(),
        calendar: Calendar = .current
    ) -> Bool {
        guard let minutes = parseSplitEventName(eventName)?.minutes ?? parseEventName(eventName)?.1 else { return true }
        return Double(minutes) <= date.timeIntervalSince(calendar.startOfDay(for: date)) / 60 + 2
    }

    private static func recordSplit(
        percent: Int,
        minutes: Int,
        at date: Date,
        calendar: Calendar,
        in directoryURL: URL
    ) -> (log: MonitorDailyLog, didAdvance: Bool) {
        let currentDay = dayKey(for: date, calendar: calendar)
        var log = loadLog(from: directoryURL) ?? MonitorDailyLog(dayKey: currentDay, lastUpdatedAt: date)
        if log.dayKey != currentDay {
            log = MonitorDailyLog(dayKey: currentDay, lastUpdatedAt: date)
        }
        let key = String(percent)
        guard minutes > log.splitMinutes?[key] ?? 0 else { return (log, false) }

        let before = (work: log.totalWorkMinutes, relax: log.totalRelaxMinutes)
        log.splitMinutes = (log.splitMinutes ?? [:]).merging([key: minutes]) { _, new in new }
        for (kind, total, previous) in [
            (MonitorSampleKind.work, log.totalWorkMinutes, before.work),
            (MonitorSampleKind.relax, log.totalRelaxMinutes, before.relax)
        ] where total > previous {
            log.events.append(MonitorMilestoneEvent(
                id: "\(currentDay)_\(kind.rawValue)_split\(percent)_\(minutes)",
                dayKey: currentDay,
                kind: kind,
                cumulativeMinutes: total,
                deltaMinutes: total - previous,
                recordedAt: date
            ))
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
        // A split counts the time even for an app that has no class, as in the app's own totals.
        guard seconds > 0, role != .unclassified || workSplitPercent != nil else { return (0, 0) }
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

// MARK: - Reset

/// Removes everything the app shares with its extensions and widgets.
public enum SharedDataReset {
    public static func removeAll(in directoryURL: URL? = ScreenTimeMonitorBridge.defaultContainerDirectoryURL) {
        if let directoryURL {
            for name in [
                ScreenTimeSharedConstants.monitorLogFileName,
                ScreenTimeSharedConstants.widgetReloadThrottleFileName,
                ScreenTimeSharedConstants.monitorDiagnosticsFileName,
                ScreenTimeSharedConstants.multiDeviceSnapshotsFileName
            ] {
                try? FileManager.default.removeItem(at: directoryURL.appendingPathComponent(name))
            }
        }
        for defaults in [UserDefaults(suiteName: ScreenTimeSharedConstants.appGroupIdentifier), .standard].compactMap({ $0 }) {
            for key in [
                ScreenTimeSharedConstants.monitorLogDefaultsKey,
                ScreenTimeSharedConstants.widgetReloadThrottleDefaultsKey,
                ScreenTimeSharedConstants.monitorDiagnosticsDefaultsKey,
                ScreenTimeSharedConstants.multiDeviceSnapshotsDefaultsKey,
                ScreenTimeSharedConstants.hostConfigDefaultsKey,
                ScreenTimeSharedConstants.roleOverridesKey
            ] {
                defaults.removeObject(forKey: key)
            }
        }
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
    /// Past two thirds of this the cooldown grows; past all of it, it grows again.
    /// Reloads never stop for the day.
    public static let defaultMaxReloadsPerDay: Int = 60
    public static let reducedMinimumInterval: TimeInterval = 600
    public static let exhaustedMinimumInterval: TimeInterval = 1200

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
    /// one trailing catch-up reload once the burst settles and slowing down as the
    /// daily budget is used up.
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
            let elapsed = now.timeIntervalSince(existing.lastReloadAt)
            let minuteJump = totalMinutes - existing.lastReloadTotalMinutes
            let used = existing.reloadsToday
            let isDegraded = used * 3 >= maxReloadsPerDay * 2
            let interval = used >= maxReloadsPerDay
                ? max(minimumInterval, exhaustedMinimumInterval)
                : (isDegraded ? max(minimumInterval, reducedMinimumInterval) : minimumInterval)
            if elapsed >= interval {
                allowed = true
            } else if !isDegraded && minuteJump >= catchUpJumpMinutes && elapsed >= catchUpMinimumInterval {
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
        calendar: Calendar = .current,
        rollsOverToNewDay: Bool = false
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

        // A new day with nothing recorded yet starts from zero (plus today's manual
        // entries) instead of carrying yesterday's Screen Time totals forward.
        if rollsOverToNewDay, input.allowsLiveScreenTimeOverlay, !input.explicitlyStale, !appSnapshotIsFromToday,
           let previous = input.lastUpdatedAt, previous < now {
            let work = max(0, manualWorkForToday)
            let relax = max(0, manualRelaxForToday)
            let formatter = DateFormatter()
            formatter.calendar = calendar
            formatter.timeZone = calendar.timeZone
            formatter.dateFormat = "EEE, MMM d"
            return WidgetLiveMergeResult(
                rawWorkMinutes: 0,
                rawRelaxMinutes: 0,
                manualWorkAdjustmentMinutes: manualWorkForToday,
                manualRelaxAdjustmentMinutes: manualRelaxForToday,
                workMinutes: work,
                relaxMinutes: relax,
                ratioFormatted: WidgetFaceFormatting.ratio(work: work, relax: relax),
                todayDateLabel: formatter.string(from: now),
                lastUpdatedAt: calendar.startOfDay(for: now),
                isStale: false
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
            let logWork = max(log.totalWorkMinutes, eventWork)
            let logRelax = max(log.totalRelaxMinutes, eventRelax)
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

    /// The widget can only count the device it runs on, while the app also adds
    /// synced devices, so live numbers say which device they cover.
    public static func scopeLabel(dataSource: String, isPad: Bool = isPadDevice) -> String? {
        guard dataSource == "liveScreenTime" else { return nil }
        return isPad ? "This iPad" : "This iPhone"
    }

    public static var isPadDevice: Bool {
        #if canImport(UIKit)
        return UITraitCollection.current.userInterfaceIdiom == .pad
        #else
        return false
        #endif
    }

    /// Small face header: the scope takes the place of the title.
    public var compactTitle: String { scopeLabel?.uppercased() ?? "DAILY RATIO" }

    public var titleAccessibilityLabel: String {
        ["Daily ratio", scopeLabel].compactMap { $0 }.joined(separator: ", ")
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
    // Widget faces are dark in both appearances. Values live in `BalanceDesign`.
    public static let background = BalanceDesign.Dark.ground
    public static let raised = BalanceDesign.Dark.raised
    public static let work = BalanceDesign.Dark.work
    /// Relax carries the alert red, the same signal the app uses for Relax time and warnings.
    public static let relax = BalanceDesign.Dark.relax
    public static let alert = relax
    public static let accent = BalanceDesign.Dark.action
    public static let textPrimary = BalanceDesign.Dark.ink
    public static let textSecondary = BalanceDesign.Dark.ink2
    public static let border = BalanceDesign.Dark.rule
    public static let divider = BalanceDesign.Dark.rule

    /// SF Pro at a fixed size: a widget face has a fixed canvas.
    public static func label(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        Font.system(size: size, weight: weight)
    }

    public static func metric(size: CGFloat) -> Font {
        BalanceDesign.number(size: size)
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

    public init(face: WidgetFaceData, size: CGFloat = 9) {
        self.face = face
        self.size = size
    }

    public var body: some View {
        HStack(spacing: 3) {
            Image(systemName: face.updatedSymbol)
                .font(.system(size: size - 1))
            Text(face.updatedText)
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
                Text(face.compactTitle)
                    .accessibilityLabel(face.titleAccessibilityLabel)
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
                Text("\(face.compactTitle) • \(face.dateLabel.uppercased())")
                    .accessibilityLabel("\(face.titleAccessibilityLabel), \(face.dateLabel)")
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

                    BalanceWidgetUpdatedLabel(face: face, size: 9)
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
                Text(face.scopeLabel.map { "DAILY RATIO • \($0.uppercased())" } ?? "DAILY RATIO")
                    .accessibilityLabel(face.titleAccessibilityLabel)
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

                BalanceWidgetUpdatedLabel(face: face, size: 10)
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
    case grab, detent, boundary, endStop, release

    public var logName: String { rawValue }
}

/// Console: subsystem com.projectstreak.balance, category haptics. Never log usage data here.
public enum HapticLog {
    public static let logger = Logger(subsystem: "com.projectstreak.balance", category: "haptics")
}

/// Detent rules shared by the live Overview's host dial and the local dial.
public enum DialHaptics {
    /// The ends of a spin, just short of the top on either side.
    public static let minDegrees = 4.0
    public static let maxDegrees = 356.0
    /// 1 : 1, with the handle at the bottom.
    public static let boundaryDegrees = 180.0

    /// The feedback owed for moving the dial from `old` to `new`, or nil for none.
    /// An end stop wins over the 1:1 boundary, which wins over a plain detent.
    public static func event(from old: Double, to new: Double) -> ReportHapticKind? {
        if (new >= maxDegrees && old < maxDegrees) || (new <= minDegrees && old > minDegrees) {
            return .endStop
        }
        if (old >= boundaryDegrees) != (new >= boundaryDegrees) { return .boundary }
        if detentStep(degrees: old) != detentStep(degrees: new) { return .detent }
        return nil
    }

    /// Counts ratio ticks: every 0.1 below 3 : 1, every 0.5 from there up.
    private static func detentStep(degrees: Double) -> Int {
        let ratio = DialMapping.ratio(degrees: min(maxDegrees, max(0, degrees)))
        // The nudge keeps a ratio that lands on a step from rounding down past it.
        if ratio < 3 { return Int((ratio * 10 + 1e-9).rounded(.down)) }
        return 30 + Int(((ratio - 3) * 2 + 1e-9).rounded(.down))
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

// MARK: - Shared Overview Dial

// The live Overview dial is drawn twice: by the report extension (true ratio) and by
// the app while a finger spins it (preview). Everything both sides must agree on lives
// here, so the two drawings land on the same pixels.

/// Angle <-> ratio mapping. The work arc starts at the top and runs clockwise for
/// work / (work + relax) of the circle, so 1 : 1 is at the bottom.
public enum DialMapping {
    /// Work over relax at `degrees`. Infinite at 360.
    public static func ratio(degrees: Double) -> Double {
        degrees >= 360 ? .infinity : max(0, degrees) / (360 - max(0, degrees))
    }

    public static func ratioText(degrees: Double) -> String {
        let ratio = ratio(degrees: degrees)
        guard ratio.isFinite else { return "—" }
        return ratio < 0.05 ? "< 0.1 : 1" : String(format: "%.1f : 1", ratio)
    }

    /// The resting position of the ring for a day's totals, from 0 (all relax) to
    /// 360 (all work). Nil when there is no time to split.
    public static func degrees(workMinutes: Int, relaxMinutes: Int) -> Double? {
        let work = max(0, workMinutes)
        let total = work + max(0, relaxMinutes)
        guard total > 0 else { return nil }
        return 360 * Double(work) / Double(total)
    }

    /// Where a finger is around `center`, in (-180, 180].
    public static func fingerDegrees(_ point: CGPoint, center: CGPoint) -> Double {
        atan2(point.x - center.x, center.y - point.y) * 180 / .pi
    }
}

/// One drag of the host dial. The handle sits under the finger (absolute angle). The
/// finger is followed across turns, so neither the top nor the bottom makes it jump.
public struct DialSpin: Equatable {
    private var raw: Double

    public init(fingerDegrees: Double) {
        raw = fingerDegrees < 0 ? fingerDegrees + 360 : fingerDegrees
    }

    public var degrees: Double {
        min(DialHaptics.maxDegrees, max(DialHaptics.minDegrees, raw))
    }

    /// How far the finger has turned past an end stop. Negative below the low one.
    public var overshoot: Double { raw - degrees }

    public mutating func move(toFingerDegrees finger: Double) {
        raw += (finger - raw).remainder(dividingBy: 360)
        // Past an end stop, never owe more than one turn to get back.
        if raw >= DialHaptics.maxDegrees + 360 { raw -= 360 }
        if raw <= DialHaptics.minDegrees - 360 { raw += 360 }
    }
}

/// Geometry of the pinned dial card, derived only from the size of the view that holds
/// it. The extension and the app's overlay get the same size, so they agree.
public struct DialCardLayout: Equatable {
    public static let gutter: CGFloat = 20
    public static let outerInset: CGFloat = 4
    public static let padding: CGFloat = 12
    public static let headerHeight: CGFloat = 18
    public static let headerGap: CGFloat = 6
    public static let maxDiameter: CGFloat = 196
    /// Room kept on each side of the ring for the work and relax figures.
    public static let sideColumn: CGFloat = 66
    public static let hitWidth: CGFloat = 56

    public let card: CGRect
    public let ringCenter: CGPoint
    /// The frame of the whole dial.
    public let diameter: CGFloat

    /// A dial of a given size, for a card that lays itself out.
    public init(diameter: CGFloat) {
        card = .zero
        ringCenter = CGPoint(x: diameter / 2, y: diameter / 2)
        self.diameter = diameter
    }

    public init(size: CGSize) {
        card = CGRect(
            x: Self.gutter,
            y: Self.outerInset,
            width: max(0, size.width - 2 * Self.gutter),
            height: max(0, size.height - 2 * Self.outerInset)
        )
        let areaTop = card.minY + Self.padding + Self.headerHeight + Self.headerGap
        let areaHeight = max(0, card.maxY - Self.padding - areaTop)
        diameter = max(0, min(
            Self.maxDiameter,
            areaHeight - 8,
            card.width - 2 * (Self.padding + Self.sideColumn)
        ))
        ringCenter = CGPoint(x: card.midX, y: areaTop + areaHeight / 2)
    }

    public var trackDiameter: CGFloat { max(0, diameter - 24) }
    /// Fonts shrink with the ring.
    public var scale: CGFloat { diameter / Self.maxDiameter }
}

/// The ring band that takes touches, for a frame of `trackDiameter`. The centre and
/// the rest of the card stay untouched.
public struct DialRingShape: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        Circle().path(in: rect).strokedPath(StrokeStyle(lineWidth: DialCardLayout.hitWidth))
    }
}

/// Fonts and colours, supplied by whichever theme the drawing process has.
public struct DialFaceStyle {
    let ratioFont: Font
    let badgeFont: Font
    let textPrimary: Color
    let divider: Color
    let work: Color
    let relax: Color
    /// What the dial sits on. It rims the handle, which makes the gap between the arcs.
    let surface: Color

    public init(
        ratioFont: Font,
        badgeFont: Font,
        textPrimary: Color,
        divider: Color,
        work: Color,
        relax: Color,
        surface: Color = BalanceDesign.surface
    ) {
        self.ratioFont = ratioFont
        self.badgeFont = badgeFont
        self.textPrimary = textPrimary
        self.divider = divider
        self.work = work
        self.relax = relax
        self.surface = surface
    }
}

/// The ring that work and relax share, its handle and the centre text.
public struct DialFace: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasAppeared = false

    private static let lineWidth: CGFloat = 12
    private static let topGap: CGFloat = 3

    let degrees: Double?
    let ratioText: String
    let badgeText: String
    let badgeColor: Color
    let layout: DialCardLayout
    let style: DialFaceStyle
    let growsIn: Bool
    let animatesChanges: Bool

    /// `degrees` is the work share of the circle, or nil for no data: an empty track,
    /// no handle and only `badgeText`. `growsIn` draws both arcs out from the top on
    /// first appearance. Pass `animatesChanges: false` while a finger drives the value.
    public init(
        degrees: Double?,
        ratioText: String,
        badgeText: String,
        badgeColor: Color,
        layout: DialCardLayout,
        style: DialFaceStyle,
        growsIn: Bool = false,
        animatesChanges: Bool = true
    ) {
        self.degrees = degrees
        self.ratioText = ratioText
        self.badgeText = badgeText
        self.badgeColor = badgeColor
        self.layout = layout
        self.style = style
        self.growsIn = growsIn
        self.animatesChanges = animatesChanges
    }

    public var body: some View {
        let track = layout.trackDiameter

        ZStack {
            ring(track: track)

            VStack(spacing: 4) {
                if degrees != nil {
                    Text(ratioText)
                        .font(style.ratioFont)
                        .foregroundStyle(style.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.4)
                        .contentTransition(reduceMotion ? .opacity : .numericText())
                }

                Text(badgeText)
                    .font(style.badgeFont)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(badgeColor)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
            }
            .frame(width: max(0, track - 24))
            .animation(BalanceMotion.animation(animatesChanges ? BalanceMotion.settle : BalanceMotion.quick,
                                               reduceMotion: reduceMotion, fades: true),
                       value: ratioText)
        }
        .frame(width: layout.diameter, height: layout.diameter)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .onAppear {
            guard growsIn, !hasAppeared else { return }
            withAnimation(BalanceMotion.animation(BalanceMotion.arrive, reduceMotion: reduceMotion, fades: true)) {
                hasAppeared = true
            }
        }
    }

    private func ring(track: CGFloat) -> some View {
        let isWaiting = growsIn && !hasAppeared
        // Reduce Motion fades the finished ring in instead of growing it.
        let progress: Double = isWaiting && !reduceMotion ? 0 : 1
        let angle = min(360, max(0, degrees ?? 0))
        let isShared = angle > 0 && angle < 360
        // Round caps reach half a line width past each end.
        let inset = isShared && track > 0
            ? Double((Self.lineWidth + Self.topGap) / track) * 180 / .pi
            : 0
        let workEnd = max(inset, angle)
        let relaxStart = min(360 - inset, angle)

        return ZStack {
            Circle()
                .stroke(style.divider, lineWidth: Self.lineWidth)
                .opacity(degrees == nil ? 1 : 1 - progress)

            if degrees != nil {
                ZStack {
                    arc(from: inset, to: inset + (workEnd - inset) * progress, color: style.work)
                        .opacity(workEnd > inset ? progress : 0)
                    arc(from: 360 - inset - (360 - inset - relaxStart) * progress, to: 360 - inset, color: style.relax)
                        .opacity(relaxStart < 360 - inset ? progress : 0)

                    Circle()
                        .fill(style.textPrimary)
                        .frame(width: 14, height: 14)
                        .padding(3)
                        .background(Circle().fill(style.surface))
                        .offset(y: -track / 2)
                        .rotationEffect(.degrees(angle))
                        .opacity(progress)
                }
                .opacity(isWaiting && reduceMotion ? 0 : 1)
            }
        }
        .frame(width: track, height: track)
        .animation(animatesChanges
                   ? BalanceMotion.animation(BalanceMotion.settle, reduceMotion: reduceMotion)
                   : nil,
                   value: degrees)
    }

    private func arc(from start: Double, to end: Double, color: Color) -> some View {
        Circle()
            .trim(from: start / 360, to: end / 360)
            .stroke(color, style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round))
            .rotationEffect(.degrees(-90))
    }
}

// MARK: - Report Subpage Signal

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

// MARK: - App Name Resolution

/// Metrics shared by every app, site and category row, so iPhone, iPad, Mac and web
/// rows look the same in the host app and in the report extension.
public enum AppRowMetrics {
    public static let nameSize: CGFloat = 17
    public static let iconSize: CGFloat = 28
    public static let spacing: CGFloat = 12
}

/// One place that turns what Screen Time reports into the name shown on screen.
///
/// It only changes what is shown. Saved work and relax tags are keyed by
/// `externalKey(prefix:identifier:)` over the bundle ID or `legacyNameHint`, which
/// must keep producing the values that earlier builds produced.
public enum AppNameResolver {
    /// A readable name, or `nil` when neither input holds one.
    public static func resolve(displayName: String?, bundleIdentifier: String?) -> String? {
        let name = trimmed(displayName)
        let bundle = trimmed(bundleIdentifier)

        if !name.isEmpty, !looksLikeIdentifier(name), !isOpaque(name) {
            return tidied(name)
        }
        for candidate in [bundle, name] where !candidate.isEmpty {
            if let known = knownName(forBundleIdentifier: candidate) { return known }
        }
        for candidate in [name, bundle] where !candidate.isEmpty {
            if let readable = humanize(candidate) { return readable }
        }
        return nil
    }

    /// For a stored string that may be a name, a bundle ID or a token.
    public static func displayName(_ raw: String, fallback: String = "App") -> String {
        resolve(displayName: raw, bundleIdentifier: nil) ?? fallback
    }

    // MARK: Stable keys (do not change the output of anything in this section)

    public static func externalKey(prefix: String, identifier: String) -> String {
        let hex = SHA256.hash(data: Data(identifier.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
        return "token.ext.\(prefix).\(hex)"
    }

    /// The name earlier builds derived. It is still the key identifier for an app
    /// that reports no bundle ID, so it is frozen and never shown.
    public static func legacyNameHint(
        displayName: String?,
        bundleIdentifier: String?,
        categoryName: String?,
        deviceLabel: String
    ) -> String {
        if let displayName, !displayName.isEmpty {
            return legacyLooksLikeBundleIdentifier(displayName) ? legacyHumanize(displayName) : displayName
        }
        if let bundleIdentifier, !bundleIdentifier.isEmpty {
            return legacyHumanize(bundleIdentifier)
        }
        if let categoryName, !categoryName.isEmpty {
            return "\(categoryName) (\(deviceLabel))"
        }
        return "\(deviceLabel) App"
    }

    private static func legacyLooksLikeBundleIdentifier(_ raw: String) -> Bool {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.contains("."), !value.contains(" ") else { return false }
        let parts = value.split(separator: ".").map { $0.lowercased() }
        guard parts.count >= 3 else { return false }
        let prefixes: Set<String> = [
            "com", "org", "net", "io", "app", "dev", "co", "me", "ai",
            "edu", "gov", "us", "uk", "de", "jp", "cn", "tv", "gg", "xyz", "apple"
        ]
        return prefixes.contains(parts[0])
    }

    private static func legacyHumanize(_ raw: String) -> String {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.contains("."), !value.contains(" ") else { return value }
        if value.lowercased().hasPrefix("com.nvidia.gfnpc") {
            return "GeForce NOW"
        }
        let parts = value.split(separator: ".").map(String.init)
        guard parts.count >= 3 else { return value }
        let generic: Set<String> = [
            "app", "mac", "ios", "client", "helper", "mall", "desktop", "launcher", "macos"
        ]
        func capitalized(_ part: String) -> String { part.prefix(1).uppercased() + part.dropFirst() }
        if let last = parts.last, !generic.contains(last.lowercased()) {
            return capitalized(last)
        }
        let vendor = parts[1]
        if parts.count == 3 { return capitalized(vendor) }
        let product = parts[2]
        if generic.contains(product.lowercased()) || product.lowercased() == vendor.lowercased() {
            return capitalized(vendor)
        }
        return "\(capitalized(vendor)) \(capitalized(product))"
    }

    // MARK: Recognition

    private static let reverseDNSPrefixes: Set<String> = [
        "com", "org", "net", "io", "app", "dev", "co", "me", "ai", "edu", "gov",
        "us", "uk", "de", "jp", "cn", "tv", "gg", "xyz", "apple", "ru", "so", "sh", "md", "is"
    ]

    /// Trailing bundle ID parts that name a platform or a helper process, not the app.
    private static let genericParts: Set<String> = [
        "app", "mac", "macos", "osx", "ios", "ipad", "iphone", "mobile", "desktop", "client",
        "helper", "launcher", "mall", "renderer", "gpu", "plugin", "agent", "shipit"
    ]

    private static func trimmed(_ raw: String?) -> String {
        (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func matches(_ value: String, _ pattern: String) -> Bool {
        value.range(of: pattern, options: .regularExpression) != nil
    }

    private static func looksLikeIdentifier(_ value: String) -> Bool {
        if value.hasPrefix("token.") { return true }
        guard value.contains("."), !value.contains(" ") else { return false }
        let parts = value.split(separator: ".").map(String.init)
        if parts.count >= 2, isTeamID(parts[0]) { return true }
        // Case sensitive on purpose: "Booking.com" and "Node.js" are names.
        if parts.count >= 3, reverseDNSPrefixes.contains(parts[0].lowercased()) { return true }
        return parts.count == 2 && (parts[0] == "com" || parts[0] == "org")
    }

    private static func isTeamID(_ value: String) -> Bool {
        matches(value, "^(?=.*[0-9])(?=.*[A-Z])[A-Z0-9]{10}$")
    }

    /// UUIDs, hashes and tokens: nothing a person can read.
    private static func isOpaque(_ value: String) -> Bool {
        if value.hasPrefix("token.") || isTeamID(value) { return true }
        if matches(value, "[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}") { return true }
        if matches(value, "^(?=.*[0-9])[0-9A-Fa-f]{8,}$") { return true }
        return matches(value, "^(?=(?:.*[0-9]){4})(?=.*[A-Za-z])[A-Za-z0-9+/=]{20,}$")
    }

    /// Cleans a real name without rewording it.
    private static func tidied(_ name: String) -> String {
        var value = name
        if value.count > 4, value.lowercased().hasSuffix(".app") { value = String(value.dropLast(4)) }
        let withoutHelper = value.replacingOccurrences(
            of: " Helper( \\([^)]*\\))?$", with: "", options: .regularExpression
        )
        if withoutHelper != value, namesByCompactForm[compact(withoutHelper)] != nil { value = withoutHelper }
        // "VisualStudioCode" and "Google_Chrome" are a known name with the spaces lost.
        if !value.contains(" "), let known = namesByCompactForm[compact(value)], known.contains(" ") {
            return known
        }
        if value.contains("_") { return words(value) }
        return value
    }

    private static func compact(_ value: String) -> String {
        value.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    private static func knownName(forBundleIdentifier identifier: String) -> String? {
        var parts = identifier.lowercased().split(separator: ".").map(String.init)
        if let first = identifier.split(separator: ".").first, isTeamID(String(first)) { parts.removeFirst() }
        while !parts.isEmpty {
            if let name = knownNames[parts.joined(separator: ".")] { return name }
            guard let last = parts.last,
                  genericParts.contains(last) || matches(last, "^(v?[0-9]+|helper.*)$") else { break }
            parts.removeLast()
        }
        return identifier.lowercased().hasPrefix("com.nvidia.gfnpc") ? "GeForce NOW" : nil
    }

    // MARK: Humanizing

    private static func humanize(_ identifier: String) -> String? {
        var value = identifier
        if value.lowercased().hasSuffix(".app"), !looksLikeIdentifier(value) { value = String(value.dropLast(4)) }
        guard !isOpaque(value) else { return nil }

        var parts = value.split(separator: ".").map(String.init)
        if parts.count > 1, isTeamID(parts[0]) { parts.removeFirst() }
        if parts.count > 1, reverseDNSPrefixes.contains(parts[0].lowercased()) { parts.removeFirst() }
        while parts.count > 1, let last = parts.last,
              genericParts.contains(last.lowercased()) || isTeamID(last) || matches(last, "^v?[0-9]+$") {
            parts.removeLast()
        }
        guard var best = parts.last, !isOpaque(best) else { return nil }
        if parts.count > 1, ["pro", "beta", "lite", "free", "nightly", "dev"].contains(best.lowercased()) {
            best = parts[parts.count - 2] + " " + best
        }
        let result = words(best)
        return result.count > 1 ? result : nil
    }

    private static let brandWords: [String] = [
        "YouTube", "GitHub", "GitLab", "LinkedIn", "WhatsApp", "TikTok", "ChatGPT", "PayPal",
        "OneDrive", "OneNote", "FaceTime", "WeChat", "DaVinci", "iTerm", "macOS", "iCloud"
    ]

    private static let brandSpellings: [String: String] = {
        var spellings = Dictionary(uniqueKeysWithValues: brandWords.map { ($0.lowercased(), $0) })
        for (key, value) in ["vscode": "VS Code", "ios": "iOS", "ai": "AI", "tv": "TV",
                             "vpn": "VPN", "pdf": "PDF", "iterm2": "iTerm", "vlc": "VLC", "obs": "OBS"] {
            spellings[key] = value
        }
        return spellings
    }()

    /// Splits camelCase, `-`, `_` and trailing digits, keeping brand spellings and acronyms.
    private static func words(_ raw: String) -> String {
        var value = raw.replacingOccurrences(of: "[-_]+", with: " ", options: .regularExpression)
        if let known = namesByCompactForm[compact(value)] { return known }

        // Hide brand words so the camelCase rules cannot split them.
        var hidden: [String] = []
        for brand in brandWords where value.contains(brand) {
            value = value.replacingOccurrences(of: brand, with: " {\(hidden.count)} ")
            hidden.append(brand)
        }
        for (pattern, template) in [
            ("([a-z]{2})([A-Z])", "$1 $2"),
            ("([A-Z]+)([A-Z][a-z]{2})", "$1 $2"),
            ("([A-Za-z]{3})([0-9]+)(?![A-Za-z])", "$1 $2")
        ] {
            value = value.replacingOccurrences(of: pattern, with: template, options: .regularExpression)
        }
        return value.split(separator: " ").map { piece -> String in
            let word = String(piece)
            if word.hasPrefix("{"), let index = Int(word.dropFirst().dropLast()), hidden.indices.contains(index) {
                return hidden[index]
            }
            if let brand = brandSpellings[word.lowercased()] { return brand }
            guard word == word.lowercased() else { return word }
            return word.prefix(1).uppercased() + word.dropFirst()
        }
        .joined(separator: " ")
    }

    // MARK: Known apps

    private static let namesByCompactForm: [String: String] = Dictionary(
        (Array(knownNames.values) + ["Visual Studio Code"]).map { (compact($0), $0) },
        uniquingKeysWith: { first, _ in first }
    )

    /// Keys are lowercased bundle IDs.
    private static let knownNames: [String: String] = [
        // Apple
        "com.apple.safari": "Safari", "com.apple.mobilesafari": "Safari",
        "com.apple.mail": "Mail", "com.apple.mobilemail": "Mail",
        "com.apple.mobilesms": "Messages", "com.apple.ichat": "Messages",
        "com.apple.ical": "Calendar", "com.apple.mobilecal": "Calendar",
        "com.apple.notes": "Notes", "com.apple.mobilenotes": "Notes",
        "com.apple.reminders": "Reminders", "com.apple.finder": "Finder",
        "com.apple.systempreferences": "System Settings", "com.apple.preferences": "Settings",
        "com.apple.preview": "Preview", "com.apple.textedit": "TextEdit",
        "com.apple.terminal": "Terminal", "com.apple.activitymonitor": "Activity Monitor",
        "com.apple.appstore": "App Store", "com.apple.facetime": "FaceTime",
        "com.apple.music": "Music", "com.apple.tv": "TV", "com.apple.podcasts": "Podcasts",
        "com.apple.photos": "Photos", "com.apple.mobileslideshow": "Photos",
        "com.apple.maps": "Maps", "com.apple.ibooksx": "Books", "com.apple.ibooks": "Books",
        "com.apple.news": "News", "com.apple.freeform": "Freeform", "com.apple.passwords": "Passwords",
        "com.apple.quicktimeplayerx": "QuickTime Player", "com.apple.dt.xcode": "Xcode",
        "com.apple.iphonesimulator": "Simulator", "com.apple.iwork.pages": "Pages",
        "com.apple.iwork.numbers": "Numbers", "com.apple.iwork.keynote": "Keynote",
        "com.apple.imovieapp": "iMovie", "com.apple.garageband10": "GarageBand",
        "com.apple.finalcut": "Final Cut Pro", "com.apple.logic10": "Logic Pro",
        "com.apple.shortcuts": "Shortcuts", "com.apple.calculator": "Calculator",
        "com.apple.weather": "Weather", "com.apple.clock": "Clock", "com.apple.voicememos": "Voice Memos",
        // Browsers
        "com.google.chrome": "Google Chrome", "com.google.chrome.canary": "Chrome Canary",
        "com.google.chrome.ios": "Google Chrome", "org.mozilla.firefox": "Firefox",
        "org.mozilla.ios.firefox": "Firefox", "com.microsoft.edgemac": "Microsoft Edge",
        "com.brave.browser": "Brave", "company.thebrowser.browser": "Arc", "company.thebrowser.dia": "Dia",
        "com.operasoftware.opera": "Opera", "com.vivaldi.vivaldi": "Vivaldi",
        "com.kagi.kagimacos": "Orion", "app.zen-browser.zen": "Zen",
        // Developer tools
        "com.microsoft.vscode": "VS Code", "com.microsoft.vscodeinsiders": "VS Code Insiders",
        "com.todesktop.230313mzl4w4u92": "Cursor", "com.exafunction.windsurf": "Windsurf",
        "dev.zed.zed": "Zed", "com.sublimetext.4": "Sublime Text",
        "com.jetbrains.intellij": "IntelliJ IDEA", "com.jetbrains.pycharm": "PyCharm",
        "com.jetbrains.webstorm": "WebStorm", "com.google.android.studio": "Android Studio",
        "com.github.githubclient": "GitHub Desktop", "com.docker.docker": "Docker",
        "com.postmanlabs.mac": "Postman",
        // Terminals
        "com.googlecode.iterm2": "iTerm", "dev.warp.warp-stable": "Warp",
        "com.mitchellh.ghostty": "Ghostty", "net.kovidgoyal.kitty": "kitty",
        "org.alacritty": "Alacritty", "io.alacritty": "Alacritty",
        "com.github.wez.wezterm": "WezTerm", "com.cmuxterm.app": "cmux",
        // AI
        "com.anthropic.claudefordesktop": "Claude", "com.anthropic.claude": "Claude",
        "com.openai.chat": "ChatGPT", "com.openai.codex": "Codex", "ai.perplexity.mac": "Perplexity",
        // Communication
        "com.tinyspeck.slackmacgap": "Slack", "com.tinyspeck.chatlyio": "Slack",
        "com.hnc.discord": "Discord", "com.hammerandchisel.discord": "Discord",
        "us.zoom.xos": "Zoom", "us.zoom.videomeetings": "Zoom",
        "com.microsoft.teams": "Microsoft Teams", "com.microsoft.teams2": "Microsoft Teams",
        "ru.keepcoder.telegram": "Telegram", "ph.telegra.telegraph": "Telegram",
        "org.telegram.desktop": "Telegram", "net.whatsapp.whatsapp": "WhatsApp",
        "org.whispersystems.signal-desktop": "Signal",
        // Productivity, media and design
        // Popular iPhone apps whose bundle ID holds an old or internal name.
        "com.zhiliaoapp.musically": "TikTok", "com.toyopagroup.picaboo": "Snapchat", "com.atebits.tweetie2": "X",
        "com.spotify.client": "Spotify", "notion.id": "Notion", "md.obsidian": "Obsidian",
        "com.figma.desktop": "Figma", "com.linear": "Linear", "com.todoist.mac.todoist": "Todoist",
        "com.culturedcode.thingsmac": "Things", "com.1password.1password": "1Password",
        "com.raycast.macos": "Raycast", "org.videolan.vlc": "VLC", "com.obsproject.obs-studio": "OBS",
        "com.valvesoftware.steam": "Steam",
        // Microsoft Office
        "com.microsoft.word": "Microsoft Word", "com.microsoft.excel": "Microsoft Excel",
        "com.microsoft.powerpoint": "Microsoft PowerPoint", "com.microsoft.outlook": "Microsoft Outlook",
        "com.microsoft.onenote.mac": "Microsoft OneNote", "com.microsoft.onedrive": "OneDrive",
        // Adobe
        "com.adobe.photoshop": "Adobe Photoshop", "com.adobe.illustrator": "Adobe Illustrator",
        "com.adobe.indesign": "Adobe InDesign", "com.adobe.aftereffects": "Adobe After Effects",
        "com.adobe.premierepro": "Adobe Premiere Pro", "com.adobe.lightroomcc": "Adobe Lightroom",
        "com.adobe.reader": "Adobe Acrobat Reader", "com.adobe.acrobat.pro": "Adobe Acrobat"
    ]
}
