import XCTest
@testable import Balance

final class WidgetLiveTrackingTests: XCTestCase {
    private var tempDir: URL!
    private var calendar = Calendar(identifier: .gregorian)

    override func setUpWithError() throws {
        calendar.timeZone = TimeZone(identifier: "America/Chicago")!
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("BalanceWidgetTracking-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempDir)
    }

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    func testMilestonesStayWithinFiveMinutesAndActivityLimit() {
        let all = ScreenTimeSharedConstants.monitoringMilestonesMinutes
        for (low, high) in zip(all, all.dropFirst()) where high <= 480 {
            XCTAssertLessThanOrEqual(high - low, 5)
        }
        XCTAssertTrue(ScreenTimeSharedConstants.splitMilestoneTiers.allSatisfy { $0.count <= 20 })
        let activities = ScreenTimeSharedConstants.workDailyActivityNames.count
            + ScreenTimeSharedConstants.relaxDailyActivityNames.count
            + ScreenTimeSharedConstants.splitDailyActivityNames.flatMap { $0 }.count
        XCTAssertLessThanOrEqual(activities, 20)
    }

    func testPlanAppliesOverridesAndSplitsLikeTheDial() {
        let plan = MonitorTokenPlan.make(
            work: ["token.fc.app.a", "token.fc.app.b", "token.fc.app.c", "token.fc.cat.k"],
            relax: ["token.fc.app.d"],
            excluded: ["token.fc.app.x"],
            roleOverrides: ["token.fc.app.a": "Relax", "token.fc.app.b": "Other", "token.fc.app.x": "Work"],
            workSplits: ["token.fc.app.c": 65, "token.fc.app.d": 100, "token.fc.cat.k": 40]
        )
        XCTAssertEqual(plan.work, ["token.fc.app.d", "token.fc.app.x", "token.fc.cat.k"])
        XCTAssertEqual(plan.relax, ["token.fc.app.a"])
        XCTAssertEqual(plan.splits, [65: ["token.fc.app.c"]])
    }

    func testExtraSplitPercentagesFoldIntoNearestGroup() {
        let plan = MonitorTokenPlan.make(
            work: ["a", "b", "c", "d", "e"], relax: [], excluded: [], roleOverrides: [:],
            workSplits: ["a": 20, "b": 20, "c": 80, "d": 80, "e": 70]
        )
        XCTAssertEqual(plan.splits, [20: ["a", "b"], 80: ["c", "d", "e"]])
    }

    func testSplitMilestonesAddToTotalsAndIngestionDeltas() throws {
        let now = date(10, 15)
        for name in ["work_10m", "split70_10m", "split70_20m", "split70_20m", "relax_5m"] {
            ScreenTimeMonitorBridge.recordThresholdReached(eventName: name, at: now, calendar: calendar, in: tempDir)
        }
        let log = try XCTUnwrap(ScreenTimeMonitorBridge.loadLog(from: tempDir))
        XCTAssertEqual(log.totalWorkMinutes, 24)
        XCTAssertEqual(log.totalRelaxMinutes, 11)
        XCTAssertEqual(log.events.filter { $0.kind == .work }.map(\.deltaMinutes).reduce(0, +), 24)
        XCTAssertEqual(log.events.filter { $0.kind == .relax }.map(\.deltaMinutes).reduce(0, +), 11)
        XCTAssertEqual(Set(log.events.map(\.id)).count, log.events.count)
        let live = ScreenTimeMonitorBridge.liveTotals(now: now, calendar: calendar, in: tempDir)
        XCTAssertEqual(live?.workMinutes, 24)
        XCTAssertEqual(live?.relaxMinutes, 11)
    }

    func testThresholdAheadOfTheClockIsRejected() {
        let early = date(10, 0, 30)
        XCTAssertFalse(ScreenTimeMonitorBridge.isPlausibleThreshold(eventName: "work_120m", at: early, calendar: calendar))
        XCTAssertFalse(ScreenTimeMonitorBridge.isPlausibleThreshold(eventName: "split50_60m", at: early, calendar: calendar))
        XCTAssertTrue(ScreenTimeMonitorBridge.isPlausibleThreshold(eventName: "relax_30m", at: early, calendar: calendar))
    }

    func testThrottleKeepsReloadingAfterBudgetIsSpent() {
        // 70 reloads, 1201s apart, all inside one day: more than the 60 budget.
        for step in 0..<70 {
            let now = date(10, 0).addingTimeInterval(Double(step) * 1201)
            XCTAssertTrue(WidgetReloadThrottle.shouldReload(now: now, totalMinutes: step, calendar: calendar, in: tempDir))
        }
    }

    func testNewDayStartsFromZeroInsteadOfYesterdaysTotals() {
        let merged = WidgetLiveMerge.merge(
            input: WidgetLiveMergeInput(
                rawWorkMinutes: 200, rawRelaxMinutes: 90,
                manualWorkAdjustmentMinutes: 15, manualRelaxAdjustmentMinutes: 0,
                lastUpdatedAt: date(10, 22), todayDateLabel: "Thu, Dec 10",
                explicitlyStale: false, allowsLiveScreenTimeOverlay: true
            ),
            liveTotals: nil,
            now: date(11, 0),
            calendar: calendar,
            rollsOverToNewDay: true
        )
        XCTAssertEqual(merged.workMinutes, 0)
        XCTAssertEqual(merged.relaxMinutes, 0)
        XCTAssertFalse(merged.isStale)
        XCTAssertNotEqual(merged.todayDateLabel, "Thu, Dec 10")
    }
}
