import XCTest
import SwiftUI
@testable import Balance

final class WorkRelaxRatioTests: XCTestCase {

    // MARK: - 1. Zero-Denominator Ratios & Duration Formatting

    func testZeroDenominatorRatioReturnsEmDash() {
        // When relax is 0 and work is positive
        let resultWorkOnly = DurationFormatting.formatRatio(workSeconds: 3600, relaxSeconds: 0)
        XCTAssertEqual(resultWorkOnly.display, "—")
        XCTAssertNil(resultWorkOnly.numeric)
        XCTAssertTrue(resultWorkOnly.explanation.contains("No relax time recorded yet"))

        // When both are 0
        let resultZeroBoth = DurationFormatting.formatRatio(workSeconds: 0, relaxSeconds: 0)
        XCTAssertEqual(resultZeroBoth.display, "—")
        XCTAssertNil(resultZeroBoth.numeric)
        XCTAssertEqual(resultZeroBoth.explanation, "No activity yet.")
    }

    func testZeroWorkWithPositiveRelaxReturnsZeroRatio() {
        let result = DurationFormatting.formatRatio(workSeconds: 0, relaxSeconds: 1800)
        XCTAssertEqual(result.display, "0.0 : 1")
        XCTAssertEqual(result.numeric, 0.0)
    }

    func testStandardRatioFormatting() {
        // 144 minutes work, 60 minutes relax -> 2.4 : 1
        let result = DurationFormatting.formatRatio(workSeconds: 144 * 60, relaxSeconds: 60 * 60)
        XCTAssertEqual(result.display, "2.4 : 1")
        XCTAssertEqual(result.numeric, 2.4)

        // Sub 0.1 ratio
        let smallResult = DurationFormatting.formatRatio(workSeconds: 2 * 60, relaxSeconds: 60 * 60)
        XCTAssertEqual(smallResult.display, "< 0.1 : 1")
    }

    func testDurationFormattingDisplay() {
        XCTAssertEqual(DurationFormatting.shortHoursMinutes(minutes: 0), "0m")
        XCTAssertEqual(DurationFormatting.shortHoursMinutes(minutes: 45), "45m")
        XCTAssertEqual(DurationFormatting.shortHoursMinutes(minutes: 60), "1h")
        XCTAssertEqual(DurationFormatting.shortHoursMinutes(minutes: 144), "2h 24m")
        XCTAssertEqual(DurationFormatting.signedHoursMinutes(minutes: 15), "+15m")
        XCTAssertEqual(DurationFormatting.signedHoursMinutes(minutes: -6), "-6m")
        XCTAssertEqual(DurationFormatting.signedHoursMinutes(minutes: 0), "0m")
    }

    // MARK: - 2. Custom Date Range Validation

    func testCustomRangeValidationRejectsEndBeforeStart() {
        let calendar = Calendar(identifier: .gregorian)
        let now = Date()
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now)!

        XCTAssertThrowsError(
            try UsageAggregationEngine.validateCustomRange(startDate: now, endDate: yesterday, calendar: calendar)
        ) { error in
            guard let customError = error as? CustomRangeValidationError else {
                XCTFail("Expected CustomRangeValidationError but got \(error)")
                return
            }
            XCTAssertEqual(customError, .endDateBeforeStartDate)
        }
    }

    func testCustomRangeValidationCalculatesInclusiveDayCount() throws {
        let calendar = Calendar(identifier: .gregorian)
        let today = calendar.startOfDay(for: Date())
        let sixDaysAgo = calendar.date(byAdding: .day, value: -6, to: today)!

        let result = try UsageAggregationEngine.validateCustomRange(startDate: sixDaysAgo, endDate: today, calendar: calendar)
        // 6 days ago to today inclusive = 7 calendar days
        XCTAssertEqual(result.dayCount, 7)
        XCTAssertEqual(result.normalizedStart, sixDaysAgo)
        XCTAssertEqual(result.normalizedEnd, today)
    }

    // MARK: - 3. Daylight Saving Time (DST) Boundaries

    func testDaylightSavingSpringForwardTransition() {
        // America/New_York Spring Forward: March 8, 2026. Day has 23 hours (clock jumps from 2:00 AM to 3:00 AM).
        guard let tz = TimeZone(identifier: "America/New_York") else {
            XCTFail("TimeZone America/New_York not found")
            return
        }
        let cal = UsageAggregationEngine.makeCalendar(timeZone: tz)

        var comps = DateComponents(year: 2026, month: 3, day: 8, hour: 0, minute: 0, second: 0)
        comps.timeZone = tz
        guard let dstDayStart = cal.date(from: comps) else {
            XCTFail("Failed to create date for 2026-03-08 in America/New_York")
            return
        }
        guard let nextDayStart = cal.date(byAdding: .day, value: 1, to: dstDayStart) else {
            XCTFail("Failed to add day to DST start")
            return
        }

        // Verify the calendar adds 1 day cleanly across the 23-hour boundary
        let hoursInDay = (nextDayStart.timeIntervalSince(dstDayStart)) / 3600.0
        XCTAssertEqual(hoursInDay, 23.0, "Spring forward day in NY should have exactly 23 hours")

        // Test bucket spanning across midnight from March 7 into March 8
        let bucketStart = dstDayStart.addingTimeInterval(-3600) // 11:00 PM on March 7
        let bucketEnd = dstDayStart.addingTimeInterval(3600)    // 1:00 AM on March 8
        let bucket = UsageBucket(
            intervalStart: bucketStart,
            intervalEnd: bucketEnd,
            sourceDurationSeconds: 7200,
            appTokenID: "token.test.app",
            sourceType: .sampleSeed
        )

        let slices = UsageAggregationEngine.splitBucketByLocalDays(bucket, calendar: cal)
        XCTAssertEqual(slices.count, 2)
        XCTAssertEqual(slices[0].day.day, 7)
        XCTAssertEqual(slices[0].seconds, 3600)
        XCTAssertEqual(slices[1].day.day, 8)
        XCTAssertEqual(slices[1].seconds, 3600)
    }

    func testDaylightSavingFallBackTransition() {
        // America/New_York Fall Back: November 1, 2026. Day has 25 hours (clock falls back at 2:00 AM).
        guard let tz = TimeZone(identifier: "America/New_York") else {
            XCTFail("TimeZone America/New_York not found")
            return
        }
        let cal = UsageAggregationEngine.makeCalendar(timeZone: tz)

        var comps = DateComponents(year: 2026, month: 11, day: 1, hour: 0, minute: 0, second: 0)
        comps.timeZone = tz
        guard let dstFallDayStart = cal.date(from: comps) else {
            XCTFail("Failed to create date for 2026-11-01 in America/New_York")
            return
        }
        guard let nextDayStart = cal.date(byAdding: .day, value: 1, to: dstFallDayStart) else {
            XCTFail("Failed to add day to DST fall start")
            return
        }

        let hoursInDay = (nextDayStart.timeIntervalSince(dstFallDayStart)) / 3600.0
        XCTAssertEqual(hoursInDay, 25.0, "Fall back day in NY should have exactly 25 hours")

        // Bucket inside the 25-hour day stays cleanly in local day Nov 1
        let bucket = UsageBucket(
            intervalStart: dstFallDayStart.addingTimeInterval(3600),
            intervalEnd: dstFallDayStart.addingTimeInterval(7200),
            sourceDurationSeconds: 3600,
            appTokenID: "token.test.app",
            sourceType: .sampleSeed
        )
        let slices = UsageAggregationEngine.splitBucketByLocalDays(bucket, calendar: cal)
        XCTAssertEqual(slices.count, 1)
        XCTAssertEqual(slices[0].day.month, 11)
        XCTAssertEqual(slices[0].day.day, 1)
        XCTAssertEqual(slices[0].seconds, 3600)
    }

    // MARK: - 4. Overlap Deduplication & Source Precedence

    func testOverlapDeduplicationHigherPrecedenceWins() {
        let now = Date()
        let start = now
        let end = now.addingTimeInterval(1800)

        // Bucket A: low precedence sample seed
        let bucketSample = UsageBucket(
            intervalStart: start,
            intervalEnd: end,
            sourceDurationSeconds: 1800,
            appTokenID: "com.apple.mobilesafari",
            sourceType: .sampleSeed
        )
        // Bucket B: high precedence DeviceActivity app
        let bucketDevice = UsageBucket(
            intervalStart: start,
            intervalEnd: end,
            sourceDurationSeconds: 1800,
            appTokenID: "com.apple.mobilesafari",
            sourceType: .deviceActivityApp
        )

        let deduped = UsageAggregationEngine.deduplicateBuckets([bucketSample, bucketDevice])
        XCTAssertEqual(deduped.count, 1)
        XCTAssertEqual(deduped[0].sourceType, .deviceActivityApp)
        XCTAssertEqual(deduped[0].sourceDurationSeconds, 1800)
    }

    // MARK: - 5. Manual Adjustments & Clamping at Zero

    func testManualAdjustmentPositiveAndNegative() {
        let cal = Calendar(identifier: .gregorian)
        let now = Date()
        let todayKey = LocalCalendarDay(date: now, calendar: cal)
        let todayStart = cal.startOfDay(for: now)

        let bucket = UsageBucket(
            intervalStart: todayStart.addingTimeInterval(3600),
            intervalEnd: todayStart.addingTimeInterval(7200),
            sourceDurationSeconds: 3600, // 60 mins work
            appTokenID: "token.work.app",
            sourceType: .sampleSeed
        )
        let classification: [String: AppClassification] = [
            "token.work.app": AppClassification(
                stableTokenID: "token.work.app",
                classification: .work,
                displayName: "Work App",
                categoryName: "Focus"
            )
        ]

        // +15m manual adjustment
        let adjPositive = ManualAdjustment(
            localDate: todayKey,
            classification: .work,
            signedDurationSeconds: 15 * 60,
            reason: "Offline research"
        )

        let summaryPos = UsageAggregationEngine.summarizeDay(
            localDay: todayKey,
            deduplicatedBuckets: [bucket],
            classifications: classification,
            adjustments: [adjPositive],
            calendar: cal,
            now: now
        )
        XCTAssertEqual(summaryPos.rawSourceWorkMinutes, 60)
        XCTAssertEqual(summaryPos.manualWorkAdjustmentMinutes, 15)
        XCTAssertEqual(summaryPos.adjustedWorkMinutes, 75)
        XCTAssertFalse(summaryPos.wasWorkClampedAtZero)
    }

    func testNegativeManualAdjustmentClampingAtZeroPreservesSignedRecord() {
        let cal = Calendar(identifier: .gregorian)
        let now = Date()
        let todayKey = LocalCalendarDay(date: now, calendar: cal)
        let todayStart = cal.startOfDay(for: now)

        // Source = 20 mins work
        let bucket = UsageBucket(
            intervalStart: todayStart.addingTimeInterval(3600),
            intervalEnd: todayStart.addingTimeInterval(4800),
            sourceDurationSeconds: 1200, // 20m
            appTokenID: "token.work.app",
            sourceType: .sampleSeed
        )
        let classification: [String: AppClassification] = [
            "token.work.app": AppClassification(
                stableTokenID: "token.work.app",
                classification: .work,
                displayName: "Work App",
                categoryName: "Focus"
            )
        ]

        // Subtract 45 mins (exceeds source 20 mins)
        let adjNegative = ManualAdjustment(
            localDate: todayKey,
            classification: .work,
            signedDurationSeconds: -45 * 60,
            reason: "Accidentally left app open"
        )

        let summary = UsageAggregationEngine.summarizeDay(
            localDay: todayKey,
            deduplicatedBuckets: [bucket],
            classifications: classification,
            adjustments: [adjNegative],
            calendar: cal,
            now: now
        )

        // Clamped at 0 for display
        XCTAssertEqual(summary.adjustedWorkSeconds, 0)
        XCTAssertEqual(summary.adjustedWorkMinutes, 0)
        XCTAssertTrue(summary.wasWorkClampedAtZero)
        // Signed record preserved
        XCTAssertEqual(summary.manualWorkAdjustmentSeconds, -45 * 60)
        XCTAssertEqual(summary.rawSourceWorkMinutes, 20)
    }

    // MARK: - 6. App Classification Recomputation

    func testChangingClassificationRecomputesTotalsImmediately() {
        let cal = Calendar(identifier: .gregorian)
        let now = Date()
        let todayKey = LocalCalendarDay(date: now, calendar: cal)
        let todayStart = cal.startOfDay(for: now)

        let bucket = UsageBucket(
            intervalStart: todayStart.addingTimeInterval(3600),
            intervalEnd: todayStart.addingTimeInterval(7200),
            sourceDurationSeconds: 3600, // 60 mins
            appTokenID: "token.app.xyz",
            sourceType: .sampleSeed
        )

        // When classified as Unclassified
        var classes: [String: AppClassification] = [
            "token.app.xyz": AppClassification(
                stableTokenID: "token.app.xyz",
                classification: .unclassified,
                displayName: "XYZ",
                categoryName: "Other"
            )
        ]
        let s1 = UsageAggregationEngine.summarizeDay(
            localDay: todayKey,
            deduplicatedBuckets: [bucket],
            classifications: classes,
            adjustments: [],
            calendar: cal,
            now: now
        )
        XCTAssertEqual(s1.adjustedWorkMinutes, 0)
        XCTAssertEqual(s1.adjustedRelaxMinutes, 0)
        XCTAssertEqual(s1.unclassifiedMinutes, 60)

        // Change to Work
        classes["token.app.xyz"]?.classification = .work
        let s2 = UsageAggregationEngine.summarizeDay(
            localDay: todayKey,
            deduplicatedBuckets: [bucket],
            classifications: classes,
            adjustments: [],
            calendar: cal,
            now: now
        )
        XCTAssertEqual(s2.adjustedWorkMinutes, 60)
        XCTAssertEqual(s2.unclassifiedMinutes, 0)

        // Change to Relax
        classes["token.app.xyz"]?.classification = .relax
        let s3 = UsageAggregationEngine.summarizeDay(
            localDay: todayKey,
            deduplicatedBuckets: [bucket],
            classifications: classes,
            adjustments: [],
            calendar: cal,
            now: now
        )
        XCTAssertEqual(s3.adjustedRelaxMinutes, 60)
        XCTAssertEqual(s3.adjustedWorkMinutes, 0)

        // Excluded
        classes["token.app.xyz"]?.classification = .excluded
        let s4 = UsageAggregationEngine.summarizeDay(
            localDay: todayKey,
            deduplicatedBuckets: [bucket],
            classifications: classes,
            adjustments: [],
            calendar: cal,
            now: now
        )
        XCTAssertEqual(s4.adjustedWorkMinutes, 0)
        XCTAssertEqual(s4.adjustedRelaxMinutes, 0)
        XCTAssertEqual(s4.excludedMinutes, 60)
    }

    // MARK: - 7. Baseline Comparison Calculations

    func testBaselineComparisonNonzeroBaseline() {
        let comp = UsageAggregationEngine.buildBaselineComparison(
            currentWorkMinutes: 144,
            currentRelaxMinutes: 60,
            baselineWorkMinutes: 126,
            baselineRelaxMinutes: 60,
            baselineName: "30-day average"
        )
        XCTAssertTrue(comp.isBaselineAvailable)
        XCTAssertEqual(comp.workDeltaMinutes, 18)
        XCTAssertEqual(comp.relaxDeltaMinutes, 0)
        XCTAssertTrue(comp.workComparisonSentence.contains("Work time is up 18m"))
        XCTAssertTrue(comp.relaxComparisonSentence.contains("Relax time matches your 30-day average"))
    }

    func testBaselineComparisonZeroBaselineDoesNotDivideByZero() {
        let comp = UsageAggregationEngine.buildBaselineComparison(
            currentWorkMinutes: 60,
            currentRelaxMinutes: 30,
            baselineWorkMinutes: nil,
            baselineRelaxMinutes: nil,
            baselineName: "previous year"
        )
        XCTAssertFalse(comp.isBaselineAvailable)
        XCTAssertNil(comp.workPercentChange)
        XCTAssertNil(comp.relaxPercentChange)
    }

    // MARK: - 8. Goal Evaluation

    func testGoalEvaluationWorkTargetMetAndInProgress() {
        let targetGoal = Goal(type: .dailyWorkTarget, targetMinutes: 180)

        // In progress: 120m work with 180m target -> 60m remaining = 1h left
        let evalInProgress = UsageAggregationEngine.evaluateGoal(targetGoal, workMinutes: 120, relaxMinutes: 60, unroundedRatio: 2.0)
        XCTAssertEqual(evalInProgress.status, .inProgress)
        XCTAssertTrue(evalInProgress.detailCopy.contains("1h left to reach today’s work target"))

        // In progress with 42m remaining (matches Appendix A copy)
        let eval42 = UsageAggregationEngine.evaluateGoal(targetGoal, workMinutes: 138, relaxMinutes: 60, unroundedRatio: 2.3)
        XCTAssertTrue(eval42.detailCopy.contains("42m left to reach today’s work target"))

        // Met: 200m work
        let evalMet = UsageAggregationEngine.evaluateGoal(targetGoal, workMinutes: 200, relaxMinutes: 60, unroundedRatio: 3.3)
        XCTAssertEqual(evalMet.status, .met)
        XCTAssertTrue(evalMet.detailCopy.contains("above your 3h goal"))
    }

    func testGoalEvaluationRelaxCeilingExceeded() {
        let ceilingGoal = Goal(type: .dailyRelaxCeiling, targetMinutes: 90)

        // Exceeded: 108m relax
        let evalExceeded = UsageAggregationEngine.evaluateGoal(ceilingGoal, workMinutes: 120, relaxMinutes: 108, unroundedRatio: 1.1)
        XCTAssertEqual(evalExceeded.status, .exceededLimit)
        XCTAssertTrue(evalExceeded.status.isAlertState)
        XCTAssertTrue(evalExceeded.detailCopy.contains("18m over your relax limit"))

        // Under limit: 60m relax
        let evalUnder = UsageAggregationEngine.evaluateGoal(ceilingGoal, workMinutes: 120, relaxMinutes: 60, unroundedRatio: 2.0)
        XCTAssertEqual(evalUnder.status, .met)
        XCTAssertTrue(evalUnder.detailCopy.contains("30m remaining under your 1h 30m relax ceiling"))
    }
}
