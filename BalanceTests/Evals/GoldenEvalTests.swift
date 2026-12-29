import XCTest
@testable import Balance

/// Runs `golden.json` through the real app code, with mock Screen Time in place of iOS.
///
/// Three things are compared with the hand-worked answer of every case: the app's
/// own report, the report extension's dial math, and the widget.
@MainActor
final class GoldenEvalTests: XCTestCase {

    func testDays() async throws {
        let set = try GoldenSet.load()
        var score = Scoreboard()
        for item in set.days {
            let wrong = await GoldenRunner(item).run()
            score.add(area: item.area, id: item.id, why: item.why, wrong: wrong)
        }
        score.report()
    }

    func testNames() throws {
        var score = Scoreboard()
        for item in try GoldenSet.load().names {
            let got = AppNameResolver.resolve(displayName: item.name, bundleIdentifier: item.bundleID)
            score.add(
                area: "app names", id: item.id, why: item.bundleID ?? item.name ?? "",
                wrong: got == item.expect ? [] : ["name: expected \(item.expect ?? "none"), got \(got ?? "none")"]
            )
        }
        score.report()
    }

    /// 200 random days, checked against a second, deliberately simple way of counting.
    func testRandomDaysAgreeWithASimpleCounter() {
        var random = SeededRandom(state: 20_260_310)
        let calendar = UsageAggregationEngine.makeCalendar(timeZone: TimeZone(identifier: "America/Chicago")!)
        let day = calendar.date(from: DateComponents(year: 2026, month: 3, day: 10))!
        let classes: [AppCategoryClass] = [.work, .relax, .unclassified, .excluded]

        for round in 0..<200 {
            // One flag per minute and app, so overlaps cannot count twice.
            var used = Array(repeating: Array(repeating: false, count: 1_440), count: classes.count)
            var buckets: [UsageBucket] = []
            for _ in 0..<Int.random(in: 1...30, using: &random) {
                let app = Int.random(in: 0..<classes.count, using: &random)
                let start = Int.random(in: 0..<1_380, using: &random)
                let length = Int.random(in: 1...60, using: &random)
                for minute in start..<(start + length) { used[app][minute] = true }
                buckets.append(UsageBucket(
                    intervalStart: day.addingTimeInterval(Double(start) * 60),
                    intervalEnd: day.addingTimeInterval(Double(start + length) * 60),
                    sourceDurationSeconds: length * 60,
                    appTokenID: "app\(app)",
                    sourceType: .deviceActivityApp
                ))
            }
            let report = UsageAggregationEngine.generateReport(
                preset: .today,
                buckets: buckets.shuffled(using: &random),
                classifications: Dictionary(uniqueKeysWithValues: classes.enumerated().map {
                    ("app\($0)", AppClassification(stableTokenID: "app\($0)", classification: $1, displayName: "App \($0)", categoryName: ""))
                }),
                adjustments: [],
                goals: [],
                calendar: calendar,
                now: day.addingTimeInterval(86_000)
            )
            let minutes = used.map { $0.filter { $0 }.count }
            XCTAssertEqual(
                [report.totalWorkMinutes, report.totalRelaxMinutes, report.totalUnclassifiedMinutes, report.totalExcludedMinutes],
                minutes, "random day \(round)"
            )
        }
    }
}

// MARK: - Dataset

struct GoldenSet: Decodable {
    struct Usage: Decodable {
        let app: String
        let from: String
        let to: String
    }

    struct Entry: Decodable {
        let day: String
        let `class`: AdjustableClass
        let minutes: Int
    }

    struct GoalSpec: Decodable {
        let type: GoalType
        let minutes: Int?
        let min: Double?
        let max: Double?
    }

    struct DeviceReport: Decodable {
        let day: String
        /// Minutes in each of the 24 hours, all devices together.
        let work: [Int]
        let relax: [Int]
    }

    struct Step: Decodable {
        let `do`: String
        let app: String?
        let apps: [String]?
        let to: AppCategoryClass?
        let percent: Double?
    }

    struct Expect: Decodable {
        let work: Int
        let relax: Int
        let other: Int?
        let ratio: String?
        let goal: GoalAdherenceStatus?
        let averageWork: Int?
        /// Day: [work, relax].
        let days: [String: [Int]]?
        let widget: Widget?
        let sampleData: Bool?
        let splits: Int?
        let manualEntries: Int?
    }

    /// Written in the dataset as [work, relax, "ratio"].
    struct Widget: Decodable {
        let work: Int
        let relax: Int
        let ratio: String

        init(from decoder: Decoder) throws {
            var list = try decoder.unkeyedContainer()
            work = try list.decode(Int.self)
            relax = try list.decode(Int.self)
            ratio = try list.decode(String.self)
        }
    }

    struct Day: Decodable {
        let id: String
        let area: String
        let why: String
        let now: String
        let timeZone: String?
        let range: AnalyticsRangePreset?
        let apps: [String: AppCategoryClass]?
        let splits: [String: Double]?
        let usage: [Usage]?
        let manual: [Entry]?
        let goals: [GoalSpec]?
        /// Mock iOS callbacks: [event name, time].
        let milestones: [[String]]?
        let deviceReport: DeviceReport?
        let deviceReportUpdate: DeviceReport?
        let steps: [Step]?
        let expect: Expect
    }

    struct Name: Decodable {
        let id: String
        let name: String?
        let bundleID: String?
        let expect: String?
    }

    let days: [Day]
    let names: [Name]

    static func load() throws -> GoldenSet {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("golden.json")
        let bundled = Bundle(for: GoldenEvalTests.self).url(forResource: "golden", withExtension: "json")
        return try JSONDecoder().decode(GoldenSet.self, from: Data(contentsOf: bundled ?? url))
    }
}

// MARK: - Mock Screen Time

/// Stands in for iOS. Delivers milestones the way the monitor extension receives them,
/// into a folder of its own, so no real Screen Time or permission is needed.
struct MockScreenTime {
    let folder: URL
    let calendar: Calendar

    init(calendar: Calendar) {
        self.calendar = calendar
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("moiety-eval-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    func reach(_ eventName: String, at date: Date) {
        guard ScreenTimeMonitorBridge.isPlausibleThreshold(eventName: eventName, at: date, calendar: calendar) else { return }
        ScreenTimeMonitorBridge.recordThresholdReached(eventName: eventName, at: date, calendar: calendar, in: folder)
    }

    func snapshot(_ report: GoldenSet.DeviceReport, at date: Date) -> [String: MultiDeviceDailyReportSnapshot] {
        [report.day: MultiDeviceDailyReportSnapshot(
            dayKey: report.day,
            updatedAt: date,
            totalWorkSeconds: report.work.reduce(0, +) * 60,
            totalRelaxSeconds: report.relax.reduce(0, +) * 60,
            totalOtherSeconds: 0,
            hourlyWorkSeconds: report.work.map { $0 * 60 },
            hourlyRelaxSeconds: report.relax.map { $0 * 60 },
            deviceNames: ["Mock iPhone", "Mock Mac"],
            topItems: []
        )]
    }

    func remove() { try? FileManager.default.removeItem(at: folder) }
}

// MARK: - Runner

@MainActor
struct GoldenRunner {
    let item: GoldenSet.Day
    private let calendar: Calendar

    init(_ item: GoldenSet.Day) {
        self.item = item
        calendar = UsageAggregationEngine.makeCalendar(
            timeZone: TimeZone(identifier: item.timeZone ?? "America/Chicago")!
        )
    }

    /// Returns one line per wrong answer. Empty means the case passed.
    func run() async -> [String] {
        let now = date(item.now)
        let screenTime = MockScreenTime(calendar: calendar)
        defer { screenTime.remove() }

        let store = AppDataStore(inMemoryOnly: true, initialNow: now)
        store.preferences.timeZoneIdentifier = calendar.timeZone.identifier
        store.preferences.activeDataSource = .liveScreenTime
        store.permissionState = .authorized
        store.classifications = (item.apps ?? [:]).map { name, cls in
            AppClassification(
                stableTokenID: name, classification: cls, displayName: name, categoryName: "",
                workSplitPercent: item.splits?[name]
            )
        }
        store.personalBuckets = (item.usage ?? []).map {
            let start = date($0.from), end = date($0.to)
            return UsageBucket(
                intervalStart: start, intervalEnd: end,
                sourceDurationSeconds: Int(end.timeIntervalSince(start)),
                appTokenID: $0.app, sourceType: .deviceActivityApp, lastObservedAt: now
            )
        }
        store.personalAdjustments = (item.manual ?? []).map {
            ManualAdjustment(localDate: localDay($0.day), classification: $0.class, signedDurationSeconds: $0.minutes * 60, reason: "")
        }
        store.goals = (item.goals ?? []).map {
            Goal(type: $0.type, targetMinutes: $0.minutes ?? 0, minRatio: $0.min ?? 0, maxRatio: $0.max ?? 0)
        }

        for milestone in item.milestones ?? [] {
            screenTime.reach(milestone[0], at: date(milestone[1]))
        }
        sync(store, screenTime, now)
        for report in [item.deviceReport, item.deviceReportUpdate].compactMap({ $0 }) {
            store.ingestMultiDeviceSnapshots(screenTime.snapshot(report, at: now), now: now)
        }
        for step in item.steps ?? [] {
            await perform(step, store, screenTime, now)
        }
        return check(store, screenTime, now)
    }

    private func sync(_ store: AppDataStore, _ screenTime: MockScreenTime, _ now: Date) {
        if let log = ScreenTimeMonitorBridge.loadLog(from: screenTime.folder) {
            store.ingestMonitorLog(log, now: now)
        }
    }

    private func perform(_ step: GoldenSet.Step, _ store: AppDataStore, _ screenTime: MockScreenTime, _ now: Date) async {
        switch step.do {
        case "class": store.setClassification(for: step.app!, to: step.to!, now: now)
        case "bulkClass": store.setBulkClassification(for: Set(step.apps!), to: step.to!, now: now)
        case "split": store.setAppWorkSplit(for: step.app!, workPercent: step.percent, now: now)
        case "refresh": await store.refreshActivityData(now: now)
        case "deleteEntry": store.deleteAdjustment(id: store.personalAdjustments[0].id, now: now)
        case "undo": store.undoLastAdjustmentChange(now: now)
        case "sync": sync(store, screenTime, now)
        case "reset": store.deleteAllLocalData(now: now, containerURL: screenTime.folder)
        default: XCTFail("\(item.id): unknown step \(step.do)")
        }
    }

    private func check(_ store: AppDataStore, _ screenTime: MockScreenTime, _ now: Date) -> [String] {
        var wrong: [String] = []
        func compare<T: Equatable>(_ what: String, _ expected: T?, _ got: T) {
            if let expected, expected != got { wrong.append("\(what): expected \(expected), got \(got)") }
        }
        let expect = item.expect
        let range = item.range ?? .today
        let report = store.report(for: range, now: now)

        compare("work", expect.work, report.totalWorkMinutes)
        compare("relax", expect.relax, report.totalRelaxMinutes)
        compare("other", expect.other, report.totalUnclassifiedMinutes)
        compare("ratio", expect.ratio, report.ratioDisplay)
        compare("average work", expect.averageWork, report.dailyAverageWorkMinutes)
        if let goal = report.goalEvaluations.first { compare("goal", expect.goal, goal.status) }

        if let days = expect.days {
            let month = store.report(for: .trailing30Days, now: now).seriesPoints
            for (day, minutes) in days {
                let point = month.first { $0.id == day }
                compare(day, minutes, [point?.workMinutes ?? -1, point?.relaxMinutes ?? -1])
            }
        }
        if range == .today {
            let dial = dialMinutes(store, now)
            compare("dial work", expect.work, dial.work)
            compare("dial relax", expect.relax, dial.relax)
        }
        if let widget = expect.widget {
            // The widget works from an old, empty snapshot plus what Screen Time recorded since.
            let adjustment = store.activeAdjustments.reduce(into: SharedDayAdjustment()) {
                if $1.classification == .work { $0.workSeconds += $1.signedDurationSeconds }
                else { $0.relaxSeconds += $1.signedDurationSeconds }
            }
            let merged = WidgetLiveMerge.merge(
                input: WidgetLiveMergeInput(
                    rawWorkMinutes: 0, rawRelaxMinutes: 0, manualWorkAdjustmentMinutes: 0, manualRelaxAdjustmentMinutes: 0,
                    lastUpdatedAt: calendar.date(byAdding: .day, value: -1, to: now), todayDateLabel: "",
                    explicitlyStale: false, allowsLiveScreenTimeOverlay: true
                ),
                liveTotals: ScreenTimeMonitorBridge.liveTotals(now: now, calendar: calendar, in: screenTime.folder),
                todayAdjustment: adjustment, now: now, calendar: calendar, rollsOverToNewDay: true
            )
            compare("widget work", widget.work, merged.workMinutes)
            compare("widget relax", widget.relax, merged.relaxMinutes)
            compare("widget ratio", widget.ratio, merged.ratioFormatted)
        }
        compare("sample data shown", expect.sampleData, store.activeBuckets.contains { $0.sourceType == .sampleSeed })
        compare("splits left", expect.splits, store.classifications.filter { $0.workSplitPercent != nil }.count)
        compare("manual entries left", expect.manualEntries, store.personalAdjustments.count)
        return wrong
    }

    /// The same day through the math that the live Overview dial uses in the report extension.
    private func dialMinutes(_ store: AppDataStore, _ now: Date) -> (work: Int, relax: Int) {
        let start = calendar.startOfDay(for: now)
        let end = calendar.date(byAdding: .day, value: 1, to: start)!
        let day = localDay(ScreenTimeMonitorBridge.dayKey(for: now, calendar: calendar))
        let entries = UsageAggregationEngine.summarizeAppsInInterval(
            start: start, end: end,
            deduplicated: UsageAggregationEngine.deduplicateBuckets(store.activeBuckets),
            classifications: store.classificationMap
        ).filter { $0.classification != .excluded }.map { app in
            SplitSurfaceMath.Entry(
                seconds: Double(app.durationSeconds),
                role: app.classification == .work ? .work : app.classification == .relax ? .relax : .unclassified,
                workSplitPercent: store.workSplitPercent(for: app.stableTokenID)
            )
        }
        func manual(_ cls: AdjustableClass) -> Double {
            Double(store.activeAdjustments.filter { $0.localDate == day && $0.classification == cls }
                .reduce(0) { $0 + $1.signedDurationSeconds })
        }
        let totals = SplitSurfaceMath.dialTotals(
            entries, adjustmentWorkSeconds: manual(.work), adjustmentRelaxSeconds: manual(.relax)
        )
        let day2 = DayTotals(workSeconds: totals.work, relaxSeconds: totals.relax)
        return (day2.workMinutes, day2.relaxMinutes)
    }

    private func date(_ text: String) -> Date {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm"
        guard let date = formatter.date(from: text) else {
            XCTFail("\(item.id): unreadable time \(text)")
            return .distantPast
        }
        return date
    }

    private func localDay(_ text: String) -> LocalCalendarDay {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        return LocalCalendarDay(year: parts[0], month: parts[1], day: parts[2])
    }
}

// MARK: - Score

struct Scoreboard {
    private var areas: [String: (passed: Int, total: Int)] = [:]

    mutating func add(area: String, id: String, why: String, wrong: [String]) {
        areas[area, default: (0, 0)].total += 1
        if wrong.isEmpty {
            areas[area]!.passed += 1
        } else {
            XCTFail("\(id): \(wrong.joined(separator: "; ")). Rule: \(why)")
        }
    }

    func report() {
        for (area, score) in areas.sorted(by: { $0.key < $1.key }) {
            print("EVAL \(area): \(score.passed)/\(score.total)")
        }
    }
}

/// SplitMix64, so every run uses the same random days.
struct SeededRandom: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
