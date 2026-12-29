import Foundation

// MARK: - Analytics Range & Validation Errors

public enum AnalyticsRangePreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case today
    case trailing30Days
    case oneYear
    case custom

    public var id: String { rawValue }

    public var shortTitle: String {
        switch self {
        case .today: return "Today"
        case .trailing30Days: return "30 Days"
        case .oneYear: return "1 Year"
        case .custom: return "Custom"
        }
    }

    public var fullTitle: String {
        switch self {
        case .today: return "Today"
        case .trailing30Days: return "Last 30 Days"
        case .oneYear: return "Past 12 Months"
        case .custom: return "Custom Range"
        }
    }
}

public enum CustomRangeValidationError: LocalizedError, Equatable, Sendable {
    case endDateBeforeStartDate
    case rangeTooLong(maxDays: Int)

    public var errorDescription: String? {
        switch self {
        case .endDateBeforeStartDate:
            return "End date cannot be earlier than start date. Select an end date on or after the start date."
        case .rangeTooLong(let maxDays):
            return "Custom range cannot exceed \(maxDays) calendar days."
        }
    }
}

public enum AggregationGranularity: String, Codable, Sendable {
    case hourly
    case daily
    case weekly
    case monthly

    public var displayName: String {
        switch self {
        case .hourly: return "Hourly buckets"
        case .daily: return "Daily buckets"
        case .weekly: return "Weekly aggregates"
        case .monthly: return "Monthly aggregates"
        }
    }
}

// MARK: - Aggregated Output Models

public struct ChartSeriesPoint: Identifiable, Equatable, Sendable {
    public var id: String
    public var label: String
    public var detailedDateLabel: String
    public var intervalStart: Date
    public var intervalEnd: Date
    public var workMinutes: Int
    public var relaxMinutes: Int
    public var unclassifiedMinutes: Int
    public var rawWorkSeconds: Int
    public var rawRelaxSeconds: Int
    public var manualWorkAdjustmentSeconds: Int
    public var manualRelaxAdjustmentSeconds: Int
    public var isPartialInterval: Bool

    public var ratioFormatted: String {
        DurationFormatting.formatRatio(workSeconds: workMinutes * 60, relaxSeconds: relaxMinutes * 60).display
    }

    public var numericRatio: Double? {
        DurationFormatting.formatRatio(workSeconds: workMinutes * 60, relaxSeconds: relaxMinutes * 60).numeric
    }

    public var totalTrackedMinutes: Int {
        workMinutes + relaxMinutes + unclassifiedMinutes
    }
}

public struct AppUsageItemSummary: Identifiable, Equatable, Sendable {
    public var stableTokenID: String
    public var displayName: String
    public var categoryName: String
    public var symbolName: String
    public var classification: AppCategoryClass
    public var durationSeconds: Int
    public var deviceName: String
    public var deviceIcon: String

    public var id: String { stableTokenID }
    public var durationMinutes: Int { Int((Double(durationSeconds) / 60.0).rounded()) }

    public var isWebsite: Bool {
        stableTokenID.contains("web.") || displayName.contains(".com") || displayName.contains(".org") || displayName.contains(".net") || displayName.contains(".io")
    }

    public var deviceBadge: String {
        deviceName
    }

    public init(
        stableTokenID: String,
        displayName: String,
        categoryName: String,
        symbolName: String,
        classification: AppCategoryClass,
        durationSeconds: Int,
        deviceName: String? = nil,
        deviceIcon: String? = nil
    ) {
        self.stableTokenID = stableTokenID
        self.displayName = displayName
        self.categoryName = categoryName
        self.symbolName = symbolName
        self.classification = classification
        self.durationSeconds = durationSeconds

        let isWeb = stableTokenID.contains("web.") || displayName.contains(".com") || displayName.contains(".org") || displayName.contains(".net") || displayName.contains(".io")
        self.deviceName = deviceName ?? (isWeb ? "Web" : "iPhone")
        self.deviceIcon = deviceIcon ?? (isWeb ? "globe" : "iphone")
    }
}

public enum GoalAdherenceStatus: String, Codable, Equatable, Sendable {
    case met
    case inProgress
    case exceededLimit
    case outsideRange
    case awaitingActivity

    public var symbolName: String {
        switch self {
        case .met: return "checkmark.circle.fill"
        case .inProgress: return "clock.badge.checkmark"
        case .exceededLimit: return "exclamationmark.triangle.fill"
        case .outsideRange: return "arrow.left.and.right.circle"
        case .awaitingActivity: return "circle.dashed"
        }
    }

    public var badgeLabel: String {
        switch self {
        case .met: return "TARGET MET"
        case .inProgress: return "IN PROGRESS"
        case .exceededLimit: return "OVER LIMIT"
        case .outsideRange: return "OUTSIDE RANGE"
        case .awaitingActivity: return "NO ACTIVITY YET"
        }
    }

    public var isAlertState: Bool {
        self == .exceededLimit
    }
}

public struct GoalEvaluationResult: Identifiable, Equatable, Sendable {
    public var goal: Goal
    public var status: GoalAdherenceStatus
    public var progressFraction: Double
    public var headline: String
    public var detailCopy: String
    public var daysMetCount: Int?
    public var totalEvaluatedDays: Int?

    public var id: UUID { goal.id }
}

public struct BaselineComparisonSummary: Equatable, Sendable {
    public var baselineName: String
    public var isBaselineAvailable: Bool
    public var workDeltaMinutes: Int
    public var workPercentChange: Double?
    public var relaxDeltaMinutes: Int
    public var relaxPercentChange: Double?
    public var workComparisonSentence: String
    public var relaxComparisonSentence: String
    public var combinedSummarySentence: String
}

public struct DayBreakdownSummary: Equatable, Sendable {
    public var localDay: LocalCalendarDay
    public var isPartialDaySoFar: Bool
    public var rawSourceWorkSeconds: Int
    public var rawSourceRelaxSeconds: Int
    public var unclassifiedSeconds: Int
    public var excludedSeconds: Int
    public var manualWorkAdjustmentSeconds: Int
    public var manualRelaxAdjustmentSeconds: Int
    public var adjustedWorkSeconds: Int
    public var adjustedRelaxSeconds: Int
    public var wasWorkClampedAtZero: Bool
    public var wasRelaxClampedAtZero: Bool
    public var ratioDisplay: String
    public var unroundedRatio: Double?
    public var ratioExplanation: String

    public var rawSourceWorkMinutes: Int { Int((Double(rawSourceWorkSeconds) / 60.0).rounded()) }
    public var rawSourceRelaxMinutes: Int { Int((Double(rawSourceRelaxSeconds) / 60.0).rounded()) }
    public var manualWorkAdjustmentMinutes: Int { Int((Double(manualWorkAdjustmentSeconds) / 60.0).rounded()) }
    public var manualRelaxAdjustmentMinutes: Int { Int((Double(manualRelaxAdjustmentSeconds) / 60.0).rounded()) }
    public var adjustedWorkMinutes: Int { Int((Double(adjustedWorkSeconds) / 60.0).rounded()) }
    public var adjustedRelaxMinutes: Int { Int((Double(adjustedRelaxSeconds) / 60.0).rounded()) }
    public var unclassifiedMinutes: Int { Int((Double(unclassifiedSeconds) / 60.0).rounded()) }
    public var excludedMinutes: Int { Int((Double(excludedSeconds) / 60.0).rounded()) }
}

public struct PeriodReportSummary: Equatable, Sendable {
    public var rangePreset: AnalyticsRangePreset
    public var granularity: AggregationGranularity
    public var startDate: Date
    public var endDate: Date
    public var inclusiveDateRangeLabel: String
    public var calendarDayCount: Int
    public var completedDayCount: Int
    public var includesPartialToday: Bool
    public var partialDataNote: String?

    public var rawSourceWorkSeconds: Int
    public var rawSourceRelaxSeconds: Int
    public var unclassifiedSeconds: Int
    public var excludedSeconds: Int
    public var manualWorkAdjustmentSeconds: Int
    public var manualRelaxAdjustmentSeconds: Int
    public var adjustedWorkSeconds: Int
    public var adjustedRelaxSeconds: Int
    public var wasWorkClampedAtZero: Bool
    public var wasRelaxClampedAtZero: Bool

    public var totalWorkMinutes: Int { Int((Double(adjustedWorkSeconds) / 60.0).rounded()) }
    public var totalRelaxMinutes: Int { Int((Double(adjustedRelaxSeconds) / 60.0).rounded()) }
    public var totalUnclassifiedMinutes: Int { Int((Double(unclassifiedSeconds) / 60.0).rounded()) }
    public var totalExcludedMinutes: Int { Int((Double(excludedSeconds) / 60.0).rounded()) }
    public var rawWorkMinutes: Int { Int((Double(rawSourceWorkSeconds) / 60.0).rounded()) }
    public var rawRelaxMinutes: Int { Int((Double(rawSourceRelaxSeconds) / 60.0).rounded()) }
    public var manualWorkMinutes: Int { Int((Double(manualWorkAdjustmentSeconds) / 60.0).rounded()) }
    public var manualRelaxMinutes: Int { Int((Double(manualRelaxAdjustmentSeconds) / 60.0).rounded()) }

    public var dailyAverageWorkMinutes: Int
    public var dailyAverageRelaxMinutes: Int
    public var ratioDisplay: String
    public var unroundedRatio: Double?
    public var ratioExplanation: String

    public var seriesPoints: [ChartSeriesPoint]
    public var appSummaries: [AppUsageItemSummary]
    public var goalEvaluations: [GoalEvaluationResult]
    public var baselineComparison: BaselineComparisonSummary
}

// MARK: - Deterministic Usage Aggregation Engine

public struct UsageAggregationEngine: Sendable {
    public init() {}

    /// Builds a Calendar bound to the specified TimeZone and week-start weekday.
    public static func makeCalendar(timeZone: TimeZone, firstWeekday: Int = 2) -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        cal.firstWeekday = firstWeekday
        return cal
    }

    // MARK: - 1. Overlap Deduplication & Source Precedence

    /// Deduplicates overlapping `UsageBucket` entries for the same `appTokenID`.
    /// Higher-precedence `UsageSourceType` wins when intervals overlap; within the same `sourceType`,
    /// overlapping intervals are merged proportionally so double-reporting never inflates totals.
    public static func deduplicateBuckets(_ buckets: [UsageBucket]) -> [UsageBucket] {
        guard buckets.count > 1 else { return buckets }

        let validBuckets = buckets.filter { $0.intervalEnd > $0.intervalStart && $0.sourceDurationSeconds > 0 }
        let groupedByApp = Dictionary(grouping: validBuckets, by: \.appTokenID)
        var result: [UsageBucket] = []

        for (_, appBuckets) in groupedByApp {
            // Sort by start date ascending, then by sourceType precedence descending, then by lastObservedAt descending
            let sorted = appBuckets.sorted { lhs, rhs in
                if lhs.intervalStart != rhs.intervalStart {
                    return lhs.intervalStart < rhs.intervalStart
                }
                if lhs.sourceType != rhs.sourceType {
                    return lhs.sourceType > rhs.sourceType
                }
                return lhs.lastObservedAt > rhs.lastObservedAt
            }

            var accepted: [UsageBucket] = []
            for candidate in sorted {
                // Check if an already accepted bucket covers this exact or overlapping window
                var remainingStart = candidate.intervalStart
                let candidateEnd = candidate.intervalEnd
                let candidateSpan = candidateEnd.timeIntervalSince(candidate.intervalStart)
                guard candidateSpan > 0 else { continue }

                var isCompletelyCovered = false
                for existing in accepted {
                    let overlapStart = max(remainingStart, existing.intervalStart)
                    let overlapEnd = min(candidateEnd, existing.intervalEnd)
                    if overlapEnd > overlapStart {
                        if existing.intervalStart <= remainingStart && existing.intervalEnd >= candidateEnd {
                            isCompletelyCovered = true
                            break
                        } else if existing.intervalStart <= remainingStart {
                            remainingStart = existing.intervalEnd
                        }
                    }
                }

                if !isCompletelyCovered && remainingStart < candidateEnd {
                    let remainingSpan = candidateEnd.timeIntervalSince(remainingStart)
                    let fraction = max(0.0, min(1.0, remainingSpan / candidateSpan))
                    let scaledDuration = Int((Double(candidate.sourceDurationSeconds) * fraction).rounded())
                    if scaledDuration > 0 {
                        var trimmed = candidate
                        trimmed.intervalStart = remainingStart
                        trimmed.sourceDurationSeconds = scaledDuration
                        accepted.append(trimmed)
                    }
                }
            }
            result.append(contentsOf: accepted)
        }

        return result.sorted { $0.intervalStart < $1.intervalStart }
    }

    // MARK: - 2. Calendar-Boundary Day Splitting (DST-Safe)

    /// Splits a `UsageBucket` across local calendar day boundaries (`[startOfDay, nextStartOfDay)`).
    /// Handles 23-hour spring-forward DST days and 25-hour fall-back DST days accurately via `Calendar`.
    public static func splitBucketByLocalDays(
        _ bucket: UsageBucket,
        calendar: Calendar
    ) -> [(day: LocalCalendarDay, seconds: Int, overlapStart: Date, overlapEnd: Date)] {
        guard bucket.intervalEnd > bucket.intervalStart, bucket.sourceDurationSeconds > 0 else {
            return []
        }

        let totalIntervalSeconds = bucket.intervalEnd.timeIntervalSince(bucket.intervalStart)
        guard totalIntervalSeconds > 0 else { return [] }

        var slices: [(day: LocalCalendarDay, seconds: Int, overlapStart: Date, overlapEnd: Date)] = []
        var cursorDayStart = calendar.startOfDay(for: bucket.intervalStart)
        var allocatedSeconds = 0

        while cursorDayStart < bucket.intervalEnd {
            guard let nextDayStart = calendar.date(byAdding: .day, value: 1, to: cursorDayStart) else {
                break
            }
            let overlapStart = max(bucket.intervalStart, cursorDayStart)
            let overlapEnd = min(bucket.intervalEnd, nextDayStart)
            if overlapEnd > overlapStart {
                let overlapSpan = overlapEnd.timeIntervalSince(overlapStart)
                let fraction = overlapSpan / totalIntervalSeconds
                let sliceSeconds: Int
                if nextDayStart >= bucket.intervalEnd {
                    sliceSeconds = max(0, bucket.sourceDurationSeconds - allocatedSeconds)
                } else {
                    sliceSeconds = Int((Double(bucket.sourceDurationSeconds) * fraction).rounded())
                }
                allocatedSeconds += sliceSeconds
                let localDay = LocalCalendarDay(date: cursorDayStart, calendar: calendar)
                slices.append((localDay, sliceSeconds, overlapStart, overlapEnd))
            }
            cursorDayStart = nextDayStart
        }

        return slices
    }

    /// Splits one app's recorded seconds into Work, Relax, Unclassified and Excluded parts.
    /// When the app has a work split (Split Time), that share overrides its plain class.
    public static func allocateSeconds(
        _ seconds: Int,
        classification: AppCategoryClass,
        workSplitPercent: Double? = nil
    ) -> (work: Int, relax: Int, unclassified: Int, excluded: Int) {
        guard seconds > 0 else { return (0, 0, 0, 0) }
        if classification == .excluded { return (0, 0, 0, seconds) }
        if let workSplitPercent {
            let clamped = min(100.0, max(0.0, workSplitPercent))
            let work = Int((Double(seconds) * clamped / 100.0).rounded())
            return (work, seconds - work, 0, 0)
        }
        switch classification {
        case .work: return (seconds, 0, 0, 0)
        case .relax: return (0, seconds, 0, 0)
        case .unclassified: return (0, 0, seconds, 0)
        case .excluded: return (0, 0, 0, seconds)
        }
    }

    // MARK: - 3. Single Local Day Breakdown

    public static func summarizeDay(
        localDay: LocalCalendarDay,
        deduplicatedBuckets: [UsageBucket],
        classifications: [String: AppClassification],
        adjustments: [ManualAdjustment],
        calendar: Calendar,
        now: Date = Date()
    ) -> DayBreakdownSummary {
        let dayStart = localDay.startDate(in: calendar)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart.addingTimeInterval(86400)
        let todayKey = LocalCalendarDay(date: now, calendar: calendar)
        let isPartialDay = (localDay == todayKey) && (now >= dayStart && now < dayEnd)

        var rawWorkSeconds = 0
        var rawRelaxSeconds = 0
        var unclassifiedSeconds = 0
        var excludedSeconds = 0

        for bucket in deduplicatedBuckets {
            guard bucket.intervalEnd > dayStart && bucket.intervalStart < dayEnd else { continue }
            let daySlices = splitBucketByLocalDays(bucket, calendar: calendar)
            let appClass = classifications[bucket.appTokenID]?.classification ?? .unclassified
            let appSplit = classifications[bucket.appTokenID]?.workSplitPercent
            for slice in daySlices where slice.day == localDay {
                let parts = allocateSeconds(slice.seconds, classification: appClass, workSplitPercent: appSplit)
                rawWorkSeconds += parts.work
                rawRelaxSeconds += parts.relax
                unclassifiedSeconds += parts.unclassified
                excludedSeconds += parts.excluded
            }
        }

        let dayAdjustments = adjustments.filter { $0.localDate == localDay }
        let manualWorkSeconds = dayAdjustments
            .filter { $0.classification == .work }
            .reduce(0) { $0 + $1.signedDurationSeconds }
        let manualRelaxSeconds = dayAdjustments
            .filter { $0.classification == .relax }
            .reduce(0) { $0 + $1.signedDurationSeconds }

        let unClampedWork = rawWorkSeconds + manualWorkSeconds
        let unClampedRelax = rawRelaxSeconds + manualRelaxSeconds
        let wasWorkClamped = unClampedWork < 0
        let wasRelaxClamped = unClampedRelax < 0

        let adjustedWorkSeconds = max(0, unClampedWork)
        let adjustedRelaxSeconds = max(0, unClampedRelax)

        let ratioInfo = DurationFormatting.formatRatio(
            workSeconds: adjustedWorkSeconds,
            relaxSeconds: adjustedRelaxSeconds
        )

        return DayBreakdownSummary(
            localDay: localDay,
            isPartialDaySoFar: isPartialDay,
            rawSourceWorkSeconds: rawWorkSeconds,
            rawSourceRelaxSeconds: rawRelaxSeconds,
            unclassifiedSeconds: unclassifiedSeconds,
            excludedSeconds: excludedSeconds,
            manualWorkAdjustmentSeconds: manualWorkSeconds,
            manualRelaxAdjustmentSeconds: manualRelaxSeconds,
            adjustedWorkSeconds: adjustedWorkSeconds,
            adjustedRelaxSeconds: adjustedRelaxSeconds,
            wasWorkClampedAtZero: wasWorkClamped,
            wasRelaxClampedAtZero: wasRelaxClamped,
            ratioDisplay: ratioInfo.display,
            unroundedRatio: ratioInfo.numeric,
            ratioExplanation: ratioInfo.explanation
        )
    }

    // MARK: - 4. Goal Evaluation

    public static func evaluateGoal(
        _ goal: Goal,
        workMinutes: Int,
        relaxMinutes: Int,
        unroundedRatio: Double?,
        daySummaries: [DayBreakdownSummary] = []
    ) -> GoalEvaluationResult {
        var daysMet = 0
        let evaluatedDays = daySummaries.count
        if !daySummaries.isEmpty {
            for day in daySummaries {
                if isGoalMetOnSingleDay(
                    goal: goal,
                    workMinutes: day.adjustedWorkMinutes,
                    relaxMinutes: day.adjustedRelaxMinutes,
                    ratio: day.unroundedRatio
                ) {
                    daysMet += 1
                }
            }
        }

        switch goal.type {
        case .dailyWorkTarget:
            let target = max(1, goal.targetMinutes)
            let progress = min(1.5, Double(workMinutes) / Double(target))
            if workMinutes >= target {
                let extra = workMinutes - target
                let copy = extra > 0
                    ? "You reached today’s work target with \(DurationFormatting.shortHoursMinutes(minutes: extra)) above your \(DurationFormatting.shortHoursMinutes(minutes: target)) goal."
                    : "You reached today’s work target of \(DurationFormatting.shortHoursMinutes(minutes: target))."
                return GoalEvaluationResult(
                    goal: goal,
                    status: .met,
                    progressFraction: min(1.0, progress),
                    headline: goal.type.title,
                    detailCopy: copy,
                    daysMetCount: evaluatedDays > 1 ? daysMet : nil,
                    totalEvaluatedDays: evaluatedDays > 1 ? evaluatedDays : nil
                )
            } else {
                let remaining = target - workMinutes
                return GoalEvaluationResult(
                    goal: goal,
                    status: workMinutes == 0 ? .awaitingActivity : .inProgress,
                    progressFraction: max(0.0, progress),
                    headline: goal.type.title,
                    detailCopy: "You have \(DurationFormatting.shortHoursMinutes(minutes: remaining)) left to reach today’s work target.",
                    daysMetCount: evaluatedDays > 1 ? daysMet : nil,
                    totalEvaluatedDays: evaluatedDays > 1 ? evaluatedDays : nil
                )
            }

        case .dailyRelaxCeiling:
            let limit = max(1, goal.targetMinutes)
            let progress = Double(relaxMinutes) / Double(limit)
            if relaxMinutes > limit {
                let over = relaxMinutes - limit
                return GoalEvaluationResult(
                    goal: goal,
                    status: .exceededLimit,
                    progressFraction: 1.0,
                    headline: goal.type.title,
                    detailCopy: "You are \(DurationFormatting.shortHoursMinutes(minutes: over)) over your relax limit today.",
                    daysMetCount: evaluatedDays > 1 ? daysMet : nil,
                    totalEvaluatedDays: evaluatedDays > 1 ? evaluatedDays : nil
                )
            } else {
                let remaining = limit - relaxMinutes
                return GoalEvaluationResult(
                    goal: goal,
                    status: workMinutes == 0 && relaxMinutes == 0 ? .awaitingActivity : .met,
                    progressFraction: max(0.0, min(1.0, progress)),
                    headline: goal.type.title,
                    detailCopy: "You have \(DurationFormatting.shortHoursMinutes(minutes: remaining)) remaining under your \(DurationFormatting.shortHoursMinutes(minutes: limit)) relax ceiling.",
                    daysMetCount: evaluatedDays > 1 ? daysMet : nil,
                    totalEvaluatedDays: evaluatedDays > 1 ? evaluatedDays : nil
                )
            }

        case .workToRelaxRatioRange:
            let minR = min(goal.minRatio, goal.maxRatio)
            let maxR = max(goal.minRatio, goal.maxRatio)
            guard let ratio = unroundedRatio else {
                return GoalEvaluationResult(
                    goal: goal,
                    status: .awaitingActivity,
                    progressFraction: 0.0,
                    headline: goal.type.title,
                    detailCopy: "No relax time recorded yet, so a ratio is not available to compare against \(String(format: "%.1f : 1 – %.1f : 1", minR, maxR)).",
                    daysMetCount: evaluatedDays > 1 ? daysMet : nil,
                    totalEvaluatedDays: evaluatedDays > 1 ? evaluatedDays : nil
                )
            }

            if ratio >= minR && ratio <= maxR {
                return GoalEvaluationResult(
                    goal: goal,
                    status: .met,
                    progressFraction: 1.0,
                    headline: goal.type.title,
                    detailCopy: String(format: "Current ratio (%.1f : 1) is within your %.1f : 1 to %.1f : 1 target range.", ratio, minR, maxR),
                    daysMetCount: evaluatedDays > 1 ? daysMet : nil,
                    totalEvaluatedDays: evaluatedDays > 1 ? evaluatedDays : nil
                )
            } else if ratio < minR {
                let progress = minR > 0 ? max(0.0, min(0.95, ratio / minR)) : 0.0
                return GoalEvaluationResult(
                    goal: goal,
                    status: .outsideRange,
                    progressFraction: progress,
                    headline: goal.type.title,
                    detailCopy: String(format: "Current ratio (%.1f : 1) is below your %.1f : 1 minimum target.", ratio, minR),
                    daysMetCount: evaluatedDays > 1 ? daysMet : nil,
                    totalEvaluatedDays: evaluatedDays > 1 ? evaluatedDays : nil
                )
            } else {
                return GoalEvaluationResult(
                    goal: goal,
                    status: .outsideRange,
                    progressFraction: 1.0,
                    headline: goal.type.title,
                    detailCopy: String(format: "Current ratio (%.1f : 1) is above your %.1f : 1 upper target.", ratio, maxR),
                    daysMetCount: evaluatedDays > 1 ? daysMet : nil,
                    totalEvaluatedDays: evaluatedDays > 1 ? evaluatedDays : nil
                )
            }
        }
    }

    /// Averages count only days with recorded time. Days before the app was set up, or without
    /// data, are unknown, not zero. At least 1, so it is safe to divide by.
    private static func countActiveDays(_ days: [DayBreakdownSummary]) -> Int {
        max(1, days.filter { $0.adjustedWorkSeconds > 0 || $0.adjustedRelaxSeconds > 0 }.count)
    }

    private static func isGoalMetOnSingleDay(
        goal: Goal,
        workMinutes: Int,
        relaxMinutes: Int,
        ratio: Double?
    ) -> Bool {
        switch goal.type {
        case .dailyWorkTarget:
            return workMinutes >= goal.targetMinutes
        case .dailyRelaxCeiling:
            return (workMinutes > 0 || relaxMinutes > 0) && relaxMinutes <= goal.targetMinutes
        case .workToRelaxRatioRange:
            guard let ratio else { return false }
            let low = min(goal.minRatio, goal.maxRatio)
            let high = max(goal.minRatio, goal.maxRatio)
            return ratio >= low && ratio <= high
        }
    }

    // MARK: - 5. Baseline Comparison Builder

    public static func buildBaselineComparison(
        currentWorkMinutes: Int,
        currentRelaxMinutes: Int,
        baselineWorkMinutes: Int?,
        baselineRelaxMinutes: Int?,
        baselineName: String
    ) -> BaselineComparisonSummary {
        guard let baseWork = baselineWorkMinutes,
              let baseRelax = baselineRelaxMinutes,
              (baseWork > 0 || baseRelax > 0) else {
            return BaselineComparisonSummary(
                baselineName: baselineName,
                isBaselineAvailable: false,
                workDeltaMinutes: currentWorkMinutes,
                workPercentChange: nil,
                relaxDeltaMinutes: currentRelaxMinutes,
                relaxPercentChange: nil,
                workComparisonSentence: "No comparison yet for \(baselineName).",
                relaxComparisonSentence: "No comparison yet for \(baselineName).",
                combinedSummarySentence: "No prior baseline data is available for \(baselineName) yet."
            )
        }

        let workDelta = currentWorkMinutes - baseWork
        let relaxDelta = currentRelaxMinutes - baseRelax

        let workPercent: Double? = baseWork > 0
            ? (Double(workDelta) / Double(baseWork)) * 100.0
            : nil
        let relaxPercent: Double? = baseRelax > 0
            ? (Double(relaxDelta) / Double(baseRelax)) * 100.0
            : nil

        let workSentence: String
        if workDelta == 0 {
            workSentence = "Work time matches your \(baselineName)."
        } else {
            let direction = workDelta > 0 ? "up" : "down"
            let durationText = DurationFormatting.shortHoursMinutes(minutes: abs(workDelta))
            if let pct = workPercent {
                workSentence = String(format: "Work time is %@ %@ (%.0f%%) from your %@.", direction, durationText, abs(pct), baselineName)
            } else {
                workSentence = "Work time is \(direction) \(durationText) from your \(baselineName)."
            }
        }

        let relaxSentence: String
        if relaxDelta == 0 {
            relaxSentence = "Relax time matches your \(baselineName)."
        } else {
            let direction = relaxDelta > 0 ? "up" : "down"
            let durationText = DurationFormatting.shortHoursMinutes(minutes: abs(relaxDelta))
            if let pct = relaxPercent {
                relaxSentence = String(format: "Relax time is %@ %@ (%.0f%%) from your %@.", direction, durationText, abs(pct), baselineName)
            } else {
                relaxSentence = "Relax time is \(direction) \(durationText) from your \(baselineName)."
            }
        }

        return BaselineComparisonSummary(
            baselineName: baselineName,
            isBaselineAvailable: true,
            workDeltaMinutes: workDelta,
            workPercentChange: workPercent,
            relaxDeltaMinutes: relaxDelta,
            relaxPercentChange: relaxPercent,
            workComparisonSentence: workSentence,
            relaxComparisonSentence: relaxSentence,
            combinedSummarySentence: "\(workSentence) \(relaxSentence)"
        )
    }

    // MARK: - 6. Full Period Report Generation (Today, 30D, 1Y, Custom)

    public static func validateCustomRange(
        startDate: Date,
        endDate: Date,
        calendar: Calendar,
        maxDays: Int = 730
    ) throws -> (normalizedStart: Date, normalizedEnd: Date, dayCount: Int) {
        let normStart = calendar.startOfDay(for: startDate)
        let normEnd = calendar.startOfDay(for: endDate)
        if normEnd < normStart {
            throw CustomRangeValidationError.endDateBeforeStartDate
        }
        let comps = calendar.dateComponents([.day], from: normStart, to: normEnd)
        let days = (comps.day ?? 0) + 1
        if days > maxDays {
            throw CustomRangeValidationError.rangeTooLong(maxDays: maxDays)
        }
        return (normStart, normEnd, days)
    }

    public static func generateReport(
        preset: AnalyticsRangePreset,
        customStart: Date? = nil,
        customEnd: Date? = nil,
        buckets: [UsageBucket],
        classifications: [String: AppClassification],
        adjustments: [ManualAdjustment],
        goals: [Goal],
        calendar: Calendar,
        now: Date = Date()
    ) -> PeriodReportSummary {
        let deduplicated = deduplicateBuckets(buckets)
        let todayStart = calendar.startOfDay(for: now)

        switch preset {
        case .today:
            return buildTodayReport(
                todayStart: todayStart,
                deduplicated: deduplicated,
                classifications: classifications,
                adjustments: adjustments,
                goals: goals,
                calendar: calendar,
                now: now
            )

        case .trailing30Days:
            let start = calendar.date(byAdding: .day, value: -29, to: todayStart) ?? todayStart
            return buildDayRangeReport(
                preset: .trailing30Days,
                startDate: start,
                endDate: todayStart,
                deduplicated: deduplicated,
                classifications: classifications,
                adjustments: adjustments,
                goals: goals,
                calendar: calendar,
                now: now
            )

        case .oneYear:
            return buildOneYearMonthlyReport(
                todayStart: todayStart,
                deduplicated: deduplicated,
                classifications: classifications,
                adjustments: adjustments,
                goals: goals,
                calendar: calendar,
                now: now
            )

        case .custom:
            let rawStart = customStart ?? (calendar.date(byAdding: .day, value: -13, to: todayStart) ?? todayStart)
            let rawEnd = customEnd ?? todayStart
            let normStart = calendar.startOfDay(for: min(rawStart, rawEnd))
            let normEnd = calendar.startOfDay(for: max(rawStart, rawEnd))
            return buildDayRangeReport(
                preset: .custom,
                startDate: normStart,
                endDate: normEnd,
                deduplicated: deduplicated,
                classifications: classifications,
                adjustments: adjustments,
                goals: goals,
                calendar: calendar,
                now: now
            )
        }
    }

    // MARK: - Today (Hourly) Report

    private static func buildTodayReport(
        todayStart: Date,
        deduplicated: [UsageBucket],
        classifications: [String: AppClassification],
        adjustments: [ManualAdjustment],
        goals: [Goal],
        calendar: Calendar,
        now: Date
    ) -> PeriodReportSummary {
        let todayEnd = calendar.date(byAdding: .day, value: 1, to: todayStart) ?? todayStart.addingTimeInterval(86400)
        let todayKey = LocalCalendarDay(date: todayStart, calendar: calendar)
        let daySummary = summarizeDay(
            localDay: todayKey,
            deduplicatedBuckets: deduplicated,
            classifications: classifications,
            adjustments: adjustments,
            calendar: calendar,
            now: now
        )

        // Build hourly buckets across local calendar hours in Today
        var hourlyPoints: [ChartSeriesPoint] = []
        let hourFormatter = DateFormatter()
        hourFormatter.calendar = calendar
        hourFormatter.timeZone = calendar.timeZone
        hourFormatter.dateFormat = "ha"

        let detailFormatter = DateFormatter()
        detailFormatter.calendar = calendar
        detailFormatter.timeZone = calendar.timeZone
        detailFormatter.dateFormat = "EEE, MMM d • h:mm a"

        var cursor = todayStart
        var hourIndex = 0
        while cursor < todayEnd && hourIndex < 25 {
            let nextHour = calendar.date(byAdding: .hour, value: 1, to: cursor) ?? cursor.addingTimeInterval(3600)
            var hourWorkSec = 0
            var hourRelaxSec = 0
            var hourUnclassifiedSec = 0

            for bucket in deduplicated {
                guard bucket.intervalEnd > cursor && bucket.intervalStart < nextHour else { continue }
                let overlapStart = max(bucket.intervalStart, cursor)
                let overlapEnd = min(bucket.intervalEnd, nextHour)
                if overlapEnd > overlapStart {
                    let span = bucket.intervalEnd.timeIntervalSince(bucket.intervalStart)
                    let fraction = span > 0 ? overlapEnd.timeIntervalSince(overlapStart) / span : 0
                    let sec = Int((Double(bucket.sourceDurationSeconds) * fraction).rounded())
                    let cls = classifications[bucket.appTokenID]?.classification ?? .unclassified
                    let parts = allocateSeconds(
                        sec,
                        classification: cls,
                        workSplitPercent: classifications[bucket.appTokenID]?.workSplitPercent
                    )
                    hourWorkSec += parts.work
                    hourRelaxSec += parts.relax
                    hourUnclassifiedSec += parts.unclassified
                }
            }

            let isCurrentHour = (now >= cursor && now < nextHour)
            hourlyPoints.append(
                ChartSeriesPoint(
                    id: "hour-\(hourIndex)-\(Int(cursor.timeIntervalSince1970))",
                    label: hourFormatter.string(from: cursor).lowercased(),
                    detailedDateLabel: detailFormatter.string(from: cursor),
                    intervalStart: cursor,
                    intervalEnd: nextHour,
                    workMinutes: Int((Double(hourWorkSec) / 60.0).rounded()),
                    relaxMinutes: Int((Double(hourRelaxSec) / 60.0).rounded()),
                    unclassifiedMinutes: Int((Double(hourUnclassifiedSec) / 60.0).rounded()),
                    rawWorkSeconds: hourWorkSec,
                    rawRelaxSeconds: hourRelaxSec,
                    manualWorkAdjustmentSeconds: 0,
                    manualRelaxAdjustmentSeconds: 0,
                    isPartialInterval: isCurrentHour
                )
            )
            cursor = nextHour
            hourIndex += 1
        }

        // Compute trailing 30-day daily average baseline (excluding today)
        var priorWorkMinutesTotal = 0
        var priorRelaxMinutesTotal = 0
        var priorDaysWithActivity = 0
        for offset in 1...30 {
            if let d = calendar.date(byAdding: .day, value: -offset, to: todayStart) {
                let key = LocalCalendarDay(date: d, calendar: calendar)
                let s = summarizeDay(
                    localDay: key,
                    deduplicatedBuckets: deduplicated,
                    classifications: classifications,
                    adjustments: adjustments,
                    calendar: calendar,
                    now: now
                )
                if s.adjustedWorkSeconds > 0 || s.adjustedRelaxSeconds > 0 {
                    priorDaysWithActivity += 1
                    priorWorkMinutesTotal += s.adjustedWorkMinutes
                    priorRelaxMinutesTotal += s.adjustedRelaxMinutes
                }
            }
        }

        let avgWorkBaseline: Int? = priorDaysWithActivity > 0 ? Int((Double(priorWorkMinutesTotal) / Double(priorDaysWithActivity)).rounded()) : nil
        let avgRelaxBaseline: Int? = priorDaysWithActivity > 0 ? Int((Double(priorRelaxMinutesTotal) / Double(priorDaysWithActivity)).rounded()) : nil

        let baselineComparison = buildBaselineComparison(
            currentWorkMinutes: daySummary.adjustedWorkMinutes,
            currentRelaxMinutes: daySummary.adjustedRelaxMinutes,
            baselineWorkMinutes: avgWorkBaseline,
            baselineRelaxMinutes: avgRelaxBaseline,
            baselineName: "30-day daily average"
        )

        let activeGoals = goals.filter(\.isActive)
        let goalResults = activeGoals.map { goal in
            evaluateGoal(
                goal,
                workMinutes: daySummary.adjustedWorkMinutes,
                relaxMinutes: daySummary.adjustedRelaxMinutes,
                unroundedRatio: daySummary.unroundedRatio,
                daySummaries: [daySummary]
            )
        }

        let appItems = summarizeAppsInInterval(
            start: todayStart,
            end: todayEnd,
            deduplicated: deduplicated,
            classifications: classifications
        )

        let dateLabelFormatter = DateFormatter()
        dateLabelFormatter.calendar = calendar
        dateLabelFormatter.timeZone = calendar.timeZone
        dateLabelFormatter.dateFormat = "EEEE, MMM d"

        return PeriodReportSummary(
            rangePreset: .today,
            granularity: .hourly,
            startDate: todayStart,
            endDate: todayEnd,
            inclusiveDateRangeLabel: "\(dateLabelFormatter.string(from: todayStart)) (Today so far)",
            calendarDayCount: 1,
            completedDayCount: daySummary.isPartialDaySoFar ? 0 : 1,
            includesPartialToday: daySummary.isPartialDaySoFar,
            partialDataNote: daySummary.isPartialDaySoFar
                ? "Today is in progress. Values reflect activity recorded so far today."
                : nil,
            rawSourceWorkSeconds: daySummary.rawSourceWorkSeconds,
            rawSourceRelaxSeconds: daySummary.rawSourceRelaxSeconds,
            unclassifiedSeconds: daySummary.unclassifiedSeconds,
            excludedSeconds: daySummary.excludedSeconds,
            manualWorkAdjustmentSeconds: daySummary.manualWorkAdjustmentSeconds,
            manualRelaxAdjustmentSeconds: daySummary.manualRelaxAdjustmentSeconds,
            adjustedWorkSeconds: daySummary.adjustedWorkSeconds,
            adjustedRelaxSeconds: daySummary.adjustedRelaxSeconds,
            wasWorkClampedAtZero: daySummary.wasWorkClampedAtZero,
            wasRelaxClampedAtZero: daySummary.wasRelaxClampedAtZero,
            dailyAverageWorkMinutes: daySummary.adjustedWorkMinutes,
            dailyAverageRelaxMinutes: daySummary.adjustedRelaxMinutes,
            ratioDisplay: daySummary.ratioDisplay,
            unroundedRatio: daySummary.unroundedRatio,
            ratioExplanation: daySummary.ratioExplanation,
            seriesPoints: hourlyPoints,
            appSummaries: appItems,
            goalEvaluations: goalResults,
            baselineComparison: baselineComparison
        )
    }

    // MARK: - Day/Week Range Report (Trailing 30 Days & Custom Range)

    private static func buildDayRangeReport(
        preset: AnalyticsRangePreset,
        startDate: Date,
        endDate: Date,
        deduplicated: [UsageBucket],
        classifications: [String: AppClassification],
        adjustments: [ManualAdjustment],
        goals: [Goal],
        calendar: Calendar,
        now: Date
    ) -> PeriodReportSummary {
        let normStart = calendar.startOfDay(for: startDate)
        let normEnd = calendar.startOfDay(for: endDate)
        let endExclusive = calendar.date(byAdding: .day, value: 1, to: normEnd) ?? normEnd.addingTimeInterval(86400)
        let todayStart = calendar.startOfDay(for: now)

        var daySummaries: [DayBreakdownSummary] = []
        var cursor = normStart
        while cursor <= normEnd {
            let localKey = LocalCalendarDay(date: cursor, calendar: calendar)
            let summary = summarizeDay(
                localDay: localKey,
                deduplicatedBuckets: deduplicated,
                classifications: classifications,
                adjustments: adjustments,
                calendar: calendar,
                now: now
            )
            daySummaries.append(summary)
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor), next > cursor else { break }
            cursor = next
        }

        let dayCount = max(1, daySummaries.count)
        let includesPartialToday = daySummaries.contains(where: \.isPartialDaySoFar)
        let completedDayCount = daySummaries.filter { !$0.isPartialDaySoFar }.count

        let rawWorkSec = daySummaries.reduce(0) { $0 + $1.rawSourceWorkSeconds }
        let rawRelaxSec = daySummaries.reduce(0) { $0 + $1.rawSourceRelaxSeconds }
        let unclassifiedSec = daySummaries.reduce(0) { $0 + $1.unclassifiedSeconds }
        let excludedSec = daySummaries.reduce(0) { $0 + $1.excludedSeconds }
        let manualWorkSec = daySummaries.reduce(0) { $0 + $1.manualWorkAdjustmentSeconds }
        let manualRelaxSec = daySummaries.reduce(0) { $0 + $1.manualRelaxAdjustmentSeconds }
        let adjustedWorkSec = daySummaries.reduce(0) { $0 + $1.adjustedWorkSeconds }
        let adjustedRelaxSec = daySummaries.reduce(0) { $0 + $1.adjustedRelaxSeconds }
        let wasWorkClamped = daySummaries.contains(where: \.wasWorkClampedAtZero)
        let wasRelaxClamped = daySummaries.contains(where: \.wasRelaxClampedAtZero)

        let totalWorkMins = Int((Double(adjustedWorkSec) / 60.0).rounded())
        let totalRelaxMins = Int((Double(adjustedRelaxSec) / 60.0).rounded())
        let activeDayCount = countActiveDays(daySummaries)
        let avgWorkMins = Int((Double(totalWorkMins) / Double(activeDayCount)).rounded())
        let avgRelaxMins = Int((Double(totalRelaxMins) / Double(activeDayCount)).rounded())

        let ratioInfo = DurationFormatting.formatRatio(
            workSeconds: adjustedWorkSec,
            relaxSeconds: adjustedRelaxSec
        )

        // Granularity: daily for <= 45 days, weekly for > 45 days
        let granularity: AggregationGranularity = dayCount <= 45 ? .daily : .weekly
        let seriesPoints: [ChartSeriesPoint]

        let shortFormatter = DateFormatter()
        shortFormatter.calendar = calendar
        shortFormatter.timeZone = calendar.timeZone
        shortFormatter.dateFormat = "MMM d"

        let fullFormatter = DateFormatter()
        fullFormatter.calendar = calendar
        fullFormatter.timeZone = calendar.timeZone
        fullFormatter.dateFormat = "EEE, MMM d, yyyy"

        if granularity == .daily {
            seriesPoints = daySummaries.map { day in
                let dStart = day.localDay.startDate(in: calendar)
                let dEnd = calendar.date(byAdding: .day, value: 1, to: dStart) ?? dStart.addingTimeInterval(86400)
                return ChartSeriesPoint(
                    id: day.localDay.isoDateString,
                    label: shortFormatter.string(from: dStart),
                    detailedDateLabel: day.isPartialDaySoFar
                        ? "\(fullFormatter.string(from: dStart)) (So far)"
                        : fullFormatter.string(from: dStart),
                    intervalStart: dStart,
                    intervalEnd: dEnd,
                    workMinutes: day.adjustedWorkMinutes,
                    relaxMinutes: day.adjustedRelaxMinutes,
                    unclassifiedMinutes: day.unclassifiedMinutes,
                    rawWorkSeconds: day.rawSourceWorkSeconds,
                    rawRelaxSeconds: day.rawSourceRelaxSeconds,
                    manualWorkAdjustmentSeconds: day.manualWorkAdjustmentSeconds,
                    manualRelaxAdjustmentSeconds: day.manualRelaxAdjustmentSeconds,
                    isPartialInterval: day.isPartialDaySoFar
                )
            }
        } else {
            // Group into 7-day chunks
            var chunks: [ChartSeriesPoint] = []
            var idx = 0
            while idx < daySummaries.count {
                let endIdx = min(idx + 7, daySummaries.count)
                let slice = Array(daySummaries[idx..<endIdx])
                if let first = slice.first, let last = slice.last {
                    let cStart = first.localDay.startDate(in: calendar)
                    let lastStart = last.localDay.startDate(in: calendar)
                    let cEnd = calendar.date(byAdding: .day, value: 1, to: lastStart) ?? lastStart.addingTimeInterval(86400)
                    let wMins = slice.reduce(0) { $0 + $1.adjustedWorkMinutes }
                    let rMins = slice.reduce(0) { $0 + $1.adjustedRelaxMinutes }
                    let uMins = slice.reduce(0) { $0 + $1.unclassifiedMinutes }
                    let rawWSec = slice.reduce(0) { $0 + $1.rawSourceWorkSeconds }
                    let rawRSec = slice.reduce(0) { $0 + $1.rawSourceRelaxSeconds }
                    let manWSec = slice.reduce(0) { $0 + $1.manualWorkAdjustmentSeconds }
                    let manRSec = slice.reduce(0) { $0 + $1.manualRelaxAdjustmentSeconds }
                    let partial = slice.contains(where: \.isPartialDaySoFar)
                    chunks.append(
                        ChartSeriesPoint(
                            id: "week-\(first.localDay.isoDateString)",
                            label: shortFormatter.string(from: cStart),
                            detailedDateLabel: "\(shortFormatter.string(from: cStart)) – \(shortFormatter.string(from: lastStart))",
                            intervalStart: cStart,
                            intervalEnd: cEnd,
                            workMinutes: wMins,
                            relaxMinutes: rMins,
                            unclassifiedMinutes: uMins,
                            rawWorkSeconds: rawWSec,
                            rawRelaxSeconds: rawRSec,
                            manualWorkAdjustmentSeconds: manWSec,
                            manualRelaxAdjustmentSeconds: manRSec,
                            isPartialInterval: partial
                        )
                    )
                }
                idx = endIdx
            }
            seriesPoints = chunks
        }

        // Previous equivalent period comparison
        let prevEnd = calendar.date(byAdding: .day, value: -1, to: normStart) ?? normStart
        let prevStart = calendar.date(byAdding: .day, value: -dayCount, to: normStart) ?? normStart
        var prevWorkSec = 0
        var prevRelaxSec = 0
        var prevActiveDays = 0
        var pCursor = prevStart
        while pCursor <= prevEnd {
            let pKey = LocalCalendarDay(date: pCursor, calendar: calendar)
            let pDay = summarizeDay(
                localDay: pKey,
                deduplicatedBuckets: deduplicated,
                classifications: classifications,
                adjustments: adjustments,
                calendar: calendar,
                now: now
            )
            if pDay.adjustedWorkSeconds > 0 || pDay.adjustedRelaxSeconds > 0 {
                prevActiveDays += 1
            }
            prevWorkSec += pDay.adjustedWorkSeconds
            prevRelaxSec += pDay.adjustedRelaxSeconds
            guard let next = calendar.date(byAdding: .day, value: 1, to: pCursor), next > pCursor else { break }
            pCursor = next
        }

        let prevWorkMins: Int? = prevActiveDays > 0 ? Int((Double(prevWorkSec) / 60.0).rounded()) : nil
        let prevRelaxMins: Int? = prevActiveDays > 0 ? Int((Double(prevRelaxSec) / 60.0).rounded()) : nil
        let baselineName = preset == .trailing30Days ? "preceding 30 days" : "previous \(dayCount)-day period"

        let baselineComparison = buildBaselineComparison(
            currentWorkMinutes: totalWorkMins,
            currentRelaxMinutes: totalRelaxMins,
            baselineWorkMinutes: prevWorkMins,
            baselineRelaxMinutes: prevRelaxMins,
            baselineName: baselineName
        )

        let activeGoals = goals.filter(\.isActive)
        let goalResults = activeGoals.map { goal in
            evaluateGoal(
                goal,
                workMinutes: avgWorkMins,
                relaxMinutes: avgRelaxMins,
                unroundedRatio: ratioInfo.numeric,
                daySummaries: daySummaries
            )
        }

        let appItems = summarizeAppsInInterval(
            start: normStart,
            end: endExclusive,
            deduplicated: deduplicated,
            classifications: classifications
        )

        let inclusiveLabel = "\(shortFormatter.string(from: normStart)) – \(shortFormatter.string(from: normEnd)) (Inclusive, \(dayCount) \(dayCount == 1 ? "day" : "days"))"
        let partialNote: String? = (normEnd == todayStart && includesPartialToday)
            ? "Includes partial data for today (\(completedDayCount) complete \(completedDayCount == 1 ? "day" : "days") + today so far)."
            : nil

        return PeriodReportSummary(
            rangePreset: preset,
            granularity: granularity,
            startDate: normStart,
            endDate: endExclusive,
            inclusiveDateRangeLabel: inclusiveLabel,
            calendarDayCount: dayCount,
            completedDayCount: completedDayCount,
            includesPartialToday: includesPartialToday,
            partialDataNote: partialNote,
            rawSourceWorkSeconds: rawWorkSec,
            rawSourceRelaxSeconds: rawRelaxSec,
            unclassifiedSeconds: unclassifiedSec,
            excludedSeconds: excludedSec,
            manualWorkAdjustmentSeconds: manualWorkSec,
            manualRelaxAdjustmentSeconds: manualRelaxSec,
            adjustedWorkSeconds: adjustedWorkSec,
            adjustedRelaxSeconds: adjustedRelaxSec,
            wasWorkClampedAtZero: wasWorkClamped,
            wasRelaxClampedAtZero: wasRelaxClamped,
            dailyAverageWorkMinutes: avgWorkMins,
            dailyAverageRelaxMinutes: avgRelaxMins,
            ratioDisplay: ratioInfo.display,
            unroundedRatio: ratioInfo.numeric,
            ratioExplanation: ratioInfo.explanation,
            seriesPoints: seriesPoints,
            appSummaries: appItems,
            goalEvaluations: goalResults,
            baselineComparison: baselineComparison
        )
    }

    // MARK: - 1 Year (Monthly Aggregates) Report

    private static func buildOneYearMonthlyReport(
        todayStart: Date,
        deduplicated: [UsageBucket],
        classifications: [String: AppClassification],
        adjustments: [ManualAdjustment],
        goals: [Goal],
        calendar: Calendar,
        now: Date
    ) -> PeriodReportSummary {
        let currentMonthComponents = calendar.dateComponents([.year, .month], from: todayStart)
        let currentMonthStart = calendar.date(from: currentMonthComponents) ?? todayStart
        let startMonth = calendar.date(byAdding: .month, value: -11, to: currentMonthStart) ?? currentMonthStart
        let endExclusive = calendar.date(byAdding: .day, value: 1, to: todayStart) ?? todayStart.addingTimeInterval(86400)

        let monthLabelFormatter = DateFormatter()
        monthLabelFormatter.calendar = calendar
        monthLabelFormatter.timeZone = calendar.timeZone
        monthLabelFormatter.dateFormat = "MMM"

        let monthDetailFormatter = DateFormatter()
        monthDetailFormatter.calendar = calendar
        monthDetailFormatter.timeZone = calendar.timeZone
        monthDetailFormatter.dateFormat = "MMMM yyyy"

        var monthlyPoints: [ChartSeriesPoint] = []
        var allDaySummaries: [DayBreakdownSummary] = []

        for mOffset in 0..<12 {
            guard let mStart = calendar.date(byAdding: .month, value: mOffset, to: startMonth),
                  let nextMStart = calendar.date(byAdding: .month, value: 1, to: mStart) else {
                continue
            }
            let effectiveEnd = min(nextMStart, endExclusive)
            var mDaySummaries: [DayBreakdownSummary] = []
            var dCursor = mStart
            while dCursor < effectiveEnd {
                let dKey = LocalCalendarDay(date: dCursor, calendar: calendar)
                let s = summarizeDay(
                    localDay: dKey,
                    deduplicatedBuckets: deduplicated,
                    classifications: classifications,
                    adjustments: adjustments,
                    calendar: calendar,
                    now: now
                )
                mDaySummaries.append(s)
                allDaySummaries.append(s)
                guard let nextD = calendar.date(byAdding: .day, value: 1, to: dCursor), nextD > dCursor else { break }
                dCursor = nextD
            }

            let mWorkMins = mDaySummaries.reduce(0) { $0 + $1.adjustedWorkMinutes }
            let mRelaxMins = mDaySummaries.reduce(0) { $0 + $1.adjustedRelaxMinutes }
            let mUnclassMins = mDaySummaries.reduce(0) { $0 + $1.unclassifiedMinutes }
            let mRawWorkSec = mDaySummaries.reduce(0) { $0 + $1.rawSourceWorkSeconds }
            let mRawRelaxSec = mDaySummaries.reduce(0) { $0 + $1.rawSourceRelaxSeconds }
            let mManWorkSec = mDaySummaries.reduce(0) { $0 + $1.manualWorkAdjustmentSeconds }
            let mManRelaxSec = mDaySummaries.reduce(0) { $0 + $1.manualRelaxAdjustmentSeconds }
            let isCurrentMonth = (mOffset == 11)

            monthlyPoints.append(
                ChartSeriesPoint(
                    id: "month-\(mOffset)-\(Int(mStart.timeIntervalSince1970))",
                    label: monthLabelFormatter.string(from: mStart),
                    detailedDateLabel: isCurrentMonth
                        ? "\(monthDetailFormatter.string(from: mStart)) (Month to date)"
                        : monthDetailFormatter.string(from: mStart),
                    intervalStart: mStart,
                    intervalEnd: effectiveEnd,
                    workMinutes: mWorkMins,
                    relaxMinutes: mRelaxMins,
                    unclassifiedMinutes: mUnclassMins,
                    rawWorkSeconds: mRawWorkSec,
                    rawRelaxSeconds: mRawRelaxSec,
                    manualWorkAdjustmentSeconds: mManWorkSec,
                    manualRelaxAdjustmentSeconds: mManRelaxSec,
                    isPartialInterval: isCurrentMonth
                )
            )
        }

        let dayCount = max(1, allDaySummaries.count)
        let completedDays = allDaySummaries.filter { !$0.isPartialDaySoFar }.count
        let rawWorkSec = allDaySummaries.reduce(0) { $0 + $1.rawSourceWorkSeconds }
        let rawRelaxSec = allDaySummaries.reduce(0) { $0 + $1.rawSourceRelaxSeconds }
        let unclassifiedSec = allDaySummaries.reduce(0) { $0 + $1.unclassifiedSeconds }
        let excludedSec = allDaySummaries.reduce(0) { $0 + $1.excludedSeconds }
        let manualWorkSec = allDaySummaries.reduce(0) { $0 + $1.manualWorkAdjustmentSeconds }
        let manualRelaxSec = allDaySummaries.reduce(0) { $0 + $1.manualRelaxAdjustmentSeconds }
        let adjustedWorkSec = allDaySummaries.reduce(0) { $0 + $1.adjustedWorkSeconds }
        let adjustedRelaxSec = allDaySummaries.reduce(0) { $0 + $1.adjustedRelaxSeconds }
        let wasWorkClamped = allDaySummaries.contains(where: \.wasWorkClampedAtZero)
        let wasRelaxClamped = allDaySummaries.contains(where: \.wasRelaxClampedAtZero)

        let totalWorkMins = Int((Double(adjustedWorkSec) / 60.0).rounded())
        let totalRelaxMins = Int((Double(adjustedRelaxSec) / 60.0).rounded())
        let activeDayCount = countActiveDays(allDaySummaries)
        let avgWorkMins = Int((Double(totalWorkMins) / Double(activeDayCount)).rounded())
        let avgRelaxMins = Int((Double(totalRelaxMins) / Double(activeDayCount)).rounded())

        let ratioInfo = DurationFormatting.formatRatio(
            workSeconds: adjustedWorkSec,
            relaxSeconds: adjustedRelaxSec
        )

        // Requirement: "1 year: Monthly aggregates; avoid implying unavailable daily precision; compare to previous year only when complete."
        let priorYearStart = calendar.date(byAdding: .year, value: -1, to: startMonth) ?? startMonth
        let earliestBucketDate = deduplicated.first?.intervalStart ?? now
        let hasCompletePriorYear = earliestBucketDate <= priorYearStart

        let baselineComparison: BaselineComparisonSummary
        if hasCompletePriorYear {
            var priorWorkSec = 0
            var priorRelaxSec = 0
            var pCursor = priorYearStart
            while pCursor < startMonth {
                let pKey = LocalCalendarDay(date: pCursor, calendar: calendar)
                let pDay = summarizeDay(
                    localDay: pKey,
                    deduplicatedBuckets: deduplicated,
                    classifications: classifications,
                    adjustments: adjustments,
                    calendar: calendar,
                    now: now
                )
                priorWorkSec += pDay.adjustedWorkSeconds
                priorRelaxSec += pDay.adjustedRelaxSeconds
                guard let next = calendar.date(byAdding: .day, value: 1, to: pCursor), next > pCursor else { break }
                pCursor = next
            }
            baselineComparison = buildBaselineComparison(
                currentWorkMinutes: totalWorkMins,
                currentRelaxMinutes: totalRelaxMins,
                baselineWorkMinutes: Int((Double(priorWorkSec) / 60.0).rounded()),
                baselineRelaxMinutes: Int((Double(priorRelaxSec) / 60.0).rounded()),
                baselineName: "previous 12-month period"
            )
        } else {
            baselineComparison = BaselineComparisonSummary(
                baselineName: "previous 12-month period",
                isBaselineAvailable: false,
                workDeltaMinutes: totalWorkMins,
                workPercentChange: nil,
                relaxDeltaMinutes: totalRelaxMins,
                relaxPercentChange: nil,
                workComparisonSentence: "Prior-year comparison requires a complete 12-month baseline.",
                relaxComparisonSentence: "Prior-year comparison requires a complete 12-month baseline.",
                combinedSummarySentence: "Monthly aggregates shown for the past 12 months. Prior-year comparison will appear once a full prior year of history is complete."
            )
        }

        let activeGoals = goals.filter(\.isActive)
        let goalResults = activeGoals.map { goal in
            evaluateGoal(
                goal,
                workMinutes: avgWorkMins,
                relaxMinutes: avgRelaxMins,
                unroundedRatio: ratioInfo.numeric,
                daySummaries: allDaySummaries
            )
        }

        let appItems = summarizeAppsInInterval(
            start: startMonth,
            end: endExclusive,
            deduplicated: deduplicated,
            classifications: classifications
        )

        let inclusiveLabel = "\(monthDetailFormatter.string(from: startMonth)) – \(monthDetailFormatter.string(from: todayStart)) (12 monthly aggregates)"

        return PeriodReportSummary(
            rangePreset: .oneYear,
            granularity: .monthly,
            startDate: startMonth,
            endDate: endExclusive,
            inclusiveDateRangeLabel: inclusiveLabel,
            calendarDayCount: dayCount,
            completedDayCount: completedDays,
            includesPartialToday: true,
            partialDataNote: "Aggregated by calendar month. Current month (\(monthLabelFormatter.string(from: todayStart))) reflects activity recorded month-to-date.",
            rawSourceWorkSeconds: rawWorkSec,
            rawSourceRelaxSeconds: rawRelaxSec,
            unclassifiedSeconds: unclassifiedSec,
            excludedSeconds: excludedSec,
            manualWorkAdjustmentSeconds: manualWorkSec,
            manualRelaxAdjustmentSeconds: manualRelaxSec,
            adjustedWorkSeconds: adjustedWorkSec,
            adjustedRelaxSeconds: adjustedRelaxSec,
            wasWorkClampedAtZero: wasWorkClamped,
            wasRelaxClampedAtZero: wasRelaxClamped,
            dailyAverageWorkMinutes: avgWorkMins,
            dailyAverageRelaxMinutes: avgRelaxMins,
            ratioDisplay: ratioInfo.display,
            unroundedRatio: ratioInfo.numeric,
            ratioExplanation: ratioInfo.explanation,
            seriesPoints: monthlyPoints,
            appSummaries: appItems,
            goalEvaluations: goalResults,
            baselineComparison: baselineComparison
        )
    }

    // MARK: - Per-App Breakdown Helper

    public static func summarizeAppsInInterval(
        start: Date,
        end: Date,
        deduplicated: [UsageBucket],
        classifications: [String: AppClassification]
    ) -> [AppUsageItemSummary] {
        var secondsByToken: [String: Int] = [:]
        for bucket in deduplicated {
            guard bucket.intervalEnd > start && bucket.intervalStart < end else { continue }
            let overlapStart = max(bucket.intervalStart, start)
            let overlapEnd = min(bucket.intervalEnd, end)
            if overlapEnd > overlapStart {
                let span = bucket.intervalEnd.timeIntervalSince(bucket.intervalStart)
                let fraction = span > 0 ? overlapEnd.timeIntervalSince(overlapStart) / span : 0
                let sec = Int((Double(bucket.sourceDurationSeconds) * fraction).rounded())
                secondsByToken[bucket.appTokenID, default: 0] += sec
            }
        }

        // Include all known classifications plus any unclassified token present in buckets
        let allTokenIDs = Set(classifications.keys).union(secondsByToken.keys)
        var items: [AppUsageItemSummary] = []

        let legacyTokens: Set<String> = [
            "token.app.code_editor", "token.app.task_tracker", "token.app.design_studio",
            "token.app.documents", "token.app.team_chat", "token.app.passwords",
            "token.app.podcasts", "token.app.streaming", "token.app.social",
            "token.app.browser", "token.app.games", "token.app.photos", "token.app.maps"
        ]
        let legacyNames: Set<String> = [
            "Audio & Podcasts", "Audio and Podcast", "Browser & Reading", "Browsing and Reading",
            "Code & Terminal", "Phone and Terminal", "Design Studio", "Documents & Notes", "Document Notes",
            "Maps & Navigation", "Maps and Navigation", "Photo & Stories", "Photo and Stories",
            "Project Planner", "Security & Passwords", "Security and Passwords", "Social Feed",
            "Strategy & Games", "Strategy and Games", "Team Chat", "Video Streaming", "Team Chat and Video Streaming"
        ]

        for tokenID in allTokenIDs {
            if legacyTokens.contains(tokenID) || (tokenID.hasPrefix("token.app.") && !tokenID.contains("token.app.xyz")) {
                continue
            }
            let secs = secondsByToken[tokenID] ?? 0
            if let cls = classifications[tokenID] {
                if legacyNames.contains(cls.displayName) {
                    continue
                }
                items.append(
                    AppUsageItemSummary(
                        stableTokenID: tokenID,
                        displayName: cls.displayName,
                        categoryName: cls.categoryName,
                        symbolName: cls.symbolName,
                        classification: cls.classification,
                        durationSeconds: secs,
                        deviceName: cls.deviceName,
                        deviceIcon: cls.deviceIcon
                    )
                )
            } else {
                items.append(
                    AppUsageItemSummary(
                        stableTokenID: tokenID,
                        displayName: "Unclassified App (\(tokenID.suffix(6)))",
                        categoryName: "Uncategorized",
                        symbolName: "questionmark.app.dashed",
                        classification: .unclassified,
                        durationSeconds: secs
                    )
                )
            }
        }

        return items.sorted { lhs, rhs in
            if lhs.durationSeconds != rhs.durationSeconds {
                return lhs.durationSeconds > rhs.durationSeconds
            }
            return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
        }
    }
}
