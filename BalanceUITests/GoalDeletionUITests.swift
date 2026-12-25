import XCTest

/// Reminders-style deletion on the Goals tab: swipe with undo, and long press to bulk select.
final class GoalDeletionUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launchGoals() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--skip-onboarding", "--simulate-multidevice", "--theme-dark", "--tab-goals"]
        app.launch()
        return app
    }

    @MainActor
    private func attach(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    @MainActor
    func testSwipeDeleteThenUndoRestoresTheGoal() throws {
        let app = launchGoals()
        let cells = app.cells
        XCTAssertTrue(cells.firstMatch.waitForExistence(timeout: 10))
        let before = cells.count

        // A short drag reveals the button without triggering the full swipe.
        let first = cells.element(boundBy: 0)
        first.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: first.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.5)))
        let delete = app.buttons["Delete"].firstMatch
        XCTAssertTrue(delete.waitForExistence(timeout: 3))
        attach(app, "goal-swipe")
        delete.tap()

        let undo = app.buttons["Undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 3))
        attach(app, "goal-undo")
        undo.tap()
        XCTAssertTrue(undo.waitForNonExistence(timeout: 3))
        XCTAssertEqual(cells.count, before)
    }

    @MainActor
    func testLongPressSelectsAndBulkDeleteCanBeCancelled() throws {
        let app = launchGoals()
        let first = app.cells.firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 10))

        first.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.4)).press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["Delete"].firstMatch.waitForExistence(timeout: 3))
        attach(app, "goal-menu")
        // The toolbar also has "Select"; the context menu's copy is the lower one.
        let selects = app.buttons.matching(NSPredicate(format: "label == 'Select'")).allElementsBoundByIndex
        let menuSelect = try XCTUnwrap(selects.max { $0.frame.minY < $1.frame.minY })
        XCTAssertGreaterThan(menuSelect.frame.minY, 150)
        menuSelect.tap()

        XCTAssertTrue(app.buttons["Delete (1)"].waitForExistence(timeout: 3))
        app.buttons["Select All"].tap()
        attach(app, "goal-select-all")
        let bulk = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Delete ('")).firstMatch
        XCTAssertNotEqual(bulk.label, "Delete (1)")
        bulk.tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 3))
        app.alerts.buttons["Cancel"].tap()
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Select"].waitForExistence(timeout: 3))
    }
}
