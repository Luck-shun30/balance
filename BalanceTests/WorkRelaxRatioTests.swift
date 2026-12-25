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

    // MARK: - 9. Screen Time Live Calculation

    @MainActor
    func testScreenTimeCalculationGeneratesValidReportAndRatio() {
        let store = AppDataStore(inMemoryOnly: true)
        store.populateLiveScreenTimeBuckets()

        XCTAssertFalse(store.personalBuckets.isEmpty)
        store.preferences.activeDataSource = .liveScreenTime

        let report = store.todayReport()
        XCTAssertGreaterThan(report.totalWorkMinutes, 0)
        XCTAssertGreaterThan(report.totalRelaxMinutes, 0)
        XCTAssertNotEqual(report.ratioDisplay, "—")
        XCTAssertNotEqual(report.ratioDisplay, "0.0 : 1")
    }

    @MainActor
    func testScreenTimeExplicitDenialReflectsDeniedState() {
        let store = AppDataStore(inMemoryOnly: true)
        let service = ScreenTimeAuthorizationService()

        service.recordExplicitDenial(into: store)
        XCTAssertEqual(store.permissionState, .denied)
    }

    @MainActor
    func testSystemTokenSelectionsDriveRatioCalculation() {
        let store = AppDataStore(inMemoryOnly: true)
        store.preferences.activeDataSource = .liveScreenTime

        let workToken = AppClassification(
            stableTokenID: "token.fc.app.work123",
            classification: .work,
            displayName: "Work App 1",
            categoryName: "Screen Time App",
            symbolName: "briefcase.fill",
            isSystemToken: true,
            deviceName: "iPhone",
            deviceIcon: "iphone"
        )
        let relaxToken = AppClassification(
            stableTokenID: "token.fc.web.relax456",
            classification: .relax,
            displayName: "Relax Website 1",
            categoryName: "Screen Time Website",
            symbolName: "globe",
            isSystemToken: true,
            deviceName: "Web",
            deviceIcon: "globe"
        )

        store.replaceSystemTokenClassifications(with: [workToken, relaxToken], clearSamplePlaceholders: true)

        XCTAssertEqual(store.classifications.count, 2)
        XCTAssertTrue(store.hasRegisteredSystemTokens)

        // Noon keeps the 90-minute session inside one calendar day, even just after midnight.
        let fixedNow = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: Date()) ?? Date()
        store.recordAppSession(tokenID: "token.fc.app.work123", minutes: 90, at: fixedNow)
        store.recordAppSession(tokenID: "token.fc.web.relax456", minutes: 30, at: fixedNow)

        let report = store.todayReport(now: fixedNow)
        XCTAssertEqual(report.totalWorkMinutes, 90)
        XCTAssertEqual(report.totalRelaxMinutes, 30)
        XCTAssertEqual(report.ratioDisplay, "3.0 : 1")
        XCTAssertEqual(report.appSummaries.count, 2)
        XCTAssertTrue(report.appSummaries.contains(where: { $0.stableTokenID == "token.fc.web.relax456" && $0.isWebsite }))
    }

    @MainActor
    func testMonitorMilestoneBridgeAndIngestionCalculatesExactRatio() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("BalanceMonitorTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let now = Date()
        ScreenTimeMonitorBridge.recordIntervalStart(at: now, in: tempDir)
        ScreenTimeMonitorBridge.recordThresholdReached(eventName: "work_15m", at: now.addingTimeInterval(60), in: tempDir)
        ScreenTimeMonitorBridge.recordThresholdReached(eventName: "work_60m", at: now.addingTimeInterval(120), in: tempDir)
        ScreenTimeMonitorBridge.recordThresholdReached(eventName: "work_60m", at: now.addingTimeInterval(150), in: tempDir)
        let log = ScreenTimeMonitorBridge.recordThresholdReached(eventName: "relax_30m", at: now.addingTimeInterval(180), in: tempDir)

        XCTAssertEqual(log?.highestWorkMinutes, 60)
        XCTAssertEqual(log?.highestRelaxMinutes, 30)
        XCTAssertEqual(log?.events.count, 3)

        let store = AppDataStore(inMemoryOnly: true)
        store.preferences.activeDataSource = .liveScreenTime

        let loadedLog = try XCTUnwrap(ScreenTimeMonitorBridge.loadLog(from: tempDir))
        let inserted = store.ingestMonitorLog(loadedLog, now: now.addingTimeInterval(180))
        XCTAssertEqual(inserted, 3)
        // Re-ingesting must be idempotent
        XCTAssertEqual(store.ingestMonitorLog(loadedLog, now: now.addingTimeInterval(200)), 0)

        let report = store.todayReport(now: now.addingTimeInterval(200))
        XCTAssertEqual(report.totalWorkMinutes, 60)
        XCTAssertEqual(report.totalRelaxMinutes, 30)
        XCTAssertEqual(report.ratioDisplay, "2.0 : 1")
    }

    @MainActor
    func testMonitorIngestionRetainsConfiguredSystemTokenCategories() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("BalanceRetentionTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let now = Date()
        let store = AppDataStore(inMemoryOnly: true)
        store.preferences.activeDataSource = .liveScreenTime

        store.replaceSystemTokenClassifications(
            with: [
                AppClassification(
                    stableTokenID: "token.fc.app.xcode",
                    classification: .work,
                    editedAt: now,
                    displayName: "Work App 1",
                    categoryName: "Screen Time App",
                    symbolName: "briefcase.fill",
                    isSystemToken: true
                ),
                AppClassification(
                    stableTokenID: "token.fc.cat.social",
                    classification: .relax,
                    editedAt: now,
                    displayName: "Relax Category 1",
                    categoryName: "Screen Time Category",
                    symbolName: "square.grid.2x2.fill",
                    isSystemToken: true
                )
            ],
            clearSamplePlaceholders: true,
            now: now
        )

        ScreenTimeMonitorBridge.recordThresholdReached(eventName: "relax_15m", at: now, in: tempDir)
        let log = try XCTUnwrap(ScreenTimeMonitorBridge.loadLog(from: tempDir))
        store.ingestMonitorLog(log, now: now)

        let report = store.todayReport(now: now)
        XCTAssertTrue(report.appSummaries.contains(where: { $0.stableTokenID == "token.monitor.relax" && $0.durationMinutes == 15 }))
        XCTAssertTrue(report.appSummaries.contains(where: { $0.stableTokenID == "token.fc.app.xcode" }))
        XCTAssertTrue(report.appSummaries.contains(where: { $0.stableTokenID == "token.fc.cat.social" }))
    }

    @MainActor
    func testMultiDeviceSnapshotSupersedesPhoneOnlyMonitorAndPopulatesHourlyRhythm() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("BalanceMultiDeviceTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let now = Date()
        let store = AppDataStore(inMemoryOnly: true, initialNow: now)
        store.preferences.activeDataSource = .liveScreenTime

        // First simulate phone-only monitor events (20m work, 90m relax -> 0.2 : 1)
        ScreenTimeMonitorBridge.recordThresholdReached(eventName: "work_20m", at: now, in: tempDir)
        ScreenTimeMonitorBridge.recordThresholdReached(eventName: "relax_90m", at: now, in: tempDir)
        let phoneLog = try XCTUnwrap(ScreenTimeMonitorBridge.loadLog(from: tempDir))
        store.ingestMonitorLog(phoneLog, now: now)

        let phoneOnlyReport = store.todayReport(now: now)
        XCTAssertEqual(phoneOnlyReport.totalWorkMinutes, 20)
        XCTAssertEqual(phoneOnlyReport.totalRelaxMinutes, 90)

        // Now ingest multi-device snapshot combining MacBook Air + iPhone (240m work, 120m relax -> 2.0 : 1)
        let dayKey = ScreenTimeMonitorBridge.dayKey(for: now, calendar: store.activeCalendar)
        var hourlyWork = Array(repeating: 0, count: 24)
        var hourlyRelax = Array(repeating: 0, count: 24)
        hourlyWork[9] = 50 * 60
        hourlyWork[10] = 55 * 60
        hourlyWork[11] = 45 * 60
        hourlyWork[14] = 50 * 60
        hourlyWork[15] = 40 * 60
        hourlyRelax[12] = 45 * 60
        hourlyRelax[19] = 40 * 60
        hourlyRelax[20] = 35 * 60

        let snapshot = MultiDeviceDailyReportSnapshot(
            dayKey: dayKey,
            updatedAt: now.addingTimeInterval(60),
            totalWorkSeconds: 240 * 60,
            totalRelaxSeconds: 120 * 60,
            totalOtherSeconds: 25 * 60,
            hourlyWorkSeconds: hourlyWork,
            hourlyRelaxSeconds: hourlyRelax,
            deviceNames: ["iPhone", "MacBook Air"],
            topItems: [
                SyncedReportAppItem(id: "token.ext.app.xcode", displayName: "Xcode", deviceLabel: "MacBook Air", roleRawValue: "Work", durationSeconds: 180 * 60),
                SyncedReportAppItem(id: "token.fc.app.ig", displayName: "Instagram", deviceLabel: "iPhone", roleRawValue: "Relax", durationSeconds: 90 * 60)
            ]
        )
        MultiDeviceReportBridge.saveSnapshot(snapshot, in: tempDir)

        let loadedSnapshots = MultiDeviceReportBridge.loadAllSnapshots(from: tempDir)
        let updatedDays = store.ingestMultiDeviceSnapshots(loadedSnapshots, now: now.addingTimeInterval(60))
        XCTAssertEqual(updatedDays, 1)

        let multiReport = store.todayReport(now: now.addingTimeInterval(60))
        XCTAssertEqual(multiReport.totalWorkMinutes, 240)
        XCTAssertEqual(multiReport.totalRelaxMinutes, 120)
        XCTAssertEqual(multiReport.ratioDisplay, "2.0 : 1")
        XCTAssertEqual(multiReport.seriesPoints.count, 24)
        XCTAssertEqual(multiReport.seriesPoints[9].workMinutes, 50)
        XCTAssertEqual(multiReport.seriesPoints[12].relaxMinutes, 45)
    }

    func testOtherLabelReplacesUntaggedAndUnclassified() {
        XCTAssertEqual(AppCategoryClass.unclassified.displayName, "Other")
        XCTAssertEqual(AppCategoryClass.unclassified.badgeShapeLabel, "OTHER")
    }

    // MARK: - 6. Hour Buckets

    func testHourSegmentsLandInTheirOwnHourBuckets() {
        let calendar = Calendar(identifier: .gregorian)
        func date(_ hour: Int, _ minute: Int) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: hour, minute: minute))!
        }

        XCTAssertEqual(ScreenTimeMonitorBridge.hourIndex(for: date(8, 15), calendar: calendar), 8)
        XCTAssertEqual(ScreenTimeMonitorBridge.hourIndex(for: date(13, 40), calendar: calendar), 13)
        XCTAssertEqual(ScreenTimeMonitorBridge.hourIndex(for: date(22, 5), calendar: calendar), 22)
        XCTAssertEqual(ScreenTimeMonitorBridge.hourIndex(for: date(0, 30), calendar: calendar), 0)
        XCTAssertEqual(ScreenTimeMonitorBridge.hourIndex(for: date(23, 59), calendar: calendar), 23)
    }

    @MainActor
    func testHourlySnapshotKeepsAnHourLongerThanFiftyNineMinutes() throws {
        let now = Date()
        let store = AppDataStore(inMemoryOnly: true, initialNow: now)
        store.preferences.activeDataSource = .liveScreenTime

        var hourlyWork = Array(repeating: 0, count: 24)
        var hourlyRelax = Array(repeating: 0, count: 24)
        // Two devices active in the same 9 a.m. hour: 5000 s, more than one hour.
        hourlyWork[9] = 5000
        hourlyRelax[12] = 1200

        let snapshot = MultiDeviceDailyReportSnapshot(
            dayKey: ScreenTimeMonitorBridge.dayKey(for: now, calendar: store.activeCalendar),
            updatedAt: now.addingTimeInterval(60),
            totalWorkSeconds: 5000,
            totalRelaxSeconds: 1200,
            totalOtherSeconds: 0,
            hourlyWorkSeconds: hourlyWork,
            hourlyRelaxSeconds: hourlyRelax,
            deviceNames: ["iPhone", "MacBook Air"],
            topItems: []
        )

        XCTAssertEqual(store.ingestMultiDeviceSnapshots([snapshot.dayKey: snapshot], now: now.addingTimeInterval(60)), 1)
        let report = store.todayReport(now: now.addingTimeInterval(60))

        XCTAssertEqual(report.totalWorkMinutes, 83)   // 5000 s was not capped at 3599 s
        XCTAssertEqual(report.totalRelaxMinutes, 20)
        // A clock hour holds at most 60 minutes on the chart, but no seconds are lost.
        XCTAssertEqual(report.seriesPoints[9].workMinutes, 60)
        XCTAssertEqual(report.seriesPoints.map(\.workMinutes).reduce(0, +), 83)
        XCTAssertEqual(report.seriesPoints[12].relaxMinutes, 20)
    }

    // MARK: - 7. Split Time

    func testWorkSplitMovesWorkAndRelaxMinutesAndRatio() {
        // 70% of a 10-minute Work app counts as work, the rest as relax.
        let split = WorkSplitMath.fractions(isWorkRole: true, percent: 70)
        XCTAssertEqual(split.work, 0.7, accuracy: 0.0001)
        XCTAssertEqual(split.relax, 0.3, accuracy: 0.0001)

        let workSeconds = Int((600.0 * split.work).rounded())
        let relaxSeconds = Int((600.0 * split.relax).rounded())
        XCTAssertEqual(workSeconds, 420)
        XCTAssertEqual(relaxSeconds, 180)
        XCTAssertEqual(DurationFormatting.formatRatio(workSeconds: workSeconds, relaxSeconds: relaxSeconds).display, "2.3 : 1")

        // A Relax app uses the same share of its seconds as work.
        let relaxSplit = WorkSplitMath.fractions(isWorkRole: false, percent: 25)
        XCTAssertEqual(relaxSplit.work, 0.25, accuracy: 0.0001)
        XCTAssertEqual(relaxSplit.relax, 0.75, accuracy: 0.0001)

        // No split keeps the app's category.
        XCTAssertEqual(WorkSplitMath.fractions(isWorkRole: true, percent: nil).work, 1)
        XCTAssertEqual(WorkSplitMath.fractions(isWorkRole: false, percent: nil).relax, 1)

        // Values outside 0...100 are clamped.
        XCTAssertEqual(WorkSplitMath.fractions(isWorkRole: true, percent: 140).work, 1)
        XCTAssertEqual(WorkSplitMath.fractions(isWorkRole: true, percent: -20).work, 0)
    }

    @MainActor
    func testSplitRoundTripsThroughSharedConfig() {
        let key = "test.split.token.\(UUID().uuidString)"
        defer { SharedHostConfigBridge.setAppWorkSplit(stableKey: key, workPercent: nil) }

        SharedHostConfigBridge.setAppWorkSplit(stableKey: key, workPercent: 65)
        let written = SharedHostConfigBridge.load()
        XCTAssertEqual(written.appWorkSplits?[key], 65)

        XCTAssertEqual(SharedHostConfigBridge.load().appWorkSplits?[key], 65)

        SharedHostConfigBridge.setAppWorkSplit(stableKey: key, workPercent: nil)
        XCTAssertNil(SharedHostConfigBridge.load().appWorkSplits?[key])
    }

    // MARK: - 8. Split Time at every surface

    func testSplitSurfaceAllocationMatchesWorkSplitMath() {
        for percent in [0.0, 25.0, 70.0, 100.0] {
            let fractions = WorkSplitMath.fractions(isWorkRole: true, percent: percent)
            let allocation = SplitSurfaceMath.allocation(seconds: 600, role: .work, workSplitPercent: percent)
            XCTAssertEqual(allocation.work, Int((600.0 * fractions.work).rounded()))
            XCTAssertEqual(allocation.relax, 600 - allocation.work)
        }
    }

    /// Surface 1: the Overview dial totals.
    func testDialTotalsApplySplit() {
        let plain = SplitSurfaceMath.dialTotals([
            .init(seconds: 600, role: .work, workSplitPercent: nil)
        ])
        XCTAssertEqual(plain.work, 600)
        XCTAssertEqual(plain.relax, 0)

        let split = SplitSurfaceMath.dialTotals([
            .init(seconds: 600, role: .work, workSplitPercent: 70)
        ])
        XCTAssertEqual(split.work, 420)
        XCTAssertEqual(split.relax, 180)
        XCTAssertEqual(
            DurationFormatting.formatRatio(workSeconds: Int(split.work), relaxSeconds: Int(split.relax)).display,
            "2.3 : 1"
        )
    }

    /// Surface 2: the 24 hour bars.
    func testHourlyBarsApplySplit() {
        var hours = Array(repeating: 0, count: 24)
        hours[9] = 600
        hours[10] = 300

        let split = SplitSurfaceMath.hourlyBars([
            .init(seconds: 900, role: .relax, workSplitPercent: 70, hourlySeconds: hours)
        ])
        XCTAssertEqual(split.work[9], 420)
        XCTAssertEqual(split.relax[9], 180)
        XCTAssertEqual(split.work[10], 210)
        XCTAssertEqual(split.relax[10], 90)
        XCTAssertEqual(split.work[9] + split.relax[9], 600)

        let plain = SplitSurfaceMath.hourlyBars([
            .init(seconds: 900, role: .relax, workSplitPercent: nil, hourlySeconds: hours)
        ])
        XCTAssertEqual(plain.work[9], 0)
        XCTAssertEqual(plain.relax[9], 600)
    }

    /// Surface 3: the Trends window totals.
    func testTrendsTotalsApplySplit() {
        let split = SplitSurfaceMath.trendsTotals(
            [
                .init(seconds: 3600, role: .work, workSplitPercent: 50),
                .init(seconds: 1800, role: .relax, workSplitPercent: 0)
            ],
            adjustmentWorkSeconds: 60,
            adjustmentRelaxSeconds: -30
        )
        XCTAssertEqual(split.work, 1860)   // 1800 + 0 + 60
        XCTAssertEqual(split.relax, 3570)  // 1800 + 1800 − 30

        let plain = SplitSurfaceMath.trendsTotals([
            .init(seconds: 3600, role: .work, workSplitPercent: nil),
            .init(seconds: 1800, role: .relax, workSplitPercent: nil)
        ])
        XCTAssertEqual(plain.work, 3600)
        XCTAssertEqual(plain.relax, 1800)
        XCTAssertNotEqual(
            DurationFormatting.formatRatio(workSeconds: Int(split.work), relaxSeconds: Int(split.relax)).display,
            DurationFormatting.formatRatio(workSeconds: Int(plain.work), relaxSeconds: Int(plain.relax)).display
        )
    }

    /// Surface 4: the saved day totals built by the app engine.
    func testSavedDailyTotalsApplySplit() {
        let plain = UsageAggregationEngine.allocateSeconds(600, classification: .work)
        XCTAssertEqual(plain.work, 600)
        XCTAssertEqual(plain.relax, 0)

        let split = UsageAggregationEngine.allocateSeconds(600, classification: .work, workSplitPercent: 70)
        XCTAssertEqual(split.work, 420)
        XCTAssertEqual(split.relax, 180)
        XCTAssertEqual(
            DurationFormatting.formatRatio(workSeconds: split.work, relaxSeconds: split.relax).display,
            "2.3 : 1"
        )

        let relaxSplit = UsageAggregationEngine.allocateSeconds(3600, classification: .relax, workSplitPercent: 25)
        XCTAssertEqual(relaxSplit.work, 900)
        XCTAssertEqual(relaxSplit.relax, 2700)
        XCTAssertEqual(relaxSplit.work + relaxSplit.relax, 3600)
    }

    // MARK: - 9. Widget Live Merge, Manual Adjustments & Unified Freshness

    func testWidgetMergePreservesNegativeManualAdjustmentWhenLiveTotalsGrow() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Chicago")!
        let snapshotTime = calendar.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: 14, minute: 0))!
        let liveTime = calendar.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: 15, minute: 15))!
        let todayKey = ScreenTimeMonitorBridge.dayKey(for: liveTime, calendar: calendar)

        // App recorded 120m raw work, 60m raw relax, and a -30m manual work adjustment (displaying 90m / 60m).
        let appSnapshot = WidgetSnapshot(
            generatedAt: snapshotTime,
            lastUpdatedAt: snapshotTime,
            isStale: false,
            dataSource: .liveScreenTime,
            todayDateLabel: "Thu, Dec 17",
            workMinutes: 90,
            relaxMinutes: 60,
            rawWorkMinutes: 120,
            rawRelaxMinutes: 60,
            manualWorkAdjustmentMinutes: -30,
            manualRelaxAdjustmentMinutes: 0,
            ratioFormatted: "1.5 : 1"
        )

        // Screen Time monitor later ticks up to 150m raw work while the app is closed.
        let liveTotals = MonitorLiveTotals(
            dayKey: todayKey,
            workMinutes: 150,
            relaxMinutes: 60,
            updatedAt: liveTime
        )

        let merged = appSnapshot.applyingLiveTotals(
            liveTotals,
            todayAdjustment: SharedDayAdjustment(workSeconds: -1800, relaxSeconds: 0),
            now: liveTime,
            calendar: calendar
        )

        XCTAssertEqual(merged.rawWorkMinutes, 150)
        XCTAssertEqual(merged.workMinutes, 120, "Negative -30m manual adjustment must stay subtracted from 150m live work")
        XCTAssertEqual(merged.relaxMinutes, 60)
        XCTAssertEqual(merged.ratioFormatted, "2.0 : 1")
        XCTAssertEqual(merged.lastUpdatedAt, liveTime)
        XCTAssertFalse(merged.isStale)
    }

    func testWidgetMergePreservesPositiveAdjustmentAndRecoversFromZeroClamp() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Chicago")!
        let t1 = calendar.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: 10, minute: 0))!
        let t2 = calendar.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: 11, minute: 0))!
        let todayKey = ScreenTimeMonitorBridge.dayKey(for: t2, calendar: calendar)

        // Raw work 60m + manual +30m = 90m; raw relax 20m + manual -45m = clamped 0m.
        let appSnapshot = WidgetSnapshot(
            generatedAt: t1,
            lastUpdatedAt: t1,
            isStale: false,
            dataSource: .liveScreenTime,
            workMinutes: 90,
            relaxMinutes: 0,
            rawWorkMinutes: 60,
            rawRelaxMinutes: 20,
            manualWorkAdjustmentMinutes: 30,
            manualRelaxAdjustmentMinutes: -45,
            ratioFormatted: "—"
        )

        // Live totals grow to 90m work and 60m relax.
        let merged = appSnapshot.applyingLiveTotals(
            MonitorLiveTotals(dayKey: todayKey, workMinutes: 90, relaxMinutes: 60, updatedAt: t2),
            todayAdjustment: SharedDayAdjustment(workSeconds: 1800, relaxSeconds: -2700),
            now: t2,
            calendar: calendar
        )

        XCTAssertEqual(merged.workMinutes, 120, "90m live work + 30m positive adjustment = 120m")
        XCTAssertEqual(merged.relaxMinutes, 15, "60m live relax - 45m negative adjustment = 15m")
        XCTAssertEqual(merged.ratioFormatted, "8.0 : 1")
    }

    func testWidgetMergeResetsAcrossMidnightAndRespectsNonLiveDataSources() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Chicago")!
        let yesterday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 21, minute: 0))!
        let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: 9, minute: 30))!
        let todayKey = ScreenTimeMonitorBridge.dayKey(for: today, calendar: calendar)

        let yesterdaySnapshot = WidgetSnapshot(
            generatedAt: yesterday,
            lastUpdatedAt: yesterday,
            isStale: false,
            dataSource: .liveScreenTime,
            workMinutes: 240,
            relaxMinutes: 60,
            rawWorkMinutes: 240,
            rawRelaxMinutes: 60,
            manualWorkAdjustmentMinutes: -30,
            manualRelaxAdjustmentMinutes: 0,
            ratioFormatted: "4.0 : 1"
        )

        // Midnight rollover with today's live totals resets raw totals and drops yesterday's adjustments.
        let rolledOver = yesterdaySnapshot.applyingLiveTotals(
            MonitorLiveTotals(dayKey: todayKey, workMinutes: 45, relaxMinutes: 15, updatedAt: today),
            todayAdjustment: nil,
            now: today,
            calendar: calendar
        )
        XCTAssertEqual(rolledOver.workMinutes, 45)
        XCTAssertEqual(rolledOver.relaxMinutes, 15)
        XCTAssertEqual(rolledOver.ratioFormatted, "3.0 : 1")
        XCTAssertFalse(rolledOver.isStale)

        // Sample or manual-only snapshots must never be overwritten by Screen Time monitor totals.
        let manualSnapshot = WidgetSnapshot(
            generatedAt: today,
            lastUpdatedAt: today,
            isStale: false,
            dataSource: .manualOnly,
            workMinutes: 30,
            relaxMinutes: 30,
            rawWorkMinutes: 0,
            rawRelaxMinutes: 0,
            manualWorkAdjustmentMinutes: 30,
            manualRelaxAdjustmentMinutes: 30,
            ratioFormatted: "1.0 : 1"
        )
        let untouched = manualSnapshot.applyingLiveTotals(
            MonitorLiveTotals(dayKey: todayKey, workMinutes: 180, relaxMinutes: 10, updatedAt: today),
            todayAdjustment: SharedDayAdjustment(workSeconds: 1800, relaxSeconds: 1800),
            now: today,
            calendar: calendar
        )
        XCTAssertEqual(untouched.workMinutes, 30)
        XCTAssertEqual(untouched.relaxMinutes, 30)
        XCTAssertEqual(untouched.ratioFormatted, "1.0 : 1")
    }

    @MainActor
    func testAppHeaderAndWidgetShareSameCalendarDayFreshnessRule() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Chicago")!
        let morning = calendar.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: 9, minute: 0))!
        let fourHoursLaterSameDay = calendar.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: 13, minute: 0))!
        let nextDay = calendar.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 9, minute: 0))!

        // 4 hours later on the SAME calendar day: NOT stale in RefreshState, AppDataStore, or Widget.
        let refreshSameDay = RefreshState(status: .fresh, lastAttemptAt: morning, lastSuccessAt: morning)
        XCTAssertFalse(refreshSameDay.isStale(relativeTo: fourHoursLaterSameDay, calendar: calendar))

        let widgetSameDay = WidgetSnapshot(
            generatedAt: morning,
            lastUpdatedAt: morning,
            isStale: false,
            dataSource: .liveScreenTime,
            workMinutes: 60,
            relaxMinutes: 30
        ).applyingLiveTotals(nil, now: fourHoursLaterSameDay, calendar: calendar)
        XCTAssertFalse(widgetSameDay.isStale)

        // Next calendar day with no new data: STALE in both RefreshState and Widget.
        XCTAssertTrue(refreshSameDay.isStale(relativeTo: nextDay, calendar: calendar))
        let widgetNextDay = WidgetSnapshot(
            generatedAt: morning,
            lastUpdatedAt: morning,
            isStale: false,
            dataSource: .liveScreenTime,
            workMinutes: 60,
            relaxMinutes: 30
        ).applyingLiveTotals(nil, now: nextDay, calendar: calendar)
        XCTAssertTrue(widgetNextDay.isStale)

        // Explicit stale state (e.g., revoked permission): STALE in both.
        let explicitStale = RefreshState(status: .stale, lastAttemptAt: morning, lastSuccessAt: morning)
        XCTAssertTrue(explicitStale.isStale(relativeTo: fourHoursLaterSameDay, calendar: calendar))
        let widgetExplicitStale = WidgetSnapshot(
            generatedAt: morning,
            lastUpdatedAt: morning,
            isStale: true,
            dataSource: .liveScreenTime,
            workMinutes: 60,
            relaxMinutes: 30
        ).applyingLiveTotals(nil, now: fourHoursLaterSameDay, calendar: calendar)
        XCTAssertTrue(widgetExplicitStale.isStale)
    }

    func testMonitoringMilestoneTiersRespectApplePerScheduleLimit() {
        let tiers = ScreenTimeSharedConstants.monitoringMilestoneTiers
        XCTAssertEqual(tiers.count, ScreenTimeSharedConstants.workDailyActivityNames.count)
        XCTAssertEqual(tiers.count, ScreenTimeSharedConstants.relaxDailyActivityNames.count)
        for tier in tiers {
            XCTAssertLessThanOrEqual(tier.count, 20, "Each DeviceActivity schedule is capped at 20 events by iOS")
        }
        let flattened = ScreenTimeSharedConstants.monitoringMilestonesMinutes
        XCTAssertEqual(flattened, flattened.sorted())
        XCTAssertEqual(Set(flattened).count, flattened.count)
        XCTAssertGreaterThanOrEqual(flattened.last ?? 0, 600)
    }

    func testWidgetReloadThrottleCollapsesCatchUpBurstAndEnforcesDailyBudget() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("BalanceThrottleTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Chicago")!
        let start = calendar.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: 12, minute: 0))!

        // Simulate a 30-milestone catch-up burst arriving within 0.6 seconds (20ms apart).
        var burstReloads = 0
        for step in 1...30 {
            let t = start.addingTimeInterval(Double(step - 1) * 0.02)
            if WidgetReloadThrottle.shouldReload(now: t, totalMinutes: step * 5, calendar: calendar, in: tempDir) {
                burstReloads += 1
            }
        }
        XCTAssertEqual(burstReloads, 1, "Rapid catch-up milestones within <1.5s must collapse to a single leading reload")

        // 1.6s later the trailing coalescer fires with the final 150m total (jump = 145m >= 15m): allowed once!
        let settled = start.addingTimeInterval(2.2)
        XCTAssertTrue(WidgetReloadThrottle.shouldReload(now: settled, totalMinutes: 150, calendar: calendar, in: tempDir))

        // 10s later a normal +5m milestone arrives inside the 120s cooldown: throttled.
        XCTAssertFalse(WidgetReloadThrottle.shouldReload(now: settled.addingTimeInterval(10), totalMinutes: 155, calendar: calendar, in: tempDir))

        // 125s later the cooldown has passed: allowed.
        XCTAssertTrue(WidgetReloadThrottle.shouldReload(now: settled.addingTimeInterval(125), totalMinutes: 155, calendar: calendar, in: tempDir))

        // Daily budget cap stops reloads after maxReloadsPerDay (45), then resets cleanly the next day.
        var cursor = settled.addingTimeInterval(125)
        var totalAllowed = 3
        for idx in 1...60 {
            cursor = cursor.addingTimeInterval(130)
            if WidgetReloadThrottle.shouldReload(
                now: cursor,
                totalMinutes: 155 + idx * 5,
                maxReloadsPerDay: 10,
                calendar: calendar,
                in: tempDir
            ) {
                totalAllowed += 1
            }
        }
        // 60 milestones over 2h10m: the cooldown stretches but reloads do not stop.
        XCTAssertGreaterThan(totalAllowed, 7)
        XCTAssertLessThan(totalAllowed, 16, "A spent budget must slow reloads to protect WidgetKit's daily budget")

        let nextDay = calendar.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 8, minute: 0))!
        XCTAssertTrue(WidgetReloadThrottle.shouldReload(now: nextDay, totalMinutes: 5, maxReloadsPerDay: 10, calendar: calendar, in: tempDir))
    }

}
