import Foundation
import Combine
#if canImport(WidgetKit)
import WidgetKit
#endif
#if canImport(UIKit)
import UIKit
#endif
#if canImport(UserNotifications)
import UserNotifications
#endif

public enum GoalReminderScheduler {
    private static let idPrefix = "com.projectstreak.balance.goalReminder."

    public static func identifier(for goalID: UUID) -> String {
        "\(idPrefix)\(goalID.uuidString)"
    }

    public static func syncReminder(for goal: Goal) {
        #if canImport(UserNotifications)
        let center = UNUserNotificationCenter.current()
        let requestID = identifier(for: goal.id)

        guard goal.isActive && goal.reminderEnabled else {
            center.removePendingNotificationRequests(withIdentifiers: [requestID])
            return
        }

        let content = UNMutableNotificationContent()
        content.title = "Moiety Check-In"
        content.body = "\(goal.type.title): \(goal.targetFormattedSummary)."
        content.sound = .default

        var comps = DateComponents()
        comps.hour = max(0, min(23, goal.reminderHour))
        comps.minute = max(0, min(59, goal.reminderMinute))
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        let request = UNNotificationRequest(identifier: requestID, content: content, trigger: trigger)

        center.getNotificationSettings { settings in
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                center.removePendingNotificationRequests(withIdentifiers: [requestID])
                center.add(request)
            case .notDetermined:
                center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
                    guard granted else { return }
                    center.removePendingNotificationRequests(withIdentifiers: [requestID])
                    center.add(request)
                }
            default:
                break
            }
        }
        #endif
    }

    public static func removeReminder(for goalID: UUID) {
        #if canImport(UserNotifications)
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [identifier(for: goalID)])
        #endif
    }

    public static func removeAllReminders() {
        #if canImport(UserNotifications)
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let ids = requests.map(\.identifier).filter { $0.hasPrefix(idPrefix) }
            if !ids.isEmpty {
                center.removePendingNotificationRequests(withIdentifiers: ids)
            }
        }
        #endif
    }
}

public struct PersistedAppStatePayload: Codable, Sendable {
    public static let currentSchemaVersion = 2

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

    public static func saveSnapshot(_ snapshot: WidgetSnapshot) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(snapshot) else { return }

        // 1. Write to App Group UserDefaults
        if let groupDefaults = UserDefaults(suiteName: appGroupIdentifier) {
            groupDefaults.set(data, forKey: snapshotKey)
            groupDefaults.synchronize()
        }

        // 2. Write to Shared App Group Container Directory
        if let fileURL = sharedContainerFileURL {
            try? data.write(to: fileURL, options: .atomic)
        }

        // 3. Write to Simulator Shared Temporary Location
        try? data.write(to: simulatorSharedFileURL, options: .atomic)

        // 4. Fallback to standard defaults
        UserDefaults.standard.set(data, forKey: snapshotKey)

        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }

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

    @MainActor
    public final class AppDataStore: ObservableObject {
    public static let legacyCategoryTokens: Set<String> = [
        "token.app.code_editor",
        "token.app.task_tracker",
        "token.app.design_studio",
        "token.app.documents",
        "token.app.team_chat",
        "token.app.passwords",
        "token.app.podcasts",
        "token.app.streaming",
        "token.app.social",
        "token.app.browser",
        "token.app.games",
        "token.app.photos",
        "token.app.maps"
    ]

    public static let legacyCategoryNames: Set<String> = [
        "Audio & Podcasts", "Audio and Podcast",
        "Browser & Reading", "Browsing and Reading",
        "Code & Terminal", "Phone and Terminal",
        "Design Studio",
        "Documents & Notes", "Document Notes",
        "Maps & Navigation", "Maps and Navigation",
        "Photo & Stories", "Photo and Stories",
        "Project Planner",
        "Security & Passwords", "Security and Passwords",
        "Social Feed",
        "Strategy & Games", "Strategy and Games",
        "Team Chat", "Video Streaming",
        "Team Chat and Video Streaming"
    ]

    @Published public var preferences: UserPreferences {
        didSet {
            invalidateReportCache()
            if !inMemoryOnly {
                HapticManager.isEnabled = preferences.hapticsEnabled
            }
        }
    }
    @Published public var classifications: [AppClassification] {
        didSet { invalidateReportCache() }
    }
    @Published public var personalBuckets: [UsageBucket] {
        didSet { invalidateReportCache() }
    }
    @Published public var personalAdjustments: [ManualAdjustment] {
        didSet { invalidateReportCache() }
    }
    @Published public var sampleAdjustments: [ManualAdjustment] {
        didSet { invalidateReportCache() }
    }
    @Published public var goals: [Goal] {
        didSet { invalidateReportCache() }
    }
    @Published public var refreshState: RefreshState
    @Published public var permissionState: ScreenTimePermissionState

    // Navigation & contextual UI state
    @Published public var selectedTab: AppTab = .overview
    @Published public var selectedTrendsRange: AnalyticsRangePreset = .trailing30Days {
        didSet { invalidateReportCache() }
    }
    @Published public var overviewSelectedDate: Date = Date() {
        didSet { invalidateReportCache() }
    }
    @Published public var customRangeStart: Date {
        didSet { invalidateReportCache() }
    }
    @Published public var customRangeEnd: Date {
        didSet { invalidateReportCache() }
    }
    @Published public var customRangeErrorMessage: String?
    @Published public var storageErrorBanner: String?
    @Published public private(set) var hostConfigRevision: Int = 0

    // Cached sample buckets & report memoization for 120Hz silky-smooth UI
    private var cachedSampleBuckets: [UsageBucket] = []
    private var reportCacheRevision: UInt64 = 0
    private var cachedOverviewEntry: (revision: UInt64, date: Date, report: PeriodReportSummary)?
    private var cachedPresetEntries: [AnalyticsRangePreset: (revision: UInt64, now: Date, customStart: Date, customEnd: Date, report: PeriodReportSummary)] = [:]

    private func invalidateReportCache() {
        reportCacheRevision &+= 1
        cachedOverviewEntry = nil
        cachedPresetEntries.removeAll(keepingCapacity: true)
    }

    // Undo stack for manual adjustments
    @Published public private(set) var lastAdjustmentUndoDescription: String?
    private var previousPersonalAdjustmentsSnapshot: [ManualAdjustment]?
    private var previousSampleAdjustmentsSnapshot: [ManualAdjustment]?

    private let storageFileURL: URL?
    private let inMemoryOnly: Bool

    public enum AppTab: String, CaseIterable, Identifiable, Sendable {
        case overview
        case trends
        case goals
        case settings
        case log

        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .overview: return "Overview"
            case .trends: return "Trends"
            case .goals: return "Goals"
            case .settings: return "Settings"
            case .log: return "Log"
            }
        }

        public var symbolName: String {
            switch self {
            case .overview: return "square.grid.2x2.fill"
            case .trends: return "list.bullet.rectangle.portrait.fill"
            case .goals: return "target"
            case .settings: return "gearshape.fill"
            case .log: return "plus"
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

        self.inMemoryOnly = inMemoryOnly
        if inMemoryOnly {
            self.storageFileURL = nil
        } else {
            let fm = FileManager.default
            let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            let dir = appSupport?.appendingPathComponent("WorkRelaxRatio", isDirectory: true)
            if let dir {
                try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
                self.storageFileURL = dir.appendingPathComponent("state_v2.json")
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
            loadFromDisk(initialNow: initialNow)
            HapticManager.isEnabled = preferences.hapticsEnabled
        } else {
            sanitizeAndMigrateClassificationsIfNeeded(referenceDate: initialNow)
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
        if args.contains("--simulate-multidevice") {
            seedSimulatedMultiDeviceState(now: initialNow)
        }

        mergeSharedWorkSplitsIntoClassifications()
        syncHostConfigPayload(now: initialNow)
        if preferences.hasCompletedOnboarding {
            syncWidgetSnapshot(now: initialNow)
        }
    }

    /// Copies Work/Relax splits saved from the report popup into local classifications.
    public func applySharedWorkSplits(now: Date = Date()) {
        if mergeSharedWorkSplitsIntoClassifications() {
            persistAndSync(now: now)
        }
    }

    @discardableResult
    private func mergeSharedWorkSplitsIntoClassifications() -> Bool {
        guard let splits = SharedHostConfigBridge.load().appWorkSplits, !splits.isEmpty else { return false }
        var didChange = false
        for (tokenID, percent) in splits {
            guard let index = classifications.firstIndex(where: { $0.stableTokenID == tokenID }) else { continue }
            let clamped = min(100.0, max(0.0, percent))
            if classifications[index].workSplitPercent != clamped {
                classifications[index].workSplitPercent = clamped
                didChange = true
            }
        }
        return didChange
    }

    // MARK: - Active Calendar & Data Accessors

    public var activeCalendar: Calendar {
        let tz = TimeZone(identifier: preferences.timeZoneIdentifier) ?? .current
        return UsageAggregationEngine.makeCalendar(timeZone: tz, firstWeekday: preferences.weekStartWeekday)
    }

    private var lastSeenToday: LocalCalendarDay?

    /// Call when the app comes to the front. Days follow the device's time zone, as they do
    /// in the widget and in Screen Time, and an Overview left on "today" moves to the new day.
    public func syncWithDeviceClock(now: Date = Date(), timeZone: TimeZone = .autoupdatingCurrent) {
        let wasOnToday = lastSeenToday.map {
            $0 == LocalCalendarDay(date: overviewSelectedDate, calendar: activeCalendar)
        } ?? true
        if preferences.timeZoneIdentifier != timeZone.identifier {
            preferences.timeZoneIdentifier = timeZone.identifier
        }
        let today = LocalCalendarDay(date: now, calendar: activeCalendar)
        if wasOnToday, today != LocalCalendarDay(date: overviewSelectedDate, calendar: activeCalendar) {
            overviewSelectedDate = now
        }
        lastSeenToday = today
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

    public func overviewStepDate(byDays delta: Int) {
        if let newDate = activeCalendar.date(byAdding: .day, value: delta, to: overviewSelectedDate) {
            overviewSelectedDate = newDate
            triggerHaptic(.selection)
        }
    }

    public func overviewResetToToday() {
        overviewSelectedDate = Date()
        triggerHaptic(.selection)
    }

    public func overviewReport() -> PeriodReportSummary {
        if let entry = cachedOverviewEntry,
           entry.revision == reportCacheRevision,
           activeCalendar.isDate(entry.date, inSameDayAs: overviewSelectedDate) {
            return entry.report
        }
        let computed = UsageAggregationEngine.generateReport(
            preset: .today,
            buckets: activeBuckets,
            classifications: classificationMap,
            adjustments: activeAdjustments,
            goals: goals,
            calendar: activeCalendar,
            now: overviewSelectedDate
        )
        cachedOverviewEntry = (reportCacheRevision, overviewSelectedDate, computed)
        return computed
    }

    public func todayReport(now: Date = Date()) -> PeriodReportSummary {
        if let entry = cachedPresetEntries[.today],
           entry.revision == reportCacheRevision,
           abs(entry.now.timeIntervalSince(now)) < 5.0 {
            return entry.report
        }
        let computed = UsageAggregationEngine.generateReport(
            preset: .today,
            buckets: activeBuckets,
            classifications: classificationMap,
            adjustments: activeAdjustments,
            goals: goals,
            calendar: activeCalendar,
            now: now
        )
        cachedPresetEntries[.today] = (reportCacheRevision, now, customRangeStart, customRangeEnd, computed)
        return computed
    }

    public func report(for preset: AnalyticsRangePreset, now: Date = Date()) -> PeriodReportSummary {
        if let entry = cachedPresetEntries[preset],
           entry.revision == reportCacheRevision,
           entry.customStart == customRangeStart,
           entry.customEnd == customRangeEnd,
           abs(entry.now.timeIntervalSince(now)) < 5.0 {
            return entry.report
        }
        let computed = UsageAggregationEngine.generateReport(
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
        cachedPresetEntries[preset] = (reportCacheRevision, now, customRangeStart, customRangeEnd, computed)
        return computed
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

    public var hasRegisteredSystemTokens: Bool {
        classifications.contains { $0.isSystemToken || $0.stableTokenID.hasPrefix("token.fc.") }
    }

    public func completeOnboarding(withDataSource source: DataSourceProvenance? = nil, now: Date = Date()) {
        if let source {
            preferences.activeDataSource = source
        }
        preferences.onboardingStep = .completed
        preferences.hasCompletedOnboarding = true
        triggerHaptic(.success)
        persistAndSync(now: now)
    }

    public func restartOnboarding() {
        preferences.hasCompletedOnboarding = false
        preferences.onboardingStep = .welcome
        persistAndSync()
    }

    // MARK: - Data Mode Switching

    public func setDataSource(_ source: DataSourceProvenance, now: Date = Date()) {
        preferences.activeDataSource = source
        triggerHaptic(.selection)
        persistAndSync(now: now)
    }

    /// Earlier versions could save sample activity as the person's own. Sample data belongs only
    /// to `.sampleData` mode, so drop any that reached the personal records.
    func removeSampleBucketsFromPersonalData() {
        personalBuckets.removeAll { $0.sourceType == .sampleSeed }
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
            // The newest choice wins, so an earlier Split Time no longer applies.
            classifications[index].workSplitPercent = nil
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
                classifications[index].workSplitPercent = nil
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
        isSystemToken: Bool = false,
        deviceName: String? = nil,
        deviceIcon: String? = nil,
        now: Date = Date()
    ) {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let token = stableTokenID ?? "token.custom.\(UUID().uuidString.lowercased())"
        if let idx = classifications.firstIndex(where: { $0.stableTokenID == token }) {
            classifications[idx].displayName = trimmed
            classifications[idx].categoryName = categoryName
            classifications[idx].classification = classification
            classifications[idx].isSystemToken = isSystemToken
            if let deviceName { classifications[idx].deviceName = deviceName }
            if let deviceIcon { classifications[idx].deviceIcon = deviceIcon }
            classifications[idx].editedAt = now
        } else {
            let item = AppClassification(
                stableTokenID: token,
                classification: classification,
                editedAt: now,
                displayName: trimmed,
                categoryName: categoryName.isEmpty ? "Screen Time App" : categoryName,
                symbolName: symbolName,
                isSystemToken: isSystemToken,
                deviceName: deviceName,
                deviceIcon: deviceIcon
            )
            classifications.append(item)
        }
        persistAndSync(now: now)
    }

    public func workSplitPercent(for tokenID: String) -> Double? {
        classifications.first(where: { $0.stableTokenID == tokenID })?.workSplitPercent
    }

    /// Sets the share of this app's screen time that counts as Work (0...100). `nil` clears the split.
    public func setAppWorkSplit(for tokenID: String, workPercent: Double?, now: Date = Date()) {
        guard let index = classifications.firstIndex(where: { $0.stableTokenID == tokenID }) else { return }
        classifications[index].workSplitPercent = workPercent.map { min(100.0, max(0.0, $0)) }
        classifications[index].editedAt = now
        triggerHaptic(.selection)
        persistAndSync(now: now)
    }

    public func renameApp(for tokenID: String, to newName: String, now: Date = Date()) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let idx = classifications.firstIndex(where: { $0.stableTokenID == tokenID }) else { return }
        classifications[idx].displayName = trimmed
        classifications[idx].editedAt = now
        triggerHaptic(.selection)
        persistAndSync(now: now)
    }

    /// Synchronizes classifications cleanly with real Screen Time FamilyActivitySelection tokens.
    public func replaceSystemTokenClassifications(
        with newItems: [AppClassification],
        clearSamplePlaceholders: Bool,
        now: Date = Date()
    ) {
        let activeSystemIDs = Set(newItems.map(\.stableTokenID))

        // Remove stale Screen Time tokens no longer in selection
        classifications.removeAll { cls in
            (cls.isSystemToken || cls.stableTokenID.hasPrefix("token.fc.")) && !activeSystemIDs.contains(cls.stableTokenID)
        }

        // If user has actively chosen real Screen Time tokens in Live mode, strip out fake placeholder classifications
        if clearSamplePlaceholders && !newItems.isEmpty {
            let placeholderIDs = Set(SampleDataGenerator.defaultAppClassifications(referenceDate: now).map(\.stableTokenID))
            classifications.removeAll { placeholderIDs.contains($0.stableTokenID) }
            personalBuckets.removeAll { placeholderIDs.contains($0.appTokenID) }
        }

        // Upsert all current Screen Time selections (preserving custom names if renamed)
        for item in newItems {
            if let idx = classifications.firstIndex(where: { $0.stableTokenID == item.stableTokenID }) {
                let existingName = classifications[idx].displayName
                let isGenericDefault = existingName.hasPrefix("Work ") || existingName.hasPrefix("Relax ") || existingName.hasPrefix("Excluded ") || existingName.hasPrefix("Selected ")
                if classifications[idx].classification != item.classification {
                    classifications[idx].workSplitPercent = nil
                }
                classifications[idx].classification = item.classification
                if isGenericDefault {
                    classifications[idx].displayName = item.displayName
                }
                classifications[idx].categoryName = item.categoryName
                classifications[idx].symbolName = item.symbolName
                classifications[idx].isSystemToken = true
                classifications[idx].deviceName = item.deviceName
                classifications[idx].deviceIcon = item.deviceIcon
                classifications[idx].editedAt = now
            } else {
                classifications.append(item)
            }
        }

        persistAndSync(now: now)
    }

    /// Records a focused or relax usage bucket directly against a specific app/website token.
    public func recordAppSession(tokenID: String, minutes: Int, at date: Date = Date()) {
        guard minutes > 0 else { return }
        let start = date.addingTimeInterval(-TimeInterval(minutes * 60))
        let bucket = UsageBucket(
            intervalStart: start,
            intervalEnd: date,
            sourceDurationSeconds: minutes * 60,
            appTokenID: tokenID,
            sourceType: .deviceActivityApp,
            lastObservedAt: Date()
        )
        personalBuckets.append(bucket)
        triggerHaptic(.success)
        persistAndSync(now: date)
    }

    /// Idempotently ingests milestone deltas recorded by `BalanceDeviceMonitorExtension`
    /// from the shared App Group container so Work & Relax ratios stay synchronized with iOS Screen Time.
    @discardableResult
    public func ingestMonitorLog(_ log: MonitorDailyLog, now: Date = Date()) -> Int {
        guard !log.events.isEmpty else { return 0 }

        var insertedCount = 0
        var existingMonitorIDs = Set(personalBuckets.compactMap(\.categoryID))
        var hasWorkEvents = false
        var hasRelaxEvents = false

        for event in log.events {
            guard event.deltaMinutes > 0 else { continue }
            let dedupID = "monitor.\(event.id)"
            guard !existingMonitorIDs.contains(dedupID) else { continue }

            let tokenID: String
            switch event.kind {
            case .work:
                tokenID = "token.monitor.work"
                hasWorkEvents = true
            case .relax:
                tokenID = "token.monitor.relax"
                hasRelaxEvents = true
            }

            let deltaSeconds = TimeInterval(event.deltaMinutes * 60)
            let interval = nonOverlappingMonitorInterval(
                for: tokenID,
                recordedAt: event.recordedAt,
                deltaSeconds: deltaSeconds
            )
            let bucket = UsageBucket(
                intervalStart: interval.start,
                intervalEnd: interval.end,
                sourceDurationSeconds: Int((interval.end.timeIntervalSince(interval.start)).rounded()),
                appTokenID: tokenID,
                categoryID: dedupID,
                sourceType: .deviceActivityApp,
                lastObservedAt: event.recordedAt
            )
            personalBuckets.append(bucket)
            existingMonitorIDs.insert(dedupID)
            insertedCount += 1
        }

        if hasWorkEvents && !classifications.contains(where: { $0.stableTokenID == "token.monitor.work" }) {
            classifications.append(AppClassification(
                stableTokenID: "token.monitor.work",
                classification: .work,
                editedAt: now,
                displayName: "Screen Time Work Activity",
                categoryName: "Screen Time Monitor",
                symbolName: "briefcase.fill",
                isSystemToken: false,
                deviceName: "Screen Time",
                deviceIcon: "hourglass.badge.plus"
            ))
        }

        if hasRelaxEvents && !classifications.contains(where: { $0.stableTokenID == "token.monitor.relax" }) {
            classifications.append(AppClassification(
                stableTokenID: "token.monitor.relax",
                classification: .relax,
                editedAt: now,
                displayName: "Screen Time Relax Activity",
                categoryName: "Screen Time Monitor",
                symbolName: "cup.and.saucer.fill",
                isSystemToken: false,
                deviceName: "Screen Time",
                deviceIcon: "hourglass.badge.plus"
            ))
        }

        if insertedCount > 0 {
            personalBuckets.removeAll { $0.sourceType == .sampleSeed }
            persistAndSync(now: now)
        }
        return insertedCount
    }

    /// Removes today's single-device monitor buckets when the user edits their
    /// Work/Relax app selections so freshly fired thresholds replace old watermarks.
    public func clearTodayMonitorBuckets(now: Date = Date()) {
        let dayStart = activeCalendar.startOfDay(for: now)
        let dayEnd = activeCalendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart.addingTimeInterval(86_400)
        let before = personalBuckets.count
        personalBuckets.removeAll { bucket in
            bucket.appTokenID.hasPrefix("token.monitor.") &&
            bucket.intervalStart >= dayStart &&
            bucket.intervalEnd <= dayEnd
        }
        if personalBuckets.count != before {
            persistAndSync(now: now)
        }
    }

    /// Synchronizes multi-device daily snapshots (combining MacBook Air + iPhone + iPad Screen Time)
    /// into 24-hour `UsageBucket` slices so both Daily Ratio and Activity Rhythm reflect all devices.
    @discardableResult
    public func ingestMultiDeviceSnapshots(
        _ snapshots: [String: MultiDeviceDailyReportSnapshot],
        now: Date = Date()
    ) -> Int {
        guard !snapshots.isEmpty else { return 0 }
        let cal = activeCalendar
        let formatter = DateFormatter()
        formatter.calendar = cal
        formatter.timeZone = cal.timeZone
        formatter.dateFormat = "yyyy-MM-dd"

        var updatedDays = 0
        var didMutate = false

        for (dayKey, snapshot) in snapshots {
            let totalCombined = snapshot.totalWorkSeconds + snapshot.totalRelaxSeconds + snapshot.totalOtherSeconds
            guard totalCombined > 0, let dayStart = formatter.date(from: dayKey) else { continue }
            let dayEnd = cal.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart.addingTimeInterval(86_400)

            let existingMultiSeconds = ["token.multidevice.work", "token.multidevice.relax"].map { tokenID in
                personalBuckets
                    .filter { $0.appTokenID == tokenID && $0.intervalStart >= dayStart && $0.intervalEnd <= dayEnd }
                    .reduce(0) { $0 + $1.sourceDurationSeconds }
            }

            guard existingMultiSeconds != [snapshot.totalWorkSeconds, snapshot.totalRelaxSeconds] else {
                continue
            }

            // Supersede single-phone monitor buckets on this day so we never double-count iPhone + multi-device totals
            personalBuckets.removeAll { bucket in
                bucket.intervalStart >= dayStart &&
                bucket.intervalEnd <= dayEnd &&
                (bucket.appTokenID.hasPrefix("token.monitor.") || bucket.appTokenID.hasPrefix("token.multidevice."))
            }

            func emitHourlyBuckets(hourlySeconds: [Int], fallbackTotal: Int, tokenID: String) {
                let sumHourly = hourlySeconds.reduce(0, +)
                if sumHourly > 0 {
                    let hourCount = min(24, hourlySeconds.count)
                    var carried = 0
                    for h in 0..<hourCount {
                        // Two devices can share one hour. An hour holds 60 minutes, so the rest
                        // moves to the next one, on top of that hour's own time. The last hour
                        // keeps whatever is left.
                        let available = max(0, hourlySeconds[h]) + carried
                        let secs = h == hourCount - 1 ? available : min(3_600, available)
                        carried = available - secs
                        guard secs > 0 else { continue }
                        let hStart = cal.date(byAdding: .hour, value: h, to: dayStart) ?? dayStart
                        let hEnd = min(dayEnd, hStart.addingTimeInterval(TimeInterval(min(3_600, secs))))
                        personalBuckets.append(UsageBucket(
                            intervalStart: hStart,
                            intervalEnd: hEnd,
                            sourceDurationSeconds: secs,
                            appTokenID: tokenID,
                            categoryID: "multidevice.\(dayKey).\(tokenID).h\(h)",
                            sourceType: .deviceActivityApp,
                            lastObservedAt: snapshot.updatedAt
                        ))
                    }
                } else if fallbackTotal > 0 {
                    let intervalSeconds = min(86_399, fallbackTotal)
                    personalBuckets.append(UsageBucket(
                        intervalStart: dayStart,
                        intervalEnd: dayStart.addingTimeInterval(TimeInterval(intervalSeconds)),
                        sourceDurationSeconds: fallbackTotal,
                        appTokenID: tokenID,
                        categoryID: "multidevice.\(dayKey).\(tokenID).day",
                        sourceType: .deviceActivityApp,
                        lastObservedAt: snapshot.updatedAt
                    ))
                }
            }

            emitHourlyBuckets(
                hourlySeconds: snapshot.hourlyWorkSeconds,
                fallbackTotal: snapshot.totalWorkSeconds,
                tokenID: "token.multidevice.work"
            )
            emitHourlyBuckets(
                hourlySeconds: snapshot.hourlyRelaxSeconds,
                fallbackTotal: snapshot.totalRelaxSeconds,
                tokenID: "token.multidevice.relax"
            )

            // Upsert per-app classifications for any synced multi-device items
            for item in snapshot.topItems {
                let mappedClass: AppCategoryClass = {
                    switch item.roleRawValue {
                    case "Work": return .work
                    case "Relax": return .relax
                    default: return .unclassified
                    }
                }()
                let icon = item.deviceLabel.lowercased().contains("mac") ? "laptopcomputer" : "iphone"
                if let idx = classifications.firstIndex(where: { $0.stableTokenID == item.id }) {
                    classifications[idx].classification = mappedClass
                    if classifications[idx].displayName.isEmpty {
                        classifications[idx].displayName = item.displayName
                    }
                    classifications[idx].deviceName = item.deviceLabel
                    classifications[idx].deviceIcon = icon
                } else {
                    classifications.append(AppClassification(
                        stableTokenID: item.id,
                        classification: mappedClass,
                        editedAt: snapshot.updatedAt,
                        displayName: item.displayName,
                        categoryName: "Screen Time",
                        symbolName: mappedClass.symbolName,
                        isSystemToken: item.id.hasPrefix("token.fc."),
                        deviceName: item.deviceLabel,
                        deviceIcon: icon
                    ))
                }
            }

            updatedDays += 1
            didMutate = true
        }

        if !classifications.contains(where: { $0.stableTokenID == "token.multidevice.work" }) {
            classifications.append(AppClassification(
                stableTokenID: "token.multidevice.work",
                classification: .work,
                editedAt: now,
                displayName: "All Devices Work Activity",
                categoryName: "Multi-Device Screen Time",
                symbolName: "briefcase.fill",
                isSystemToken: false,
                deviceName: "All Devices",
                deviceIcon: "laptopcomputer.and.iphone"
            ))
        }
        if !classifications.contains(where: { $0.stableTokenID == "token.multidevice.relax" }) {
            classifications.append(AppClassification(
                stableTokenID: "token.multidevice.relax",
                classification: .relax,
                editedAt: now,
                displayName: "All Devices Relax Activity",
                categoryName: "Multi-Device Screen Time",
                symbolName: "cup.and.saucer.fill",
                isSystemToken: false,
                deviceName: "All Devices",
                deviceIcon: "laptopcomputer.and.iphone"
            ))
        }

        if didMutate {
            personalBuckets.removeAll { $0.sourceType == .sampleSeed }
            persistAndSync(now: now)
        }
        return updatedDays
    }

    /// Seeds realistic multi-device (MacBook Air + iPhone) Screen Time data for Simulator UI verification.
    public func seedSimulatedMultiDeviceState(now: Date = Date()) {
        let cal = activeCalendar
        let todayStart = cal.startOfDay(for: now)
        preferences.hasCompletedOnboarding = true
        preferences.onboardingStep = .completed
        preferences.activeDataSource = .liveScreenTime
        permissionState = .authorized
        selectedTab = .overview
        overviewSelectedDate = now
        personalAdjustments = []

        let simulatedApps: [(id: String, name: String, cat: String, sym: String, cls: AppCategoryClass, dev: String, devIcon: String, mins: Int, hour: Int)] = [
            ("token.sim.xcode", "Xcode", "Developer Tools", "hammer.fill", .work, "MacBook Air", "laptopcomputer", 135, 9),
            ("token.sim.figma", "Figma", "Design", "paintbrush.pointed.fill", .work, "MacBook Air", "laptopcomputer", 75, 11),
            ("token.sim.instagram", "Instagram", "Social", "camera.aperture", .relax, "iPhone", "iphone", 52, 13),
            ("token.sim.youtube", "YouTube", "Entertainment", "play.rectangle.fill", .relax, "MacBook Air", "laptopcomputer", 38, 19),
            ("token.sim.whatsapp", "WhatsApp", "Social", "message.fill", .unclassified, "iPhone", "iphone", 24, 16),
            ("token.sim.safari", "github.com", "Web", "globe", .work, "MacBook Air", "laptopcomputer", 40, 15)
        ]

        classifications = simulatedApps.map { item in
            AppClassification(
                stableTokenID: item.id,
                classification: item.cls,
                editedAt: now,
                displayName: item.name,
                categoryName: item.cat,
                symbolName: item.sym,
                isSystemToken: false,
                deviceName: item.dev,
                deviceIcon: item.devIcon
            )
        }

        var builtBuckets: [UsageBucket] = []
        for dayOffset in 0..<7 {
            guard let dayBase = cal.date(byAdding: .day, value: -dayOffset, to: todayStart) else { continue }
            for (idx, item) in simulatedApps.enumerated() {
                let scale = dayOffset == 0 ? 1.0 : (0.75 + Double((dayOffset + idx) % 4) * 0.12)
                let durSec = max(300, Int((Double(item.mins * 60) * scale).rounded()))
                let start = cal.date(byAdding: .hour, value: item.hour, to: dayBase) ?? dayBase
                builtBuckets.append(UsageBucket(
                    intervalStart: start,
                    intervalEnd: start.addingTimeInterval(TimeInterval(min(3500, durSec))),
                    sourceDurationSeconds: durSec,
                    appTokenID: item.id,
                    categoryID: "sim.\(dayOffset).\(item.id)",
                    sourceType: .deviceActivityApp,
                    lastObservedAt: now
                ))
            }
        }
        personalBuckets = builtBuckets
    }

    /// Computes a contiguous, non-overlapping interval within the local calendar day for
    /// incremental `DeviceActivityMonitor` milestones so rapid catch-up thresholds never collapse during deduplication.
    private func nonOverlappingMonitorInterval(
        for tokenID: String,
        recordedAt: Date,
        deltaSeconds: TimeInterval
    ) -> DateInterval {
        let dayStart = activeCalendar.startOfDay(for: recordedAt)
        let dayEnd = activeCalendar.date(byAdding: .day, value: 1, to: dayStart)
            ?? dayStart.addingTimeInterval(86_400)

        let existingOnDay = personalBuckets.filter {
            $0.appTokenID == tokenID &&
            $0.intervalStart >= dayStart &&
            $0.intervalEnd <= dayEnd
        }

        guard let minStart = existingOnDay.map(\.intervalStart).min(),
              let maxEnd = existingOnDay.map(\.intervalEnd).max() else {
            let candidateStart = recordedAt.addingTimeInterval(-deltaSeconds)
            if candidateStart >= dayStart {
                return DateInterval(start: candidateStart, end: min(dayEnd, recordedAt))
            }
            let end = min(dayEnd, dayStart.addingTimeInterval(deltaSeconds))
            return DateInterval(start: dayStart, end: max(dayStart.addingTimeInterval(1), end))
        }

        // 1. Natural slot at [recordedAt - deltaSeconds, recordedAt] if disjoint after maxEnd
        let naturalStart = recordedAt.addingTimeInterval(-deltaSeconds)
        if naturalStart >= maxEnd && recordedAt <= dayEnd {
            return DateInterval(start: naturalStart, end: recordedAt)
        }

        // 2. Pack immediately before earliest existing block inside [dayStart, minStart]
        let earlierStart = minStart.addingTimeInterval(-deltaSeconds)
        if earlierStart >= dayStart {
            return DateInterval(start: earlierStart, end: minStart)
        }

        // 3. Fallback forward from maxEnd within the same calendar day
        let forwardEnd = min(dayEnd, maxEnd.addingTimeInterval(deltaSeconds))
        if forwardEnd > maxEnd {
            return DateInterval(start: maxEnd, end: forwardEnd)
        }
        return DateInterval(start: dayStart, end: min(dayEnd, dayStart.addingTimeInterval(deltaSeconds)))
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
        if !inMemoryOnly {
            for g in goals {
                GoalReminderScheduler.syncReminder(for: g)
            }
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
        if !inMemoryOnly {
            for g in goals {
                GoalReminderScheduler.syncReminder(for: g)
            }
        }
        triggerHaptic(.selection)
        persistAndSync(now: now)
    }

    /// A removed goal and the position it held, so Undo can put it back unchanged.
    public struct DeletedGoal: Equatable, Sendable {
        public let index: Int
        public let goal: Goal
    }

    @discardableResult
    public func deleteGoal(id: UUID, now: Date = Date()) -> [DeletedGoal] {
        deleteGoals(ids: [id], now: now)
    }

    /// Removes every listed goal with a single save. Returns what was removed, in list order.
    @discardableResult
    public func deleteGoals(ids: Set<UUID>, now: Date = Date()) -> [DeletedGoal] {
        let removed = goals.enumerated()
            .filter { ids.contains($0.element.id) }
            .map { DeletedGoal(index: $0.offset, goal: $0.element) }
        guard !removed.isEmpty else { return [] }

        goals.removeAll { ids.contains($0.id) }
        if !inMemoryOnly {
            for item in removed {
                GoalReminderScheduler.removeReminder(for: item.goal.id)
            }
        }
        triggerHaptic(.warning)
        persistAndSync(now: now)
        return removed
    }

    /// Reinserts deleted goals at their old positions with their old values.
    public func restoreGoals(_ deleted: [DeletedGoal], now: Date = Date()) {
        let missing = deleted
            .sorted { $0.index < $1.index }
            .filter { item in !goals.contains { $0.id == item.goal.id } }
        guard !missing.isEmpty else { return }

        var restored = goals
        for item in missing {
            // A goal of the same type may have been activated since the delete.
            // Pause it so one active goal per type still holds.
            if item.goal.isActive {
                for idx in restored.indices where restored[idx].type == item.goal.type && restored[idx].isActive {
                    restored[idx].pausedAt = now
                    restored[idx].updatedAt = now
                }
            }
            restored.insert(item.goal, at: min(item.index, restored.count))
        }
        goals = restored
        if !inMemoryOnly {
            for g in goals {
                GoalReminderScheduler.syncReminder(for: g)
            }
        }
        triggerHaptic(.success)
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
        } else if preferences.activeDataSource == .manualOnly {
            // The manual log needs no Screen Time access, so it is never stale.
            refreshState.status = .fresh
            refreshState.lastSuccessAt = now
            refreshState.failureCategory = .none
            refreshState.staleSince = nil
            preferences.lastSuccessfulRefresh = now
        } else if permissionState == .authorized {
            let multiSnapshots = MultiDeviceReportBridge.loadAllSnapshots()
            if !multiSnapshots.isEmpty {
                ingestMultiDeviceSnapshots(multiSnapshots, now: now)
            } else if let monitorLog = ScreenTimeMonitorBridge.loadLog() {
                ingestMonitorLog(monitorLog, now: now)
            }
            refreshState.status = .fresh
            refreshState.lastSuccessAt = now
            refreshState.failureCategory = .none
            refreshState.staleSince = nil
            preferences.lastSuccessfulRefresh = now
        } else {
            refreshState.status = .stale
            refreshState.failureCategory = permissionState == .simulatorOrEntitlementUnavailable
                ? .simulatorUnsupported
                : .permissionRevoked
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
            // A link from outside must not restart setup. Settings has a button for that.
            break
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

    /// Clears this app's data. `ScreenTimeAuthorizationService.clearSelections()` clears
    /// the Screen Time app selections and stops counting them.
    public func deleteAllLocalData(
        now: Date = Date(),
        containerURL: URL? = nil
    ) {
        if let storageFileURL {
            try? FileManager.default.removeItem(at: storageFileURL)
        }
        SharedDataReset.removeAll(in: containerURL ?? ScreenTimeMonitorBridge.defaultContainerDirectoryURL)
        let cal = activeCalendar
        personalBuckets = []
        personalAdjustments = []
        sampleAdjustments = SampleDataGenerator.sampleManualAdjustments(calendar: cal, now: now)
        classifications = SampleDataGenerator.defaultAppClassifications(referenceDate: now)
        goals = SampleDataGenerator.defaultGoals(referenceDate: now)
        if permissionState != .authorized {
            preferences.activeDataSource = .manualOnly
        }
        lastAdjustmentUndoDescription = nil
        previousPersonalAdjustmentsSnapshot = nil
        previousSampleAdjustmentsSnapshot = nil
        refreshState = RefreshState(status: .fresh, lastAttemptAt: now, lastSuccessAt: now, failureCategory: .none)
        if !inMemoryOnly {
            GoalReminderScheduler.removeAllReminders()
        }
        triggerHaptic(.warning)
        persistAndSync(now: now)
    }

    // MARK: - Persistence & Widget Sync

    public func persistAndSync(now: Date = Date()) {
        saveToDisk()
        syncHostConfigPayload(now: now)
        syncWidgetSnapshot(now: now)
    }

    public func syncHostConfigPayload(now: Date = Date()) {
        var adjustmentsMap: [String: SharedDayAdjustment] = [:]
        for adj in activeAdjustments {
            let dayStr = String(format: "%04d-%02d-%02d", adj.localDate.year, adj.localDate.month, adj.localDate.day)
            var entry = adjustmentsMap[dayStr] ?? SharedDayAdjustment()
            switch adj.classification {
            case .work:
                entry.workSeconds += adj.signedDurationSeconds
            case .relax:
                entry.relaxSeconds += adj.signedDurationSeconds
            default:
                break
            }
            adjustmentsMap[dayStr] = entry
        }

        let goalConfigs = goals.filter(\.isActive).map { g in
            SharedGoalConfig(
                id: g.id.uuidString,
                typeRaw: g.type.rawValue,
                targetMinutes: g.targetMinutes,
                minRatio: g.minRatio,
                maxRatio: g.maxRatio
            )
        }

        var workSplits: [String: Double] = [:]
        for item in classifications {
            if let percent = item.workSplitPercent {
                workSplits[item.stableTokenID] = percent
            }
        }

        SharedHostConfigBridge.save(SharedHostConfigPayload(
            updatedAt: now,
            adjustmentsByDayKey: adjustmentsMap,
            activeGoals: goalConfigs,
            preferredChartStyleRaw: preferences.preferredChartStyle.rawValue,
            appWorkSplits: workSplits,
            hapticsEnabled: preferences.hapticsEnabled
        ))
        hostConfigRevision &+= 1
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

    private func loadFromDisk(initialNow: Date = Date()) {
        guard let storageFileURL else { return }
        let fm = FileManager.default

        let dir = storageFileURL.deletingLastPathComponent()
        let legacyV1URL = dir.appendingPathComponent("state_v1.json")

        var dataToDecode: Data? = nil
        var isFromLegacyV1 = false

        if fm.fileExists(atPath: storageFileURL.path) {
            dataToDecode = try? Data(contentsOf: storageFileURL)
        } else if fm.fileExists(atPath: legacyV1URL.path) {
            dataToDecode = try? Data(contentsOf: legacyV1URL)
            isFromLegacyV1 = true
        }

        if let data = dataToDecode {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            do {
                let payload = try decoder.decode(PersistedAppStatePayload.self, from: data)
                self.preferences = payload.preferences
                self.classifications = payload.classifications
                self.personalBuckets = payload.personalBuckets
                self.removeSampleBucketsFromPersonalData()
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

        // Unconditionally sanitize and purge any legacy dummy categories
        sanitizeAndMigrateClassificationsIfNeeded(referenceDate: initialNow)

        if isFromLegacyV1 {
            saveToDisk()
            try? fm.removeItem(at: legacyV1URL)
        }
    }

    public func sanitizeAndMigrateClassificationsIfNeeded(referenceDate: Date = Date()) {
        let hasLegacyTokens = classifications.contains { cls in
            cls.stableTokenID.hasPrefix("token.app.") ||
            Self.legacyCategoryTokens.contains(cls.stableTokenID) ||
            (cls.stableTokenID.hasPrefix("token.app.") && Self.legacyCategoryNames.contains(cls.displayName)) ||
            Self.legacyCategoryNames.contains(cls.displayName)
        }

        if hasLegacyTokens || classifications.isEmpty {
            // Preserve any real Apple FamilyControls system tokens (`token.fc.`)
            let existingSystemTokens = classifications.filter { $0.isSystemToken || $0.stableTokenID.hasPrefix("token.fc.") }

            if !existingSystemTokens.isEmpty {
                self.classifications = existingSystemTokens
            } else {
                self.classifications = SampleDataGenerator.defaultAppClassifications(referenceDate: referenceDate)
            }

            // Clean only legacy dummy category tokens from personalBuckets (never token.fc.)
            self.personalBuckets.removeAll { bucket in
                bucket.appTokenID.hasPrefix("token.app.") ||
                Self.legacyCategoryTokens.contains(bucket.appTokenID)
            }

            saveToDisk()
            syncWidgetSnapshot(now: referenceDate)
        } else {
            // Ensure clean device badges without assuming hardware the user does not own
            var didMutate = false
            for idx in classifications.indices {
                if classifications[idx].deviceName.isEmpty || classifications[idx].deviceName.contains("16 Pro") {
                    let token = classifications[idx].stableTokenID
                    let name = classifications[idx].displayName
                    let isWeb = token.contains("web.") || token.contains(".web.") || name.contains(".com") || name.contains(".org")

                    classifications[idx].deviceName = isWeb ? "Web" : "iPhone"
                    classifications[idx].deviceIcon = isWeb ? "globe" : "iphone"
                    didMutate = true
                }
            }
            if didMutate {
                saveToDisk()
                syncWidgetSnapshot(now: referenceDate)
            }
        }
    }

    public func latestDataUpdatedAt(
        now: Date = Date(),
        containerURL: URL? = ScreenTimeMonitorBridge.defaultContainerDirectoryURL
    ) -> Date? {
        let liveTotals: MonitorLiveTotals? = (preferences.activeDataSource == .liveScreenTime)
            ? ScreenTimeMonitorBridge.liveTotals(now: now, calendar: activeCalendar, in: containerURL)
            : nil
        return [liveTotals?.updatedAt, refreshState.lastSuccessAt]
            .compactMap { $0 }
            .max()
    }

    public func isDataStale(
        relativeTo now: Date = Date(),
        containerURL: URL? = ScreenTimeMonitorBridge.defaultContainerDirectoryURL
    ) -> Bool {
        let updatedAt = latestDataUpdatedAt(now: now, containerURL: containerURL)
        return DataFreshness.isStale(
            lastUpdatedAt: updatedAt,
            explicitlyStale: refreshState.status == .stale,
            now: now,
            calendar: activeCalendar
        )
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

        let dataTime = latestDataUpdatedAt(now: now) ?? now
        let isStaleNow = DataFreshness.isStale(
            lastUpdatedAt: dataTime,
            explicitlyStale: refreshState.status == .stale,
            now: now,
            calendar: activeCalendar
        )

        let snapshot = WidgetSnapshot(
            generatedAt: now,
            lastUpdatedAt: dataTime,
            isStale: isStaleNow,
            hasRefreshError: refreshState.status == .failed,
            permissionState: permissionState,
            dataSource: preferences.activeDataSource,
            privacyMode: preferences.widgetPrivacyMode,
            rangePreference: preferences.widgetRangePreference,
            todayDateLabel: dateFormatter.string(from: now),
            workMinutes: today.totalWorkMinutes,
            relaxMinutes: today.totalRelaxMinutes,
            rawWorkMinutes: today.rawWorkMinutes,
            rawRelaxMinutes: today.rawRelaxMinutes,
            manualWorkAdjustmentMinutes: today.manualWorkMinutes,
            manualRelaxAdjustmentMinutes: today.manualRelaxMinutes,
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
