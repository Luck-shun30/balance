import XCTest
@testable import Balance

/// Fixes from the release walkthrough that the golden dataset cannot express.
@MainActor
final class ReleaseReadinessTests: XCTestCase {
    private let chicago = TimeZone(identifier: "America/Chicago")!
    private let tokyo = TimeZone(identifier: "Asia/Tokyo")!
    /// 10 March 2026, 22:00 in Chicago, already 11 March in Tokyo.
    private let evening = ISO8601DateFormatter().date(from: "2026-03-11T03:00:00Z")!

    func testDaysFollowTheDeviceTimeZone() {
        let store = AppDataStore(inMemoryOnly: true, initialNow: evening)
        store.syncWithDeviceClock(now: evening, timeZone: chicago)
        XCTAssertEqual(LocalCalendarDay(date: evening, calendar: store.activeCalendar).day, 10)
        store.syncWithDeviceClock(now: evening, timeZone: tokyo)
        XCTAssertEqual(LocalCalendarDay(date: evening, calendar: store.activeCalendar).day, 11)
    }

    func testOverviewMovesToTheNewDayOnlyWhenItShowedToday() {
        let store = AppDataStore(inMemoryOnly: true, initialNow: evening)
        store.overviewSelectedDate = evening
        store.syncWithDeviceClock(now: evening, timeZone: chicago)

        let nextMorning = evening.addingTimeInterval(10 * 3_600)
        store.syncWithDeviceClock(now: nextMorning, timeZone: chicago)
        XCTAssertEqual(store.overviewSelectedDate, nextMorning)

        let earlierDay = evening.addingTimeInterval(-3 * 86_400)
        store.overviewSelectedDate = earlierDay
        store.syncWithDeviceClock(now: nextMorning.addingTimeInterval(86_400), timeZone: chicago)
        XCTAssertEqual(store.overviewSelectedDate, earlierDay)
    }

    func testChangingAnAppInThePickerClearsItsSplit() {
        let store = AppDataStore(inMemoryOnly: true, initialNow: evening)
        func app(_ cls: AppCategoryClass) -> AppClassification {
            AppClassification(stableTokenID: "token.fc.app.a", classification: cls, displayName: "A", categoryName: "", isSystemToken: true)
        }
        store.replaceSystemTokenClassifications(with: [app(.work)], clearSamplePlaceholders: true, now: evening)
        store.setAppWorkSplit(for: "token.fc.app.a", workPercent: 40, now: evening)
        // Every launch sends the same selection again. That must not lose the split.
        store.replaceSystemTokenClassifications(with: [app(.work)], clearSamplePlaceholders: true, now: evening)
        XCTAssertEqual(store.workSplitPercent(for: "token.fc.app.a"), 40)
        store.replaceSystemTokenClassifications(with: [app(.relax)], clearSamplePlaceholders: true, now: evening)
        XCTAssertNil(store.workSplitPercent(for: "token.fc.app.a"))
    }

    func testResetKeepsLiveTrackingOnlyWithAccess() {
        for (state, source) in [(ScreenTimePermissionState.authorized, DataSourceProvenance.liveScreenTime), (.denied, .manualOnly)] {
            let store = AppDataStore(inMemoryOnly: true, initialNow: evening)
            store.preferences.activeDataSource = .liveScreenTime
            store.permissionState = state
            store.deleteAllLocalData(now: evening, containerURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
            XCTAssertEqual(store.preferences.activeDataSource, source)
        }
    }
}
