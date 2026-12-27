import XCTest
@testable import Balance

/// Batch delete, Undo restore and persistence for goals.
@MainActor
final class GoalDeletionTests: XCTestCase {

    private let work = Goal(type: .dailyWorkTarget, targetMinutes: 195, reminderHour: 7, reminderMinute: 15)
    private let relax = Goal(type: .dailyRelaxCeiling, targetMinutes: 75)
    private let ratio = Goal(type: .workToRelaxRatioRange, minRatio: 1.2, maxRatio: 2.7)
    private let paused = Goal(type: .dailyWorkTarget, targetMinutes: 60, pausedAt: Date(timeIntervalSince1970: 1_000))

    private var all: [Goal] { [work, relax, ratio, paused] }

    private func makeStore() -> AppDataStore {
        let store = AppDataStore(inMemoryOnly: true)
        store.goals = all
        return store
    }

    func testBatchDeleteRemovesOnlyListedGoalsInListOrder() {
        let store = makeStore()
        let removed = store.deleteGoals(ids: [paused.id, relax.id])
        XCTAssertEqual(store.goals, [work, ratio])
        XCTAssertEqual(removed.map(\.goal), [relax, paused])
        XCTAssertEqual(removed.map(\.index), [1, 3])
    }

    func testDeletingUnknownIDChangesNothing() {
        let store = makeStore()
        XCTAssertTrue(store.deleteGoals(ids: [UUID()]).isEmpty)
        XCTAssertEqual(store.goals, all)
    }

    func testUndoRestoresSameIDOrderAndValues() {
        let store = makeStore()
        let removed = store.deleteGoal(id: relax.id)
        store.restoreGoals(removed)
        XCTAssertEqual(store.goals, all)
    }

    func testRestoreOfSeveralGoalsKeepsOriginalOrder() {
        let store = makeStore()
        let removed = store.deleteGoals(ids: [work.id, ratio.id, paused.id])
        store.restoreGoals(removed.reversed())
        XCTAssertEqual(store.goals, all)
    }

    func testRestoringTwiceDoesNotDuplicate() {
        let store = makeStore()
        let removed = store.deleteGoal(id: ratio.id)
        store.restoreGoals(removed)
        store.restoreGoals(removed)
        XCTAssertEqual(store.goals, all)
    }

    func testRestoreKeepsOneActiveGoalPerType() {
        let store = makeStore()
        let removed = store.deleteGoal(id: work.id)
        let replacement = Goal(type: .dailyWorkTarget, targetMinutes: 240)
        store.upsertGoal(replacement)
        store.restoreGoals(removed)
        XCTAssertEqual(store.goals.first, work)
        XCTAssertEqual(store.goals.filter { $0.type == .dailyWorkTarget && $0.isActive }.map(\.id), [work.id])
    }

    /// Uses the real state file, and puts the previous contents back afterwards.
    func testDeleteAndRestoreSurviveReload() throws {
        let support = try XCTUnwrap(FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first)
        let file = support.appendingPathComponent("WorkRelaxRatio/state_v2.json")
        let original = try? Data(contentsOf: file)
        defer {
            if let original {
                try? original.write(to: file, options: .atomic)
            } else {
                try? FileManager.default.removeItem(at: file)
            }
        }

        // Whole-second dates so ISO 8601 storage round-trips exactly.
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let seeded = [
            Goal(type: .dailyWorkTarget, targetMinutes: 195, effectiveFrom: date, updatedAt: date),
            Goal(type: .dailyRelaxCeiling, targetMinutes: 75, effectiveFrom: date, updatedAt: date),
            Goal(type: .workToRelaxRatioRange, effectiveFrom: date, updatedAt: date)
        ]
        let store = AppDataStore()
        store.goals = seeded

        let removed = store.deleteGoals(ids: [seeded[0].id, seeded[2].id])
        XCTAssertEqual(AppDataStore().goals, [seeded[1]])

        store.restoreGoals(removed)
        XCTAssertEqual(AppDataStore().goals, seeded)
    }
}
