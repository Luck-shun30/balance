import Foundation

// MARK: - Shared App Group Constants & Monitor Data Bridge

public enum ScreenTimeSharedConstants {
    public static let appGroupIdentifier = "group.com.projectstreak.balance.dev"

    public static let workSelectionKey = "com.projectstreak.workrelaxratio.familySelection.work.v2"
    public static let relaxSelectionKey = "com.projectstreak.workrelaxratio.familySelection.relax.v2"
    public static let excludedSelectionKey = "com.projectstreak.workrelaxratio.familySelection.excluded.v2"

    public static let monitorLogFileName = "monitor_daily_log_v1.json"

    public static let legacyDailyActivityName = "com.projectstreak.balance.dailyBalance"
    public static let workDailyActivityName = "com.projectstreak.balance.dailyWorkBalance"
    public static let relaxDailyActivityName = "com.projectstreak.balance.dailyRelaxBalance"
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

    /// Cumulative minutes that wake the monitor, one inner list per DeviceActivity schedule.
    /// Apple caps an app at 20 monitored activities and publishes no cap on events per activity,
    /// so each schedule stays at 20 events or fewer and Work plus Relax use six activities.
    /// Steps widen through the day because every wake also spends WidgetKit's daily reload
    /// budget (typically 40 to 70). The daily schedule ends at 23:59, so 23 hours is the last
    /// whole-hour step it can reach.
    public static let monitoringMilestoneTiers: [[Int]] = [
        [1, 2, 3, 5, 8, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55, 60, 75, 90, 105, 120],
        [135, 150, 165, 180, 195, 210, 225, 240, 255, 270, 285, 300, 315, 330, 345, 360, 390, 420, 450, 480],
        [510, 540, 570, 600, 630, 660, 690, 720, 780, 840, 900, 960, 1020, 1080, 1140, 1200, 1260, 1320, 1380]
    ]

    /// The first tier keeps the original activity name, so an update replaces the old schedule.
    public static func monitoringActivityName(base: String, tier: Int) -> String {
        tier == 0 ? base : "\(base).tier\(tier + 1)"
    }

    /// Every activity name the app has ever registered, for a clean restart.
    public static var allMonitoringActivityNames: [String] {
        [legacyDailyActivityName] + [workDailyActivityName, relaxDailyActivityName].flatMap { base in
            monitoringMilestoneTiers.indices.map { monitoringActivityName(base: base, tier: $0) }
        }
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
        guard let directoryURL else { return nil }
        let fileURL = directoryURL.appendingPathComponent(ScreenTimeSharedConstants.monitorLogFileName)
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(MonitorDailyLog.self, from: data)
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

    @discardableResult
    public static func recordThresholdReached(
        eventName: String,
        at date: Date = Date(),
        calendar: Calendar = .current,
        in directoryURL: URL? = defaultContainerDirectoryURL
    ) -> MonitorDailyLog? {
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
            return log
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
        return log
    }

    private static func saveLog(_ log: MonitorDailyLog, to directoryURL: URL) {
        let fileURL = directoryURL.appendingPathComponent(ScreenTimeSharedConstants.monitorLogFileName)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(log) else { return }
        try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        try? data.write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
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

    public init(
        updatedAt: Date = Date(),
        adjustmentsByDayKey: [String: SharedDayAdjustment] = [:],
        activeGoals: [SharedGoalConfig] = [],
        preferredChartStyleRaw: String = "bars",
        appWorkSplits: [String: Double]? = nil
    ) {
        self.updatedAt = updatedAt
        self.adjustmentsByDayKey = adjustmentsByDayKey
        self.activeGoals = activeGoals
        self.preferredChartStyleRaw = preferredChartStyleRaw
        self.appWorkSplits = appWorkSplits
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

// MARK: - Live Widget Totals (app snapshot + background monitor)

/// The one ratio format used by the app's own screens and the widgets.
public enum SharedRatioFormat {
    public static func display(workSeconds: Int, relaxSeconds: Int) -> String {
        guard relaxSeconds > 0 else { return "—" }
        guard workSeconds > 0 else { return "0.0 : 1" }
        let ratio = Double(workSeconds) / Double(relaxSeconds)
        if ratio < 0.1 { return "< 0.1 : 1" }
        return String(format: "%.1f : 1", (ratio * 10.0).rounded() / 10.0)
    }
}

/// The one goal sentence used by the app's own screens and the widgets.
public enum SharedGoalCopy {
    public static let workTargetType = "dailyWorkTarget"
    public static let relaxCeilingType = "dailyRelaxCeiling"
    public static let ratioRangeType = "workToRelaxRatioRange"

    /// `ratio` is unrounded. Pass nil when there is no relax time to compare against.
    public static func detail(
        typeRaw: String,
        targetMinutes: Int,
        minRatio: Double,
        maxRatio: Double,
        workMinutes: Int,
        relaxMinutes: Int,
        ratio: Double?
    ) -> String? {
        let target = max(1, targetMinutes)
        switch typeRaw {
        case workTargetType:
            if workMinutes < target {
                return "You have \(duration(target - workMinutes)) left to reach today’s work target."
            }
            if workMinutes == target {
                return "You reached today’s work target of \(duration(target))."
            }
            return "You reached today’s work target with \(duration(workMinutes - target)) above your \(duration(target)) goal."
        case relaxCeilingType:
            if relaxMinutes > target {
                return "You are \(duration(relaxMinutes - target)) over your relax limit today."
            }
            return "You have \(duration(target - relaxMinutes)) remaining under your \(duration(target)) relax ceiling."
        case ratioRangeType:
            let low = min(minRatio, maxRatio)
            let high = max(minRatio, maxRatio)
            guard let ratio else {
                return "No relax time recorded yet, so a ratio is not available to compare against \(String(format: "%.1f : 1 – %.1f : 1", low, high))."
            }
            if ratio < low {
                return String(format: "Current ratio (%.1f : 1) is below your %.1f : 1 minimum target.", ratio, low)
            }
            if ratio > high {
                return String(format: "Current ratio (%.1f : 1) is above your %.1f : 1 upper target.", ratio, high)
            }
            return String(format: "Current ratio (%.1f : 1) is within your %.1f : 1 to %.1f : 1 target range.", ratio, low, high)
        default:
            return nil
        }
    }

    private static func duration(_ minutes: Int) -> String {
        let hours = minutes / 60
        let rest = minutes % 60
        if hours == 0 { return "\(rest)m" }
        return rest == 0 ? "\(hours)h" : "\(hours)h \(rest)m"
    }
}

/// Stored with the widget snapshot. It says which part of the day's totals did not come from
/// the background monitor, so the widget can add newer monitor minutes without counting twice.
public struct WidgetTotalsBaseline: Codable, Equatable, Sendable {
    public static let sampleSource = "sampleData"
    public static let liveSource = "liveScreenTime"

    public var dayKey: String
    public var dataSourceRaw: String
    /// Signed: a manual correction can be larger than the time recorded so far.
    public var workSecondsWithoutMonitor: Int
    public var relaxSecondsWithoutMonitor: Int
    /// False when the app already used totals that replace the monitor for this day.
    public var addsMonitorMinutes: Bool

    public init(
        dayKey: String,
        dataSourceRaw: String,
        workSecondsWithoutMonitor: Int,
        relaxSecondsWithoutMonitor: Int,
        addsMonitorMinutes: Bool
    ) {
        self.dayKey = dayKey
        self.dataSourceRaw = dataSourceRaw
        self.workSecondsWithoutMonitor = workSecondsWithoutMonitor
        self.relaxSecondsWithoutMonitor = relaxSecondsWithoutMonitor
        self.addsMonitorMinutes = addsMonitorMinutes
    }
}

public struct WidgetLiveTotals: Equatable, Sendable {
    public var workSeconds: Int
    public var relaxSeconds: Int
    /// Nil when nothing has been recorded on this day yet.
    public var updatedAt: Date?
    /// True when any of the time comes from monitor milestones, which arrive in steps.
    public var isApproximate: Bool
    public var isNewDay: Bool

    public var workMinutes: Int { Int((Double(workSeconds) / 60.0).rounded()) }
    public var relaxMinutes: Int { Int((Double(relaxSeconds) / 60.0).rounded()) }
    public var ratioDisplay: String {
        SharedRatioFormat.display(workSeconds: workSeconds, relaxSeconds: relaxSeconds)
    }
    public var unroundedRatio: Double? {
        relaxSeconds > 0 ? Double(workSeconds) / Double(relaxSeconds) : nil
    }
}

public enum WidgetLiveTotalsResolver {
    /// Totals to show at `date`. Nil means the app's own snapshot is still the best answer.
    public static func resolve(
        baseline: WidgetTotalsBaseline,
        snapshotUpdatedAt: Date?,
        monitorLog: MonitorDailyLog?,
        adjustmentsByDayKey: [String: SharedDayAdjustment],
        at date: Date,
        calendar: Calendar = .current
    ) -> WidgetLiveTotals? {
        guard baseline.dataSourceRaw != WidgetTotalsBaseline.sampleSource else { return nil }
        let today = ScreenTimeMonitorBridge.dayKey(for: date, calendar: calendar)
        guard baseline.dayKey <= today else { return nil }

        let isLive = baseline.dataSourceRaw == WidgetTotalsBaseline.liveSource
        let log = isLive && monitorLog?.dayKey == today ? monitorLog : nil
        let isNewDay = baseline.dayKey != today

        let baseWork: Int
        let baseRelax: Int
        if isNewDay {
            let adjustment = adjustmentsByDayKey[today] ?? SharedDayAdjustment()
            baseWork = adjustment.workSeconds
            baseRelax = adjustment.relaxSeconds
        } else {
            guard log != nil, baseline.addsMonitorMinutes else { return nil }
            baseWork = baseline.workSecondsWithoutMonitor
            baseRelax = baseline.relaxSecondsWithoutMonitor
        }

        let monitorWork = (log?.highestWorkMinutes ?? 0) * 60
        let monitorRelax = (log?.highestRelaxMinutes ?? 0) * 60
        let hasMonitorTime = monitorWork + monitorRelax > 0
        let candidates = [isNewDay ? nil : snapshotUpdatedAt, hasMonitorTime ? log?.lastUpdatedAt : nil]

        return WidgetLiveTotals(
            workSeconds: max(0, baseWork + monitorWork),
            relaxSeconds: max(0, baseRelax + monitorRelax),
            updatedAt: candidates.compactMap { $0 }.max(),
            isApproximate: hasMonitorTime,
            isNewDay: isNewDay
        )
    }

    /// Day keys and short labels for the seven days that end on `date`, oldest first.
    public static func lastSevenDays(
        endingAt date: Date,
        calendar: Calendar = .current
    ) -> [(dayKey: String, label: String)] {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "MMM d"
        return (0..<7).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: date) else { return nil }
            return (ScreenTimeMonitorBridge.dayKey(for: day, calendar: calendar), formatter.string(from: day))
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
