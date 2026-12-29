import Foundation
import SwiftUI

// MARK: - App Classification Category

public enum AppCategoryClass: String, Codable, CaseIterable, Identifiable, Sendable {
    case work
    case relax
    case unclassified
    case excluded

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .work: return "Work"
        case .relax: return "Relax"
        case .unclassified: return "Other"
        case .excluded: return "Excluded"
        }
    }

    public var shortDescription: String {
        switch self {
        case .work: return "Intentional focus, creation, or study apps. Included in Work total."
        case .relax: return "Leisure, entertainment, or rest apps. Included in Relax total."
        case .unclassified: return "Other activity tracked in Screen Time and excluded from the ratio."
        case .excluded: return "System utilities or tools omitted from all totals and ratios."
        }
    }

    /// Non-color icon cue paired with every state so color is never the sole indicator.
    public var symbolName: String {
        switch self {
        case .work: return "briefcase.fill"
        case .relax: return "cup.and.saucer.fill"
        case .unclassified: return "square.grid.2x2.fill"
        case .excluded: return "eye.slash"
        }
    }

    public var badgeShapeLabel: String {
        switch self {
        case .work: return "WORK"
        case .relax: return "RELAX"
        case .unclassified: return "OTHER"
        case .excluded: return "EXCLUDED"
        }
    }
}

// MARK: - Data Source Provenance & Permission State

public enum DataSourceProvenance: String, Codable, CaseIterable, Identifiable, Sendable {
    case sampleData
    case manualOnly
    case liveScreenTime

    public var id: String { rawValue }

    public var badgeTitle: String {
        switch self {
        case .sampleData: return "SAMPLE DATA"
        case .manualOnly: return "MANUAL LOG"
        case .liveScreenTime: return "SCREEN TIME"
        }
    }

    public var explanation: String {
        switch self {
        case .sampleData:
            return "Showing clearly labeled sample activity so you can explore every view. Switch to Personal Mode in Settings or the top banner at any time."
        case .manualOnly:
            return "Showing your on-device manual activity records. Live Screen Time reports are not active."
        case .liveScreenTime:
            return "Summarized on-device from Apple Screen Time reports and your manual adjustments."
        }
    }
}

public enum ScreenTimePermissionState: String, Codable, CaseIterable, Sendable {
    case notDetermined
    case authorized
    case denied
    case restricted
    case simulatorOrEntitlementUnavailable

    public var displayTitle: String {
        switch self {
        case .notDetermined: return "Screen Time Not Set Up"
        case .authorized: return "Authorized"
        case .denied: return "Screen Time Access Denied"
        case .restricted: return "Screen Time Restricted"
        case .simulatorOrEntitlementUnavailable: return "Screen Time Not Connected"
        }
    }

    /// One or two words for status pills and settings rows.
    public var shortLabel: String {
        switch self {
        case .notDetermined: return "Not Set Up"
        case .authorized: return "Allowed"
        case .denied: return "Denied"
        case .restricted: return "Restricted"
        case .simulatorOrEntitlementUnavailable: return "Not Connected"
        }
    }

    public var userGuidance: String {
        switch self {
        case .notDetermined:
            return "Moiety uses Screen Time to add up your Work and Relax time. iOS will ask whether to give Moiety access."
        case .authorized:
            return "Screen Time access is active for this device. iOS delivers updated activity snapshots periodically."
        case .denied:
            return "Moiety cannot read Screen Time because access was declined. Try again to see the iOS prompt, or log time by hand."
        case .restricted:
            return "Screen Time authorization is restricted on this device by system or parental settings."
        case .simulatorOrEntitlementUnavailable:
            return "iOS could not turn on Screen Time access for Moiety. Try again, or log time by hand."
        }
    }
}

// MARK: - Local Data Entities (Section 04)

public enum UsageSourceType: String, Codable, Sendable, Comparable {
    case deviceActivityApp = "device_activity_app"
    case deviceActivityCategory = "device_activity_category"
    case sampleSeed = "sample_seed"

    private var precedenceRank: Int {
        switch self {
        case .deviceActivityApp: return 3
        case .deviceActivityCategory: return 2
        case .sampleSeed: return 1
        }
    }

    public static func < (lhs: UsageSourceType, rhs: UsageSourceType) -> Bool {
        lhs.precedenceRank < rhs.precedenceRank
    }
}

public struct UsageBucket: Identifiable, Codable, Equatable, Hashable, Sendable {
    public var id: UUID
    public var intervalStart: Date
    public var intervalEnd: Date
    public var sourceDurationSeconds: Int
    public var appTokenID: String
    public var categoryID: String?
    public var sourceType: UsageSourceType
    public var lastObservedAt: Date

    public init(
        id: UUID = UUID(),
        intervalStart: Date,
        intervalEnd: Date,
        sourceDurationSeconds: Int,
        appTokenID: String,
        categoryID: String? = nil,
        sourceType: UsageSourceType,
        lastObservedAt: Date = Date()
    ) {
        self.id = id
        self.intervalStart = intervalStart
        self.intervalEnd = intervalEnd
        self.sourceDurationSeconds = max(0, sourceDurationSeconds)
        self.appTokenID = appTokenID
        self.categoryID = categoryID
        self.sourceType = sourceType
        self.lastObservedAt = lastObservedAt
    }
}

public struct AppClassification: Identifiable, Codable, Equatable, Hashable, Sendable {
    /// Stable local token/reference. Never depends on displayName as identity.
    public var stableTokenID: String
    public var classification: AppCategoryClass
    public var editedAt: Date
    public var displayName: String
    public var categoryName: String
    public var symbolName: String
    public var isSystemToken: Bool
    public var deviceName: String
    public var deviceIcon: String
    /// Optional share of this app's time that counts as Work (0...100).
    /// `nil` keeps the plain Work/Relax classification.
    public var workSplitPercent: Double?

    public var id: String { stableTokenID }

    public var isWebsite: Bool {
        stableTokenID.contains("web.") || displayName.contains(".com") || displayName.contains(".org") || displayName.contains(".net") || displayName.contains(".io")
    }

    public var deviceBadge: String {
        deviceName
    }

    public init(
        stableTokenID: String,
        classification: AppCategoryClass,
        editedAt: Date = Date(),
        displayName: String,
        categoryName: String,
        symbolName: String = "app.fill",
        isSystemToken: Bool = false,
        deviceName: String? = nil,
        deviceIcon: String? = nil,
        workSplitPercent: Double? = nil
    ) {
        self.stableTokenID = stableTokenID
        self.classification = classification
        self.editedAt = editedAt
        self.displayName = displayName
        self.categoryName = categoryName
        self.symbolName = symbolName
        self.isSystemToken = isSystemToken
        self.workSplitPercent = workSplitPercent

        let isWeb = stableTokenID.contains("web.") || displayName.contains(".com") || displayName.contains(".org")
        self.deviceName = deviceName ?? (isWeb ? "Web" : "iPhone")
        self.deviceIcon = deviceIcon ?? (isWeb ? "globe" : "iphone")
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.stableTokenID = try container.decode(String.self, forKey: .stableTokenID)
        self.classification = try container.decode(AppCategoryClass.self, forKey: .classification)
        self.editedAt = (try? container.decode(Date.self, forKey: .editedAt)) ?? Date()
        self.displayName = try container.decode(String.self, forKey: .displayName)
        self.categoryName = (try? container.decode(String.self, forKey: .categoryName)) ?? ""
        self.symbolName = (try? container.decode(String.self, forKey: .symbolName)) ?? "app.fill"
        self.isSystemToken = (try? container.decode(Bool.self, forKey: .isSystemToken)) ?? false
        self.workSplitPercent = try? container.decode(Double.self, forKey: .workSplitPercent)

        let isWeb = stableTokenID.contains("web.") || displayName.contains(".com") || displayName.contains(".org")
        let defaultDevice = isWeb ? "Web" : "iPhone"
        let defaultIcon = isWeb ? "globe" : "iphone"

        let decodedDevice = try? container.decode(String.self, forKey: .deviceName)
        if let decodedDevice, !decodedDevice.contains("MacBook") && !decodedDevice.contains("iPad") && !decodedDevice.contains("16 Pro") {
            self.deviceName = decodedDevice
        } else {
            self.deviceName = defaultDevice
        }

        let decodedIcon = try? container.decode(String.self, forKey: .deviceIcon)
        if let decodedIcon, decodedIcon != "laptopcomputer" && decodedIcon != "ipad" {
            self.deviceIcon = decodedIcon
        } else {
            self.deviceIcon = defaultIcon
        }
    }
}

/// Calendar day key in local time zone (`YYYY-MM-DD`) so day identity never shifts by fixed 24h offsets.
public struct LocalCalendarDay: Codable, Equatable, Hashable, Comparable, Sendable, CustomStringConvertible {
    public var year: Int
    public var month: Int
    public var day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    public init(date: Date, calendar: Calendar) {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        self.year = comps.year ?? 2026
        self.month = comps.month ?? 1
        self.day = comps.day ?? 1
    }

    public func startDate(in calendar: Calendar) -> Date {
        let comps = DateComponents(year: year, month: month, day: day, hour: 0, minute: 0, second: 0)
        return calendar.date(from: comps) ?? Date()
    }

    public var isoDateString: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    public var description: String { isoDateString }

    public static func < (lhs: LocalCalendarDay, rhs: LocalCalendarDay) -> Bool {
        if lhs.year != rhs.year { return lhs.year < rhs.year }
        if lhs.month != rhs.month { return lhs.month < rhs.month }
        return lhs.day < rhs.day
    }
}

public enum AdjustableClass: String, Codable, CaseIterable, Identifiable, Sendable {
    case work
    case relax

    public var id: String { rawValue }

    public var appCategoryClass: AppCategoryClass {
        switch self {
        case .work: return .work
        case .relax: return .relax
        }
    }

    public var displayName: String {
        switch self {
        case .work: return "Work"
        case .relax: return "Relax"
        }
    }

    public var symbolName: String {
        switch self {
        case .work: return "briefcase.fill"
        case .relax: return "cup.and.saucer.fill"
        }
    }
}

public struct ManualAdjustment: Identifiable, Codable, Equatable, Hashable, Sendable {
    public var id: UUID
    public var localDate: LocalCalendarDay
    public var classification: AdjustableClass
    /// Positive for added minutes, negative for subtracted minutes.
    public var signedDurationSeconds: Int
    public var reason: String
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        localDate: LocalCalendarDay,
        classification: AdjustableClass,
        signedDurationSeconds: Int,
        reason: String,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.localDate = localDate
        self.classification = classification
        self.signedDurationSeconds = signedDurationSeconds
        self.reason = reason
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var signedMinutes: Int {
        Int((Double(signedDurationSeconds) / 60.0).rounded())
    }
}

// MARK: - Goals

public enum GoalType: String, Codable, CaseIterable, Identifiable, Sendable {
    case dailyWorkTarget
    case dailyRelaxCeiling
    case workToRelaxRatioRange

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .dailyWorkTarget: return "Daily Work Target"
        case .dailyRelaxCeiling: return "Daily Relax Limit"
        case .workToRelaxRatioRange: return "Work / Relax Ratio Range"
        }
    }

    /// Short label for compact tabs and segmented controls.
    public var shortTitle: String {
        switch self {
        case .dailyWorkTarget: return "Work"
        case .dailyRelaxCeiling: return "Relax"
        case .workToRelaxRatioRange: return "Ratio"
        }
    }

    public var subtitle: String {
        switch self {
        case .dailyWorkTarget: return "Minimum intentional work time per day"
        case .dailyRelaxCeiling: return "Maximum recreational screen time per day"
        case .workToRelaxRatioRange: return "Target work-to-relax balance window"
        }
    }

    public var symbolName: String {
        switch self {
        case .dailyWorkTarget: return "target"
        case .dailyRelaxCeiling: return "hourglass.tophalf.filled"
        case .workToRelaxRatioRange: return "scalemass.fill"
        }
    }
}

public enum GoalPeriod: String, Codable, CaseIterable, Identifiable, Sendable {
    case daily
    case weekly

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .daily: return "Daily"
        case .weekly: return "Weekly"
        }
    }
}

public struct Goal: Identifiable, Codable, Equatable, Hashable, Sendable {
    public var id: UUID
    public var type: GoalType
    /// Used when type is `.dailyWorkTarget` or `.dailyRelaxCeiling`
    public var targetMinutes: Int
    /// Used when type is `.workToRelaxRatioRange`
    public var minRatio: Double
    public var maxRatio: Double
    public var period: GoalPeriod
    public var effectiveFrom: Date
    public var pausedAt: Date?
    public var updatedAt: Date
    public var reminderEnabled: Bool
    public var reminderHour: Int
    public var reminderMinute: Int

    public var isPaused: Bool { pausedAt != nil }
    public var isActive: Bool { pausedAt == nil }

    public init(
        id: UUID = UUID(),
        type: GoalType,
        targetMinutes: Int = 120,
        minRatio: Double = 1.5,
        maxRatio: Double = 3.0,
        period: GoalPeriod = .daily,
        effectiveFrom: Date = Date(),
        pausedAt: Date? = nil,
        updatedAt: Date = Date(),
        reminderEnabled: Bool = false,
        reminderHour: Int = 20,
        reminderMinute: Int = 0
    ) {
        self.id = id
        self.type = type
        self.targetMinutes = targetMinutes
        self.minRatio = minRatio
        self.maxRatio = maxRatio
        self.period = period
        self.effectiveFrom = effectiveFrom
        self.pausedAt = pausedAt
        self.updatedAt = updatedAt
        self.reminderEnabled = reminderEnabled
        self.reminderHour = reminderHour
        self.reminderMinute = reminderMinute
    }

    public var targetFormattedSummary: String {
        switch type {
        case .dailyWorkTarget:
            return "At least \(DurationFormatting.shortHoursMinutes(minutes: targetMinutes)) work / day"
        case .dailyRelaxCeiling:
            return "At most \(DurationFormatting.shortHoursMinutes(minutes: targetMinutes)) relax / day"
        case .workToRelaxRatioRange:
            return String(format: "%.1f : 1 to %.1f : 1", minRatio, maxRatio)
        }
    }
}

// MARK: - Onboarding, Preferences & Refresh State

public enum OnboardingStep: Int, Codable, CaseIterable, Comparable, Sendable {
    case welcome = 1
    case explainAccess = 2
    case requestAuthorization = 3
    case selectScope = 4
    case classifyApps = 5
    case chooseGoal = 6
    case confirmSetup = 7
    case completed = 8

    public var title: String {
        switch self {
        case .welcome: return "Welcome"
        case .explainAccess: return "How Access Works"
        case .requestAuthorization: return "Screen Time Permission"
        case .selectScope: return "Tracking Scope"
        case .classifyApps: return "Classify Apps"
        case .chooseGoal: return "Starting Goal"
        case .confirmSetup: return "Ready to Start"
        case .completed: return "Completed"
        }
    }

    public static func < (lhs: OnboardingStep, rhs: OnboardingStep) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

public enum AppearancePreference: String, Codable, CaseIterable, Identifiable, Sendable {
    case light
    case dark
    case system

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .light: return "Light"
        case .dark: return "Midnight Dark"
        case .system: return "Match iOS System"
        }
    }
}

public enum ChartPresentationStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case stackedBars
    case pairedBars
    case trendLine

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .stackedBars: return "Stacked Bars"
        case .pairedBars: return "Paired Bars"
        case .trendLine: return "Trend Line"
        }
    }
}

public enum WidgetPrivacyMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case full
    case summaryOnly
    case hiddenValues

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .full: return "Full (Ratio, Durations & Trend)"
        case .summaryOnly: return "Summary Only (Ratio & Status)"
        case .hiddenValues: return "Hidden Values (Status Indicator Only)"
        }
    }
}

public enum WidgetRangePreference: String, Codable, CaseIterable, Identifiable, Sendable {
    case todayHourly
    case sevenDayTrend

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .todayHourly: return "Today's Hourly Split"
        case .sevenDayTrend: return "7-Day Trend"
        }
    }
}

public struct UserPreferences: Codable, Equatable, Sendable {
    public var onboardingStep: OnboardingStep
    public var hasCompletedOnboarding: Bool
    public var activeDataSource: DataSourceProvenance
    public var timeZoneIdentifier: String
    /// 1 = Sunday, 2 = Monday
    public var weekStartWeekday: Int
    public var preferredChartStyle: ChartPresentationStyle
    public var widgetRangePreference: WidgetRangePreference
    public var widgetPrivacyMode: WidgetPrivacyMode
    public var appearance: AppearancePreference
    public var hapticsEnabled: Bool
    public var excludeFromBackup: Bool
    public var lastSuccessfulRefresh: Date?

    public init(
        onboardingStep: OnboardingStep = .welcome,
        hasCompletedOnboarding: Bool = false,
        activeDataSource: DataSourceProvenance = .liveScreenTime,
        timeZoneIdentifier: String = TimeZone.current.identifier,
        weekStartWeekday: Int = 2,
        preferredChartStyle: ChartPresentationStyle = .pairedBars,
        widgetRangePreference: WidgetRangePreference = .todayHourly,
        widgetPrivacyMode: WidgetPrivacyMode = .full,
        appearance: AppearancePreference = .light,
        hapticsEnabled: Bool = true,
        excludeFromBackup: Bool = true,
        lastSuccessfulRefresh: Date? = Date()
    ) {
        self.onboardingStep = onboardingStep
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.activeDataSource = activeDataSource
        self.timeZoneIdentifier = timeZoneIdentifier
        self.weekStartWeekday = weekStartWeekday
        self.preferredChartStyle = preferredChartStyle
        self.widgetRangePreference = widgetRangePreference
        self.widgetPrivacyMode = widgetPrivacyMode
        self.appearance = appearance
        self.hapticsEnabled = hapticsEnabled
        self.excludeFromBackup = excludeFromBackup
        self.lastSuccessfulRefresh = lastSuccessfulRefresh
    }
}

public enum RefreshStatus: String, Codable, Sendable {
    case fresh
    case refreshing
    case stale
    case failed
    case awaitingFirstReport
}

public enum RefreshFailureCategory: String, Codable, Sendable {
    case none
    case permissionRevoked
    case reportDelayedBySystem
    case storageReadError
    case simulatorUnsupported

    public var userMessage: String {
        switch self {
        case .none:
            return ""
        case .permissionRevoked:
            return "Screen Time access is no longer active. Last saved summary is shown."
        case .reportDelayedBySystem:
            return "iOS has not delivered a newer Screen Time report yet. Showing your most recent snapshot."
        case .storageReadError:
            return "Could not read the latest activity snapshot. Your previous summary is preserved."
        case .simulatorUnsupported:
            return "Screen Time is not connected. Showing your saved activity and manual entries."
        }
    }
}

public struct RefreshState: Codable, Equatable, Sendable {
    public var status: RefreshStatus
    public var lastAttemptAt: Date?
    public var lastSuccessAt: Date?
    public var failureCategory: RefreshFailureCategory
    public var staleSince: Date?

    public init(
        status: RefreshStatus = .fresh,
        lastAttemptAt: Date? = Date(),
        lastSuccessAt: Date? = Date(),
        failureCategory: RefreshFailureCategory = .none,
        staleSince: Date? = nil
    ) {
        self.status = status
        self.lastAttemptAt = lastAttemptAt
        self.lastSuccessAt = lastSuccessAt
        self.failureCategory = failureCategory
        self.staleSince = staleSince
    }

    public func isStale(relativeTo now: Date = Date(), calendar: Calendar = .current) -> Bool {
        DataFreshness.isStale(
            lastUpdatedAt: lastSuccessAt,
            explicitlyStale: status == .stale,
            now: now,
            calendar: calendar
        )
    }
}

// MARK: - Widget Snapshot (App Group Bridge)

public struct WidgetCompactBucket: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var label: String
    public var workMinutes: Int
    public var relaxMinutes: Int

    public init(id: String, label: String, workMinutes: Int, relaxMinutes: Int) {
        self.id = id
        self.label = label
        self.workMinutes = workMinutes
        self.relaxMinutes = relaxMinutes
    }
}

public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public var generatedAt: Date
    public var lastUpdatedAt: Date?
    public var isStale: Bool
    public var hasRefreshError: Bool
    public var permissionState: ScreenTimePermissionState
    public var dataSource: DataSourceProvenance
    public var privacyMode: WidgetPrivacyMode
    public var rangePreference: WidgetRangePreference
    public var todayDateLabel: String
    public var workMinutes: Int
    public var relaxMinutes: Int
    public var rawWorkMinutes: Int
    public var rawRelaxMinutes: Int
    public var manualWorkAdjustmentMinutes: Int
    public var manualRelaxAdjustmentMinutes: Int
    public var unclassifiedMinutes: Int
    public var ratioFormatted: String
    public var ratioSubtitle: String
    public var goalHeadline: String?
    public var goalDetail: String?
    public var goalProgressFraction: Double?
    public var isOverGoalWarning: Bool
    public var hourlySplits: [WidgetCompactBucket]
    public var sevenDaySplits: [WidgetCompactBucket]

    public init(
        generatedAt: Date = Date(),
        lastUpdatedAt: Date? = Date(),
        isStale: Bool = false,
        hasRefreshError: Bool = false,
        permissionState: ScreenTimePermissionState = .authorized,
        dataSource: DataSourceProvenance = .sampleData,
        privacyMode: WidgetPrivacyMode = .full,
        rangePreference: WidgetRangePreference = .todayHourly,
        todayDateLabel: String = "Today",
        workMinutes: Int = 144,
        relaxMinutes: Int = 60,
        rawWorkMinutes: Int? = nil,
        rawRelaxMinutes: Int? = nil,
        manualWorkAdjustmentMinutes: Int = 0,
        manualRelaxAdjustmentMinutes: Int = 0,
        unclassifiedMinutes: Int = 18,
        ratioFormatted: String = "2.4 : 1",
        ratioSubtitle: String = "Work to relax today so far",
        goalHeadline: String? = "Daily Work Target",
        goalDetail: String? = "36m left to reach 3h target",
        goalProgressFraction: Double? = 0.8,
        isOverGoalWarning: Bool = false,
        hourlySplits: [WidgetCompactBucket] = [],
        sevenDaySplits: [WidgetCompactBucket] = []
    ) {
        self.generatedAt = generatedAt
        self.lastUpdatedAt = lastUpdatedAt
        self.isStale = isStale
        self.hasRefreshError = hasRefreshError
        self.permissionState = permissionState
        self.dataSource = dataSource
        self.privacyMode = privacyMode
        self.rangePreference = rangePreference
        self.todayDateLabel = todayDateLabel
        self.workMinutes = workMinutes
        self.relaxMinutes = relaxMinutes
        self.manualWorkAdjustmentMinutes = manualWorkAdjustmentMinutes
        self.manualRelaxAdjustmentMinutes = manualRelaxAdjustmentMinutes
        self.rawWorkMinutes = rawWorkMinutes ?? max(0, workMinutes - manualWorkAdjustmentMinutes)
        self.rawRelaxMinutes = rawRelaxMinutes ?? max(0, relaxMinutes - manualRelaxAdjustmentMinutes)
        self.unclassifiedMinutes = unclassifiedMinutes
        self.ratioFormatted = ratioFormatted
        self.ratioSubtitle = ratioSubtitle
        self.goalHeadline = goalHeadline
        self.goalDetail = goalDetail
        self.goalProgressFraction = goalProgressFraction
        self.isOverGoalWarning = isOverGoalWarning
        self.hourlySplits = hourlySplits
        self.sevenDaySplits = sevenDaySplits
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.generatedAt = (try? container.decode(Date.self, forKey: .generatedAt)) ?? Date()
        self.lastUpdatedAt = try? container.decode(Date.self, forKey: .lastUpdatedAt)
        self.isStale = (try? container.decode(Bool.self, forKey: .isStale)) ?? false
        self.hasRefreshError = (try? container.decode(Bool.self, forKey: .hasRefreshError)) ?? false
        self.permissionState = (try? container.decode(ScreenTimePermissionState.self, forKey: .permissionState)) ?? .notDetermined
        self.dataSource = (try? container.decode(DataSourceProvenance.self, forKey: .dataSource)) ?? .manualOnly
        self.privacyMode = (try? container.decode(WidgetPrivacyMode.self, forKey: .privacyMode)) ?? .full
        self.rangePreference = (try? container.decode(WidgetRangePreference.self, forKey: .rangePreference)) ?? .todayHourly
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
        self.ratioSubtitle = (try? container.decode(String.self, forKey: .ratioSubtitle)) ?? ""
        self.goalHeadline = try? container.decode(String.self, forKey: .goalHeadline)
        self.goalDetail = try? container.decode(String.self, forKey: .goalDetail)
        self.goalProgressFraction = try? container.decode(Double.self, forKey: .goalProgressFraction)
        self.isOverGoalWarning = (try? container.decode(Bool.self, forKey: .isOverGoalWarning)) ?? false
        self.hourlySplits = (try? container.decode([WidgetCompactBucket].self, forKey: .hourlySplits)) ?? []
        self.sevenDaySplits = (try? container.decode([WidgetCompactBucket].self, forKey: .sevenDaySplits)) ?? []
    }

    public func applyingLiveTotals(
        _ liveTotals: MonitorLiveTotals?,
        todayAdjustment: SharedDayAdjustment? = nil,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> WidgetSnapshot {
        let merged = WidgetLiveMerge.merge(
            input: WidgetLiveMergeInput(
                rawWorkMinutes: rawWorkMinutes,
                rawRelaxMinutes: rawRelaxMinutes,
                manualWorkAdjustmentMinutes: manualWorkAdjustmentMinutes,
                manualRelaxAdjustmentMinutes: manualRelaxAdjustmentMinutes,
                lastUpdatedAt: lastUpdatedAt,
                todayDateLabel: todayDateLabel,
                explicitlyStale: isStale,
                allowsLiveScreenTimeOverlay: dataSource == .liveScreenTime
            ),
            liveTotals: liveTotals,
            todayAdjustment: todayAdjustment,
            now: now,
            calendar: calendar
        )
        var copy = self
        copy.rawWorkMinutes = merged.rawWorkMinutes
        copy.rawRelaxMinutes = merged.rawRelaxMinutes
        copy.manualWorkAdjustmentMinutes = merged.manualWorkAdjustmentMinutes
        copy.manualRelaxAdjustmentMinutes = merged.manualRelaxAdjustmentMinutes
        copy.workMinutes = merged.workMinutes
        copy.relaxMinutes = merged.relaxMinutes
        copy.ratioFormatted = merged.ratioFormatted
        copy.todayDateLabel = merged.todayDateLabel
        copy.lastUpdatedAt = merged.lastUpdatedAt
        copy.isStale = merged.isStale
        return copy
    }

    public static let sample = WidgetSnapshot(
        generatedAt: Date(),
        lastUpdatedAt: Date(),
        isStale: false,
        hasRefreshError: false,
        permissionState: .authorized,
        dataSource: .sampleData,
        privacyMode: .full,
        rangePreference: .todayHourly,
        todayDateLabel: "Today",
        workMinutes: 144, // 2h 24m
        relaxMinutes: 60,  // 1h 00m
        unclassifiedMinutes: 18,
        ratioFormatted: "2.4 : 1",
        ratioSubtitle: "Focus to Rest Rhythm",
        goalHeadline: "Daily Work Target",
        goalDetail: "42m left to reach 3h 06m target",
        goalProgressFraction: 0.84,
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

    /// Honest empty state for the widget and its in-app preview. Never demo numbers.
    public static let empty = WidgetSnapshot(
        lastUpdatedAt: nil,
        permissionState: .notDetermined,
        dataSource: .manualOnly,
        todayDateLabel: "Today",
        workMinutes: 0,
        relaxMinutes: 0,
        unclassifiedMinutes: 0,
        ratioFormatted: "—",
        ratioSubtitle: "No activity yet.",
        goalHeadline: nil,
        goalDetail: nil,
        goalProgressFraction: nil,
        hourlySplits: [],
        sevenDaySplits: []
    )
}

// MARK: - Formatting Utilities

public enum DurationFormatting {
    public static func shortHoursMinutes(minutes: Int) -> String {
        let absMinutes = abs(minutes)
        let sign = minutes < 0 ? "-" : ""
        let hours = absMinutes / 60
        let mins = absMinutes % 60
        if hours > 0 && mins > 0 {
            return "\(sign)\(hours)h \(mins)m"
        } else if hours > 0 {
            return "\(sign)\(hours)h"
        } else {
            return "\(sign)\(mins)m"
        }
    }

    public static func signedHoursMinutes(minutes: Int) -> String {
        if minutes == 0 { return "0m" }
        let prefix = minutes > 0 ? "+" : "-"
        return "\(prefix)\(shortHoursMinutes(minutes: abs(minutes)))"
    }

    public static func accessibleDuration(minutes: Int) -> String {
        let absMinutes = abs(minutes)
        let hours = absMinutes / 60
        let mins = absMinutes % 60
        var parts: [String] = []
        if hours > 0 {
            parts.append("\(hours) \(hours == 1 ? "hour" : "hours")")
        }
        if mins > 0 || parts.isEmpty {
            parts.append("\(mins) \(mins == 1 ? "minute" : "minutes")")
        }
        return parts.joined(separator: " ")
    }

    public static func formatRatio(workSeconds: Int, relaxSeconds: Int) -> (display: String, numeric: Double?, explanation: String) {
        if workSeconds <= 0 && relaxSeconds <= 0 {
            return ("—", nil, "No activity yet.")
        }
        if relaxSeconds <= 0 {
            return ("—", nil, "No relax time recorded yet, so a ratio is not available.")
        }
        let ratio = Double(workSeconds) / Double(relaxSeconds)
        if workSeconds == 0 {
            return ("0.0 : 1", 0.0, "Relax time recorded with no work time yet.")
        }
        if ratio < 0.1 {
            return ("< 0.1 : 1", ratio, "Work time is less than one-tenth of relax time.")
        }
        let rounded = (ratio * 10.0).rounded() / 10.0
        return (String(format: "%.1f : 1", rounded), ratio, "Work minutes divided by relax minutes.")
    }
}
