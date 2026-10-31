import Foundation
import Combine
#if canImport(WidgetKit)
import WidgetKit
#endif
#if canImport(UIKit)
import UIKit
#endif

public struct PersistedAppStatePayload: Codable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var preferences: UserPreferences
    public var classifications: [AppClassification]
    public var personalBuckets: [UsageBucket]
    public var personalAdjustments: [ManualAdjustment]
    public var sampleAdjustments: [ManualAdjustment]
    public var goals: [Goal]
    public var refreshState: RefreshState
    public var permissionState: ScreenTimePermissionState

    public init(
        schemaVersion: Int = PersistedAppStatePayload.currentSchemaVersion,
        preferences: UserPreferences,
        classifications: [AppClassification],
        personalBuckets: [UsageBucket],
        personalAdjustments: [ManualAdjustment],
        sampleAdjustments: [ManualAdjustment],
        goals: [Goal],
        refreshState: RefreshState,
        permissionState: ScreenTimePermissionState
    ) {
        self.schemaVersion = schemaVersion
        self.preferences = preferences
        self.classifications = classifications
        self.personalBuckets = personalBuckets
        self.personalAdjustments = personalAdjustments
        self.sampleAdjustments = sampleAdjustments
        self.goals = goals
        self.refreshState = refreshState
        self.permissionState = permissionState
    }
}

public enum WidgetBridgeStore {
    public static let appGroupIdentifier = "group.com.projectstreak.workrelaxratio"
    public static let snapshotKey = "com.projectstreak.workrelaxratio.widgetSnapshot.v1"

    public static func saveSnapshot(_ snapshot: WidgetSnapshot) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(snapshot) else { return }
        if let groupDefaults = UserDefaults(suiteName: appGroupIdentifier) {
            groupDefaults.set(data, forKey: snapshotKey)
        }
        UserDefaults.standard.set(data, forKey: snapshotKey)
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }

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
        return WidgetSnapshot()
    }
}

@MainActor
public final class AppDataStore: ObservableObject {
    @Published public var preferences: UserPreferences
    @Published public var classifications: [AppClassification]
    @Published public var personalBuckets: [UsageBucket]
    @Published public var personalAdjustments: [ManualAdjustment]
    @Published public var sampleAdjustments: [ManualAdjustment]
    @Published public var goals: [Goal]
    @Published public var refreshState: RefreshState
    @Published public var permissionState: ScreenTimePermissionState

    // Navigation & contextual UI state
    @Published public var selectedTab: AppTab = .overview
    @Published public var selectedTrendsRange: AnalyticsRangePreset = .trailing30Days
    @Published public var customRangeStart: Date
    @Published public var customRangeEnd: Date
    @Published public var customRangeErrorMessage: String?
    @Published public var storageErrorBanner: String?

    // Cached sample buckets
    private var cachedSampleBuckets: [UsageBucket] = []

    // Undo stack for manual adjustments
    @Published public private(set) var lastAdjustmentUndoDescription: String?
    private var previousPersonalAdjustmentsSnapshot: [ManualAdjustment]?
    private var previousSampleAdjustmentsSnapshot: [ManualAdjustment]?

    private let storageFileURL: URL?

    public enum AppTab: String, CaseIterable, Identifiable, Sendable {
        case overview
        case trends
        case settings

        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .overview: return "Overview"
            case .trends: return "Trends"
            case .settings: return "Settings"
            }
        }

        public var symbolName: String {
            switch self {
            case .overview: return "gauge.with.dots.needle.bottom.50percent"
            case .trends: return "chart.bar.xaxis"
            case .settings: return "gearshape"
            }
        }
    }

    public init(inMemoryOnly: Bool = false, initialNow: Date = Date()) {
        let defaultPrefs = UserPreferences()
        let cal = UsageAggregationEngine.makeCalendar(
            timeZone: TimeZone(identifier: defaultPrefs.timeZoneIdentifier) ?? .current,
            firstWeekday: defaultPrefs.weekStartWeekday
        )
        let todayStart = cal.startOfDay(for: initialNow)
        self.customRangeStart = cal.date(byAdding: .day, value: -13, to: todayStart) ?? todayStart
        self.customRangeEnd = todayStart

        if inMemoryOnly {
            self.storageFileURL = nil
        } else {
            let fm = FileManager.default
            let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            let dir = appSupport?.appendingPathComponent("WorkRelaxRatio", isDirectory: true)
            if let dir {
                try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
                self.storageFileURL = dir.appendingPathComponent("state_v1.json")
            } else {
                self.storageFileURL = nil
            }
        }

        // Default initialization before attempting disk load
        self.preferences = defaultPrefs
        self.classifications = SampleDataGenerator.defaultAppClassifications(referenceDate: initialNow)
        self.personalBuckets = []
        self.personalAdjustments = []
        self.sampleAdjustments = SampleDataGenerator.sampleManualAdjustments(calendar: cal, now: initialNow)
        self.goals = SampleDataGenerator.defaultGoals(referenceDate: initialNow)
        self.refreshState = RefreshState(
            status: .fresh,
            lastAttemptAt: initialNow,
            lastSuccessAt: initialNow,
            failureCategory: .none,
            staleSince: nil
        )
        self.permissionState = .notDetermined

        self.cachedSampleBuckets = SampleDataGenerator.sampleUsageBuckets(calendar: cal, now: initialNow)

        if !inMemoryOnly {
            loadFromDisk()
        }

        // Launch arguments support for automated verification & Simulator testing
        let args = ProcessInfo.processInfo.arguments
        if args.contains("--skip-onboarding") {
            self.preferences.hasCompletedOnboarding = true
            self.preferences.onboardingStep = .completed
        }
        if args.contains("--reset-onboarding") {
            self.preferences.hasCompletedOnboarding = false
            self.preferences.onboardingStep = .welcome
        }
        if args.contains("--sample-mode") {
            self.preferences.activeDataSource = .sampleData
        }
        if args.contains("--manual-mode") {
            self.preferences.activeDataSource = .manualOnly
        }
        if args.contains("--tab-trends") {
            self.selectedTab = .trends
        }
        if args.contains("--tab-settings") {
            self.selectedTab = .settings
        }
        if args.contains("--theme-light") {
            self.preferences.appearance = .light
        }
        if args.contains("--theme-dark") {
            self.preferences.appearance = .dark
        }
        if args.contains("--theme-system") {
            self.preferences.appearance = .system
        }
        if args.contains("--stale-state") {
            self.refreshState.status = .stale
            self.refreshState.lastSuccessAt = initialNow.addingTimeInterval(-3600 * 6)
            self.refreshState.staleSince = initialNow.addingTimeInterval(-3600 * 3)
        }

        syncWidgetSnapshot(now: initialNow)
    }

    // MARK: - Active Calendar & Data Accessors

    public var activeCalendar: Calendar {
        let tz = TimeZone(identifier: preferences.timeZoneIdentifier) ?? .current
        return UsageAggregationEngine.makeCalendar(timeZone: tz, firstWeekday: preferences.weekStartWeekday)
    }

    public var classificationMap: [String: AppClassification] {
        Dictionary(uniqueKeysWithValues: classifications.map { ($0.stableTokenID, $0) })
    }

    public var activeBuckets: [UsageBucket] {
        switch preferences.activeDataSource {
        case .sampleData:
            return cachedSampleBuckets
        case .manualOnly, .liveScreenTime:
            return personalBuckets
        }
    }

    public var activeAdjustments: [ManualAdjustment] {
        switch preferences.activeDataSource {
        case .sampleData:
            return sampleAdjustments.sorted { $0.createdAt > $1.createdAt }
        case .manualOnly, .liveScreenTime:
            return personalAdjustments.sorted { $0.createdAt > $1.createdAt }
        }
    }

    // MARK: - Reports

    public func todayReport(now: Date = Date()) -> PeriodReportSummary {
        UsageAggregationEngine.generateReport(
            preset: .today,
            buckets: activeBuckets,
            classifications: classificationMap,
            adjustments: activeAdjustments,
            goals: goals,
            calendar: activeCalendar,
            now: now
        )
    }

    public func report(for preset: AnalyticsRangePreset, now: Date = Date()) -> PeriodReportSummary {
        UsageAggregationEngine.generateReport(
            preset: preset,
            customStart: customRangeStart,
            customEnd: customRangeEnd,
            buckets: activeBuckets,
            classifications: classificationMap,
            adjustments: activeAdjustments,
            goals: goals,
            calendar: activeCalendar,
            now: now
        )
    }

    public func updateCustomRange(start: Date, end: Date) -> Bool {
        do {
            let validated = try UsageAggregationEngine.validateCustomRange(
                startDate: start,
                endDate: end,
                calendar: activeCalendar
            )
            customRangeStart = validated.normalizedStart
            customRangeEnd = validated.normalizedEnd
            customRangeErrorMessage = nil
            triggerHaptic(.selection)
            return true
        } catch {
            customRangeErrorMessage = error.localizedDescription
            triggerHaptic(.warning)
            return false
        }
    }

    // MARK: - Onboarding

    public func setOnboardingStep(_ step: OnboardingStep) {
        preferences.onboardingStep = step
        if step == .completed {
            preferences.hasCompletedOnboarding = true
        }
        persistAndSync()
    }

    public func completeOnboarding(withDataSource source: DataSourceProvenance? = nil) {
        if let source {
            preferences.activeDataSource = source
        }
        preferences.onboardingStep = .completed
        preferences.hasCompletedOnboarding = true
        triggerHaptic(.success)
        persistAndSync()
    }

    public func restartOnboarding() {
        preferences.hasCompletedOnboarding = false
        preferences.onboardingStep = .welcome
        persistAndSync()
    }

    // MARK: - Data Mode Switching

    public func setDataSource(_ source: DataSourceProvenance) {
        preferences.activeDataSource = source
        triggerHaptic(.selection)
        persistAndSync()
    }

    // MARK: - App Classification Management

    /// Resolves conflicting assignment by allowing one class per app; newest explicit choice wins.
    public func setClassification(
        for tokenID: String,
        to newClass: AppCategoryClass,
        now: Date = Date()
    ) {
        if let index = classifications.firstIndex(where: { $0.stableTokenID == tokenID }) {
            classifications[index].classification = newClass
            classifications[index].editedAt = now
        }
        triggerHaptic(.selection)
        persistAndSync(now: now)
    }

    public func setBulkClassification(
        for tokenIDs: Set<String>,
        to newClass: AppCategoryClass,
        now: Date = Date()
    ) {
        guard !tokenIDs.isEmpty else { return }
        for index in classifications.indices {
            if tokenIDs.contains(classifications[index].stableTokenID) {
                classifications[index].classification = newClass
                classifications[index].editedAt = now
            }
        }
        triggerHaptic(.success)
        persistAndSync(now: now)
    }

    public func registerCustomOrDetectedApp(
        displayName: String,
        categoryName: String,
        symbolName: String = "app.badge.checkmark",
        classification: AppCategoryClass,
        stableTokenID: String? = nil,
        now: Date = Date()
    ) {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let token = stableTokenID ?? "token.custom.\(UUID().uuidString.lowercased())"
        if let idx = classifications.firstIndex(where: { $0.stableTokenID == token }) {
            classifications[idx].displayName = trimmed
            classifications[idx].categoryName = categoryName
            classifications[idx].classification = classification
            classifications[idx].editedAt = now
        } else {
            let item = AppClassification(
                stableTokenID: token,
                classification: classification,
                editedAt: now,
                displayName: trimmed,
                categoryName: categoryName.isEmpty ? "Custom App" : categoryName,
                symbolName: symbolName
            )
            classifications.append(item)
        }
        persistAndSync(now: now)
    }

    // MARK: - Goals Management

    /// Enforces one active goal per goal type by default while allowing edit/pause/delete.
    public func upsertGoal(_ goal: Goal, now: Date = Date()) {
        var updatedGoal = goal
        updatedGoal.updatedAt = now

        if updatedGoal.isActive {
            // Pause any other active goal of the same type so one active goal per type holds cleanly
            for idx in goals.indices {
                if goals[idx].type == updatedGoal.type && goals[idx].id != updatedGoal.id && goals[idx].isActive {
                    goals[idx].pausedAt = now
                    goals[idx].updatedAt = now
                }
            }
        }

        if let existingIndex = goals.firstIndex(where: { $0.id == updatedGoal.id }) {
            goals[existingIndex] = updatedGoal
        } else {
            goals.append(updatedGoal)
        }
        triggerHaptic(.success)
        persistAndSync(now: now)
    }

    public func toggleGoalPause(id: UUID, now: Date = Date()) {
        guard let idx = goals.firstIndex(where: { $0.id == id }) else { return }
        if goals[idx].pausedAt != nil {
            // Resuming this goal pauses any other active goal of same type
            let targetType = goals[idx].type
            for otherIdx in goals.indices where otherIdx != idx && goals[otherIdx].type == targetType {
                goals[otherIdx].pausedAt = now
            }
            goals[idx].pausedAt = nil
        } else {
            goals[idx].pausedAt = now
        }
        goals[idx].updatedAt = now
        triggerHaptic(.selection)
        persistAndSync(now: now)
    }

    public func deleteGoal(id: UUID, now: Date = Date()) {
        goals.removeAll { $0.id == id }
        triggerHaptic(.warning)
        persistAndSync(now: now)
    }

    public func applyGoalPreset(_ preset: OnboardingGoalPreset, now: Date = Date()) {
        switch preset {
        case .balancedRatio:
            goals = [
                Goal(
                    type: .workToRelaxRatioRange,
                    targetMinutes: 150,
                    minRatio: 1.5,
                    maxRatio: 3.0,
                    period: .daily,
                    effectiveFrom: now,
                    updatedAt: now
                )
            ]
        case .protectLeisure:
            goals = [
                Goal(
                    type: .dailyRelaxCeiling,
                    targetMinutes: 90,
                    minRatio: 1.5,
                    maxRatio: 3.0,
                    period: .daily,
                    effectiveFrom: now,
                    updatedAt: now
                )
            ]
        case .focusedWork:
            goals = [
                Goal(
                    type: .dailyWorkTarget,
                    targetMinutes: 180,
                    minRatio: 1.5,
                    maxRatio: 3.0,
                    period: .daily,
                    effectiveFrom: now,
                    updatedAt: now
                )
            ]
        case .skip:
            goals = []
        }
        persistAndSync(now: now)
    }

    // MARK: - Manual Adjustments & Undo

    public func addOrUpdateAdjustment(_ adjustment: ManualAdjustment, now: Date = Date()) {
        saveUndoSnapshot(description: "Saved \(adjustment.classification.displayName) adjustment (\(DurationFormatting.signedHoursMinutes(minutes: adjustment.signedMinutes)))")

        var updated = adjustment
        updated.updatedAt = now

        if preferences.activeDataSource == .sampleData {
            if let idx = sampleAdjustments.firstIndex(where: { $0.id == updated.id }) {
                sampleAdjustments[idx] = updated
            } else {
                sampleAdjustments.insert(updated, at: 0)
            }
        } else {
            if let idx = personalAdjustments.firstIndex(where: { $0.id == updated.id }) {
                personalAdjustments[idx] = updated
            } else {
                personalAdjustments.insert(updated, at: 0)
            }
        }
        triggerHaptic(.success)
        persistAndSync(now: now)
    }

    public func deleteAdjustment(id: UUID, now: Date = Date()) {
        let targetList = preferences.activeDataSource == .sampleData ? sampleAdjustments : personalAdjustments
        let targetItem = targetList.first(where: { $0.id == id })
        let desc = targetItem.map { "Removed \($0.classification.displayName) adjustment (\(DurationFormatting.signedHoursMinutes(minutes: $0.signedMinutes)))" } ?? "Removed adjustment"
        saveUndoSnapshot(description: desc)

        if preferences.activeDataSource == .sampleData {
            sampleAdjustments.removeAll { $0.id == id }
        } else {
            personalAdjustments.removeAll { $0.id == id }
        }
        triggerHaptic(.warning)
        persistAndSync(now: now)
    }

    public func undoLastAdjustmentChange(now: Date = Date()) {
        guard lastAdjustmentUndoDescription != nil else { return }
        if let prevPersonal = previousPersonalAdjustmentsSnapshot {
            personalAdjustments = prevPersonal
        }
        if let prevSample = previousSampleAdjustmentsSnapshot {
            sampleAdjustments = prevSample
        }
        lastAdjustmentUndoDescription = nil
        previousPersonalAdjustmentsSnapshot = nil
        previousSampleAdjustmentsSnapshot = nil
        triggerHaptic(.selection)
        persistAndSync(now: now)
    }

    private func saveUndoSnapshot(description: String) {
        previousPersonalAdjustmentsSnapshot = personalAdjustments
        previousSampleAdjustmentsSnapshot = sampleAdjustments
        lastAdjustmentUndoDescription = description
    }

    // MARK: - Refresh & Stale State Handling

    public func refreshActivityData(now: Date = Date()) async {
        refreshState.status = .refreshing
        refreshState.lastAttemptAt = now
        try? await Task.sleep(nanoseconds: 350_000_000) // brief native transition

        if preferences.activeDataSource == .sampleData {
            cachedSampleBuckets = SampleDataGenerator.sampleUsageBuckets(calendar: activeCalendar, now: now)
            refreshState.status = .fresh
            refreshState.lastSuccessAt = now
            refreshState.failureCategory = .none
            refreshState.staleSince = nil
            preferences.lastSuccessfulRefresh = now
        } else if permissionState == .authorized {
            refreshState.status = .fresh
            refreshState.lastSuccessAt = now
            refreshState.failureCategory = .none
            refreshState.staleSince = nil
            preferences.lastSuccessfulRefresh = now
        } else if permissionState == .simulatorOrEntitlementUnavailable {
            refreshState.status = .fresh
            refreshState.lastSuccessAt = now
            refreshState.failureCategory = .simulatorUnsupported
            preferences.lastSuccessfulRefresh = now
        } else {
            refreshState.status = .stale
            refreshState.failureCategory = .permissionRevoked
            if refreshState.staleSince == nil {
                refreshState.staleSince = now
            }
        }
        triggerHaptic(.selection)
        persistAndSync(now: now)
    }

    public func markStaleForInspection(now: Date = Date()) {
        let sixHoursAgo = now.addingTimeInterval(-3600 * 6)
        refreshState.status = .stale
        refreshState.lastSuccessAt = sixHoursAgo
        refreshState.staleSince = now.addingTimeInterval(-3600 * 3)
        refreshState.failureCategory = .reportDelayedBySystem
        persistAndSync(now: now)
    }

    // MARK: - Deep Link Handling (From Widgets)

    public func handleDeepLink(_ url: URL) {
        guard url.scheme == "workrelax" else { return }
        switch url.host {
        case "overview":
            selectedTab = .overview
        case "trends":
            selectedTab = .trends
            if let comps = URLComponents(url: url, resolvingAgainstBaseURL: false),
               let rangeVal = comps.queryItems?.first(where: { $0.name == "range" })?.value,
               let preset = AnalyticsRangePreset(rawValue: rangeVal) {
                selectedTrendsRange = preset
            }
        case "settings":
            selectedTab = .settings
        case "onboarding":
            restartOnboarding()
        default:
            selectedTab = .overview
        }
    }

    // MARK: - Data Export (JSON & CSV) & Local Reset

    public func exportJSONString(now: Date = Date()) -> String {
        let payload = PersistedAppStatePayload(
            preferences: preferences,
            classifications: classifications,
            personalBuckets: personalBuckets,
            personalAdjustments: personalAdjustments,
            sampleAdjustments: sampleAdjustments,
            goals: goals,
            refreshState: refreshState,
            permissionState: permissionState
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(payload),
              let text = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return text
    }

    public func exportCSVString(now: Date = Date()) -> String {
        let report30 = report(for: .trailing30Days, now: now)
        var lines: [String] = [
            "date_label,data_source,work_minutes,relax_minutes,unclassified_minutes,ratio,raw_work_seconds,raw_relax_seconds,manual_work_adjustment_seconds,manual_relax_adjustment_seconds"
        ]
        for pt in report30.seriesPoints {
            let safeDate = pt.id.replacingOccurrences(of: ",", with: " ")
            let safeRatio = pt.ratioFormatted.replacingOccurrences(of: ",", with: "")
            lines.append(
                "\(safeDate),\(preferences.activeDataSource.rawValue),\(pt.workMinutes),\(pt.relaxMinutes),\(pt.unclassifiedMinutes),\(safeRatio),\(pt.rawWorkSeconds),\(pt.rawRelaxSeconds),\(pt.manualWorkAdjustmentSeconds),\(pt.manualRelaxAdjustmentSeconds)"
            )
        }
        return lines.joined(separator: "\n")
    }

    public func writeExportFile(format: ExportFileFormat, now: Date = Date()) -> URL? {
        let fm = FileManager.default
        let tempDir = fm.temporaryDirectory
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd_HHmm"
        let stamp = formatter.string(from: now)

        switch format {
        case .json:
            let url = tempDir.appendingPathComponent("WorkRelaxRatio_Export_\(stamp).json")
            let content = exportJSONString(now: now)
            try? content.write(to: url, atomically: true, encoding: .utf8)
            return url
        case .csv:
            let url = tempDir.appendingPathComponent("WorkRelaxRatio_30DaySummary_\(stamp).csv")
            let content = exportCSVString(now: now)
            try? content.write(to: url, atomically: true, encoding: .utf8)
            return url
        }
    }

    public func deleteAllLocalData(now: Date = Date()) {
        if let storageFileURL {
            try? FileManager.default.removeItem(at: storageFileURL)
        }
        let cal = activeCalendar
        personalBuckets = []
        personalAdjustments = []
        sampleAdjustments = SampleDataGenerator.sampleManualAdjustments(calendar: cal, now: now)
        classifications = SampleDataGenerator.defaultAppClassifications(referenceDate: now)
        goals = SampleDataGenerator.defaultGoals(referenceDate: now)
        preferences.activeDataSource = .manualOnly
        lastAdjustmentUndoDescription = nil
        previousPersonalAdjustmentsSnapshot = nil
        previousSampleAdjustmentsSnapshot = nil
        refreshState = RefreshState(status: .fresh, lastAttemptAt: now, lastSuccessAt: now, failureCategory: .none)
        triggerHaptic(.warning)
        persistAndSync(now: now)
    }

    // MARK: - Persistence & Widget Sync

    public func persistAndSync(now: Date = Date()) {
        saveToDisk()
        syncWidgetSnapshot(now: now)
    }

    private func saveToDisk() {
        guard let storageFileURL else { return }
        let payload = PersistedAppStatePayload(
            preferences: preferences,
            classifications: classifications,
            personalBuckets: personalBuckets,
            personalAdjustments: personalAdjustments,
            sampleAdjustments: sampleAdjustments,
            goals: goals,
            refreshState: refreshState,
            permissionState: permissionState
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        encoder.dateEncodingStrategy = .iso8601
        do {
            let data = try encoder.encode(payload)
            try data.write(to: storageFileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            var resourceValues = URLResourceValues()
            resourceValues.isExcludedFromBackup = preferences.excludeFromBackup
            var mutableURL = storageFileURL
            try? mutableURL.setResourceValues(resourceValues)
            storageErrorBanner = nil
        } catch {
            storageErrorBanner = "Could not save changes to local storage. Your current session data remains in memory."
        }
    }

    private func loadFromDisk() {
        guard let storageFileURL,
              FileManager.default.fileExists(atPath: storageFileURL.path) else {
            return
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            let data = try Data(contentsOf: storageFileURL)
            let payload = try decoder.decode(PersistedAppStatePayload.self, from: data)
            self.preferences = payload.preferences
            self.classifications = payload.classifications
            self.personalBuckets = payload.personalBuckets
            self.personalAdjustments = payload.personalAdjustments
            self.sampleAdjustments = payload.sampleAdjustments
            self.goals = payload.goals
            self.refreshState = payload.refreshState
            self.permissionState = payload.permissionState
            self.storageErrorBanner = nil
        } catch {
            self.storageErrorBanner = "Previous local storage could not be read cleanly. Default settings were loaded safely."
        }
    }

    public func syncWidgetSnapshot(now: Date = Date()) {
        let today = todayReport(now: now)
        let report30 = report(for: .trailing30Days, now: now)
        let last7 = Array(report30.seriesPoints.suffix(7)).map { pt in
            WidgetCompactBucket(
                id: pt.id,
                label: pt.label,
                workMinutes: pt.workMinutes,
                relaxMinutes: pt.relaxMinutes
            )
        }
        // Pick active hours (e.g., hours 8..20) for compact hourly widget
        let activeHours = today.seriesPoints.enumerated().compactMap { idx, pt -> WidgetCompactBucket? in
            guard idx >= 8 && idx <= 20 else { return nil }
            return WidgetCompactBucket(
                id: pt.id,
                label: pt.label,
                workMinutes: pt.workMinutes,
                relaxMinutes: pt.relaxMinutes
            )
        }

        let primaryGoalEval = today.goalEvaluations.first
        let dateFormatter = DateFormatter()
        dateFormatter.calendar = activeCalendar
        dateFormatter.timeZone = activeCalendar.timeZone
        dateFormatter.dateFormat = "EEE, MMM d"

        let snapshot = WidgetSnapshot(
            generatedAt: now,
            lastUpdatedAt: refreshState.lastSuccessAt,
            isStale: refreshState.isStale(relativeTo: now),
            hasRefreshError: refreshState.status == .failed,
            permissionState: permissionState,
            dataSource: preferences.activeDataSource,
            privacyMode: preferences.widgetPrivacyMode,
            rangePreference: preferences.widgetRangePreference,
            todayDateLabel: dateFormatter.string(from: now),
            workMinutes: today.totalWorkMinutes,
            relaxMinutes: today.totalRelaxMinutes,
            unclassifiedMinutes: today.totalUnclassifiedMinutes,
            ratioFormatted: today.ratioDisplay,
            ratioSubtitle: today.ratioExplanation,
            goalHeadline: primaryGoalEval?.headline,
            goalDetail: primaryGoalEval?.detailCopy,
            goalProgressFraction: primaryGoalEval?.progressFraction,
            isOverGoalWarning: primaryGoalEval?.status.isAlertState ?? false,
            hourlySplits: activeHours,
            sevenDaySplits: last7
        )
        WidgetBridgeStore.saveSnapshot(snapshot)
    }

    // MARK: - Haptics

    public enum HapticKind {
        case selection
        case success
        case warning
    }

    public func triggerHaptic(_ kind: HapticKind) {
        guard preferences.hapticsEnabled else { return }
        #if canImport(UIKit) && !os(watchOS)
        switch kind {
        case .selection:
            UISelectionFeedbackGenerator().selectionChanged()
        case .success:
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .warning:
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        }
        #endif
    }
}

public enum OnboardingGoalPreset: String, CaseIterable, Identifiable, Sendable {
    case balancedRatio
    case protectLeisure
    case focusedWork
    case skip

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .balancedRatio: return "Balanced Ratio (1.5 : 1 – 3.0 : 1)"
        case .protectLeisure: return "Protect Leisure (≤ 1h 30m relax / day)"
        case .focusedWork: return "Focused Work (≥ 3h work / day)"
        case .skip: return "No Goal Right Now"
        }
    }

    public var subtitle: String {
        switch self {
        case .balancedRatio:
            return "Aim for roughly two hours of focused work for every hour of recreational screen time."
        case .protectLeisure:
            return "Keep recreational screen time under a calm daily ceiling without restricting apps."
        case .focusedWork:
            return "Track progress toward three hours of intentional work or study per day."
        case .skip:
            return "Explore your daily ratio and trends without a target. You can add a goal anytime."
        }
    }

    public var symbolName: String {
        switch self {
        case .balancedRatio: return "scalemass.fill"
        case .protectLeisure: return "cup.and.saucer.fill"
        case .focusedWork: return "briefcase.fill"
        case .skip: return "arrow.right.circle"
        }
    }
}

public enum ExportFileFormat: String, CaseIterable, Identifiable, Sendable {
    case json
    case csv

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .json: return "JSON (Full Local Archive)"
        case .csv: return "CSV (30-Day Daily Table)"
        }
    }

    public var disclosureDescription: String {
        switch self {
        case .json:
            return "Contains your local app classifications, goals, manual adjustments, preferences, and stored local usage buckets. Does not grant access to raw Apple Screen Time system databases."
        case .csv:
            return "Contains one row per day for the trailing 30 days with Work, Relax, Unclassified minutes, ratio, and manual adjustments."
        }
    }
}
