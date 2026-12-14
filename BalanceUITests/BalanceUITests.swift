import XCTest

final class BalanceUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    /// Waits for an element to be tappable, not just present.
    /// A dismissing sheet still covers a button that already exists.
    private func waitForHittable(_ element: XCUIElement, timeout: TimeInterval = 5.0) -> Bool {
        let predicate = NSPredicate(format: "exists == true AND hittable == true")
        let exp = expectation(for: predicate, evaluatedWith: element)
        return XCTWaiter().wait(for: [exp], timeout: timeout) == .completed
    }

    /// The sheets have no Done button, so dismiss them the way a person does:
    /// press the title and pull the sheet down.
    private func dismissSheet(_ app: XCUIApplication, title: String) {
        let titleText = app.staticTexts[title].firstMatch
        guard titleText.waitForExistence(timeout: 3.0) else { return }
        let start = titleText.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = start.withOffset(CGVector(dx: 0, dy: 520))
        start.press(forDuration: 0.05, thenDragTo: end)
    }

    private func saveScreenshot(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let dir = URL(fileURLWithPath: "/tmp/balance_ui_shots", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("\(name).png")
        try? shot.pngRepresentation.write(to: url)
    }

    @MainActor
    func testComprehensiveMultiDevicePopupScrollAndSwipeBack() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--skip-onboarding", "--simulate-multidevice", "--theme-dark"]
        app.launch()

        // 1. Verify Overview top safe-area spacing (never colliding with status bar y < 62pt) & multi-device ratio
        let overviewTitle = app.staticTexts["Overview"].firstMatch
        XCTAssertTrue(overviewTitle.waitForExistence(timeout: 5.0))
        XCTAssertGreaterThan(overviewTitle.frame.minY, 80.0, "Overview title must sit cleanly below status bar & toolbar")

        XCTAssertTrue(app.staticTexts["2.8 : 1"].exists)
        XCTAssertTrue(app.staticTexts["4h 10m"].exists)
        XCTAssertTrue(app.staticTexts["1h 30m"].exists)
        XCTAssertTrue(app.buttons["Previous Day"].exists)
        saveScreenshot("01_overview_top_dark")

        // 2. Scroll down to Live Screen Time Report
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["Live Screen Time Report"].waitForExistence(timeout: 3.0))
        XCTAssertTrue(app.staticTexts["WORK"].exists)
        XCTAssertTrue(app.staticTexts["RELAX"].exists)
        XCTAssertTrue(app.staticTexts["OTHER"].exists)
        XCTAssertFalse(app.staticTexts["Untagged"].exists)
        XCTAssertFalse(app.staticTexts["UNCLASSIFIED"].exists)
        saveScreenshot("02_overview_live_report_dark")

        // 3. Verify scrolling works when placing finger directly on Live Screen Time Report rows
        let xcodeText = app.staticTexts["Xcode"].firstMatch
        XCTAssertTrue(xcodeText.waitForExistence(timeout: 2.0))
        let startCoord = xcodeText.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let dragTarget = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2))
        startCoord.press(forDuration: 0.02, thenDragTo: dragTarget)
        XCTAssertFalse(app.staticTexts["Classify Activity"].exists)

        // 4. Tap YouTube to open compact non-scrolling native iOS 26 Liquid Glass bottom sheet
        let youtubeText = app.staticTexts["YouTube"].firstMatch
        XCTAssertTrue(youtubeText.waitForExistence(timeout: 2.0))
        youtubeText.tap()

        XCTAssertTrue(app.staticTexts["Classify Activity"].waitForExistence(timeout: 3.0))
        // Verify caption was removed and Work, Relax, Other are all immediately hittable WITHOUT scrolling
        let captionPred = NSPredicate(format: "label CONTAINS[c] 'Select whether'")
        XCTAssertFalse(app.staticTexts.matching(captionPred).firstMatch.exists, "Caption must be removed")

        let sheetOtherButton = app.collectionViews.buttons["Other"].firstMatch.exists
            ? app.collectionViews.buttons["Other"].firstMatch
            : app.staticTexts["Other"].firstMatch
        XCTAssertTrue(sheetOtherButton.exists)
        XCTAssertTrue(sheetOtherButton.isHittable, "Other button must be visible and hittable without scrolling")
        saveScreenshot("03_native_sheet_dark")

        // Switch to the Split Time tab -> verify the split controls appear and the sheet stays open
        let splitTab = app.segmentedControls.buttons["Split Time"].firstMatch
        XCTAssertTrue(splitTab.waitForExistence(timeout: 3.0), "Split Time segment must exist")
        splitTab.tap()
        XCTAssertTrue(app.staticTexts["WORK"].waitForExistence(timeout: 3.0), "Split Time card must show WORK")
        XCTAssertTrue(app.staticTexts["RELAX"].exists, "Split Time card must show RELAX")
        XCTAssertTrue(app.buttons["Use app category"].exists, "Split Time card must show the reset button")
        saveScreenshot("03b_split_tab_dark")
        app.segmentedControls.buttons["Classify"].firstMatch.tap()

        // Tap Other in the sheet -> the sheet stays open (it saves live and has no Done button).
        sheetOtherButton.tap()
        XCTAssertTrue(app.staticTexts["Classify Activity"].exists, "Sheet must stay open after a class tap")
        XCTAssertFalse(app.buttons["Done"].exists, "The sheet must not show a Done button")
        dismissSheet(app, title: "Classify Activity")
        XCTAssertTrue(
            app.staticTexts["Classify Activity"].waitForNonExistence(timeout: 5.0),
            "Classify Activity sheet must close on a pull down"
        )
        XCTAssertTrue(waitForHittable(app.buttons["View All"].firstMatch), "View All must be tappable after the sheet closes")

        // 5. Tap "View All" -> verify NO Overview title & NO < > date arrows on View All, plus left-edge back swipe
        app.buttons["View All"].firstMatch.tap()

        XCTAssertTrue(app.navigationBars["All Screen Time"].waitForExistence(timeout: 2.0))
        XCTAssertFalse(app.buttons["Previous Day"].exists, "Left/right date arrows must not appear on View All")
        XCTAssertFalse(app.buttons["Next Day"].exists, "Left/right date arrows must not appear on View All")
        XCTAssertTrue(app.buttons["Other"].exists)
        XCTAssertTrue(app.staticTexts["WhatsApp"].waitForExistence(timeout: 2.0))
        saveScreenshot("04_view_all_dark")

        // Tap WhatsApp inside View All -> verify compact non-scrolling native bottom sheet
        app.staticTexts["WhatsApp"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Classify Activity"].waitForExistence(timeout: 3.0))
        saveScreenshot("04b_view_all_sheet_dark")
        // The background list also has a "Relax" filter chip, so pick the hittable row in the sheet.
        let relaxCandidates = app.collectionViews.buttons.matching(identifier: "Relax").allElementsBoundByIndex
            + app.staticTexts.matching(identifier: "Relax").allElementsBoundByIndex
        guard let sheetRelaxButton = relaxCandidates.first(where: { $0.isHittable }) else {
            return XCTFail("Relax row must be tappable")
        }
        sheetRelaxButton.tap()
        dismissSheet(app, title: "Classify Activity")
        XCTAssertTrue(app.navigationBars["All Screen Time"].waitForExistence(timeout: 3.0))

        // Perform real left-edge iOS back swipe from x ≈ 6pt across screen
        let leftEdge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.015, dy: 0.50))
        let rightTarget = app.coordinate(withNormalizedOffset: CGVector(dx: 0.82, dy: 0.50))
        leftEdge.press(forDuration: 0.02, thenDragTo: rightTarget)

        XCTAssertTrue(app.buttons["View All"].waitForExistence(timeout: 3.0), "Left-edge swipe must pop back to Overview")

        // 6. Switch to Trends from the Overview's bottom tab bar, the same bar
        // the other tabs show.
        let trendsTab = app.buttons["Trends"].firstMatch
        XCTAssertTrue(trendsTab.waitForExistence(timeout: 3.0), "Overview must show the bottom tab bar")
        trendsTab.tap()
        let trendsTitle = app.staticTexts["Trends"].firstMatch
        XCTAssertTrue(trendsTitle.waitForExistence(timeout: 3.0))
        XCTAssertGreaterThan(trendsTitle.frame.minY, 80.0, "Trends title must sit cleanly below status bar & toolbar")
        XCTAssertTrue(app.staticTexts["AVERAGE RATIO · ALL DEVICES"].exists)
        XCTAssertTrue(app.staticTexts["Rhythm"].exists)
        saveScreenshot("05a_trends_top_dark")

        app.swipeUp()
        XCTAssertTrue(app.staticTexts["APP & SITE DISTRIBUTION"].waitForExistence(timeout: 3.0))
        saveScreenshot("05_trends_distribution_dark")

        // Tap Instagram in Trends App & Site Distribution -> verify compact non-scrolling native bottom sheet
        let igTrends = app.staticTexts["Instagram"].firstMatch
        XCTAssertTrue(igTrends.waitForExistence(timeout: 2.0))
        igTrends.tap()
        XCTAssertTrue(app.staticTexts["Classify Activity"].waitForExistence(timeout: 3.0))
        saveScreenshot("05b_trends_sheet_dark")
        dismissSheet(app, title: "Classify Activity")

        // Tap "View More" -> verify instant open & left-edge swipe back
        let viewMoreBtn = app.buttons["View More"].firstMatch
        XCTAssertTrue(viewMoreBtn.waitForExistence(timeout: 2.0))
        viewMoreBtn.tap()

        XCTAssertTrue(app.navigationBars["App & Site Distribution"].waitForExistence(timeout: 2.0))
        XCTAssertTrue(app.staticTexts["RELAX SCREEN TIME"].exists)
        XCTAssertTrue(app.staticTexts["WORK SCREEN TIME"].exists)
        saveScreenshot("06_trends_view_more_dark")

        leftEdge.press(forDuration: 0.02, thenDragTo: rightTarget)
        XCTAssertTrue(app.buttons["View More"].waitForExistence(timeout: 3.0), "Left-edge swipe must pop back to Trends")
    }

    /// Opens the class list, searches for an app, then checks the bottom sheet
    /// offers both Classify and Split Time and has no Done button.
    @MainActor
    func testAppClassSearchAndBottomSheet() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--skip-onboarding", "--simulate-multidevice", "--theme-dark", "--tab-settings"]
        app.launch()

        let appClassesRow = app.staticTexts["App Classes"].firstMatch
        XCTAssertTrue(appClassesRow.waitForExistence(timeout: 5.0), "Settings must list App Classes")
        appClassesRow.tap()

        XCTAssertTrue(app.navigationBars["App Classes"].waitForExistence(timeout: 3.0), "Class list must open")

        let searchField = app.textFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 3.0), "Class list must have a search field")
        searchField.tap()
        searchField.typeText("xcode")

        let xcodeRow = app.staticTexts["Xcode"].firstMatch
        XCTAssertTrue(xcodeRow.waitForExistence(timeout: 3.0), "Search must find an app by name")
        xcodeRow.tap()

        XCTAssertTrue(app.staticTexts["Classify Activity"].waitForExistence(timeout: 3.0))
        // The class list behind the sheet has its own Done. The sheet itself must not.
        let doneButton = app.buttons["Done"].firstMatch
        XCTAssertFalse(doneButton.exists && doneButton.isHittable, "The activity sheet must not show a Done button")

        let splitTab = app.segmentedControls.buttons["Split Time"].firstMatch
        XCTAssertTrue(splitTab.waitForExistence(timeout: 3.0))
        splitTab.tap()
        XCTAssertTrue(app.staticTexts["WORK"].waitForExistence(timeout: 3.0), "Split tab must show WORK")
        XCTAssertTrue(app.staticTexts["RELAX"].exists, "Split tab must show RELAX")
        XCTAssertTrue(app.buttons["Use app category"].exists, "Split tab must offer the category reset")

        // Pressing the track at 25% must move the split there, not jump to an end.
        let track = app.descendants(matching: .any)["Work and relax split"].firstMatch
        XCTAssertTrue(track.waitForExistence(timeout: 3.0), "Split tab must show the split track")
        track.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.5)).press(forDuration: 0.2)

        let percentLabel = app.staticTexts.matching(
            NSPredicate(format: "label ENDSWITH %@", "% work")
        ).firstMatch
        XCTAssertTrue(percentLabel.waitForExistence(timeout: 3.0), "Split tab must show the percent")
        XCTAssertTrue(waitForPercent(percentLabel, in: 15...35),
                      "Press at 25% must set about 25% work, got \(percentLabel.label)")

        // A quick tap on the track must also set the touched position.
        track.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.5)).tap()
        XCTAssertTrue(waitForPercent(percentLabel, in: 50...70),
                      "Tap at 60% must set about 60% work, got \(percentLabel.label)")

        // Dragging the handle must follow the finger.
        track.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: track.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)))
        XCTAssertTrue(waitForPercent(percentLabel, in: 80...100),
                      "Drag to 90% must set about 90% work, got \(percentLabel.label)")

        // Leave the shared sample data as it was, so other tests keep their numbers.
        app.buttons["Use app category"].firstMatch.tap()

        dismissSheet(app, title: "Split Time")
        XCTAssertTrue(app.navigationBars["App Classes"].waitForExistence(timeout: 5.0), "Pull down must close the sheet")
    }

    /// A class change must move the Split Time default with it, so the card
    /// never shows 100% work for an app just classified as Relax.
    @MainActor
    func testChangingClassUpdatesTheSplitDefault() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--skip-onboarding", "--simulate-multidevice", "--theme-dark"]
        app.launch()

        app.swipeUp()
        let xcodeRow = app.staticTexts["Xcode"].firstMatch
        XCTAssertTrue(xcodeRow.waitForExistence(timeout: 5.0))
        xcodeRow.tap()
        XCTAssertTrue(app.staticTexts["Classify Activity"].waitForExistence(timeout: 3.0))

        let relaxRow = app.staticTexts.matching(identifier: "Relax")
            .allElementsBoundByIndex.first(where: { $0.isHittable })
        XCTAssertNotNil(relaxRow, "The Classify card must offer a tappable Relax row")
        relaxRow?.tap()

        app.segmentedControls.buttons["Split Time"].firstMatch.tap()
        let percentLabel = app.staticTexts.matching(
            NSPredicate(format: "label ENDSWITH %@", "% work")
        ).firstMatch
        XCTAssertTrue(percentLabel.waitForExistence(timeout: 3.0))
        XCTAssertTrue(waitForPercent(percentLabel, in: 0...0),
                      "A Relax app must start at 0% work, got \(percentLabel.label)")

        // Put the shared sample data back on Work, then close the sheet.
        app.segmentedControls.buttons["Classify"].firstMatch.tap()
        let workRow = app.staticTexts.matching(identifier: "Work")
            .allElementsBoundByIndex.first(where: { $0.isHittable })
        XCTAssertNotNil(workRow, "The Classify card must offer a tappable Work row")
        workRow?.tap()
        dismissSheet(app, title: "Classify Activity")
        XCTAssertTrue(app.staticTexts["Classify Activity"].waitForNonExistence(timeout: 5.0))
    }

    /// Opens a report row's sheet and changes, then resets, the Work / Relax
    /// split. Runs on both the iPhone and iPad simulators.
    @MainActor
    func testReportSheetSplitTimeChangesAndResets() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--skip-onboarding", "--simulate-multidevice", "--theme-dark"]
        app.launch()

        app.swipeUp()
        let xcodeRow = app.staticTexts["Xcode"].firstMatch
        XCTAssertTrue(xcodeRow.waitForExistence(timeout: 5.0), "Overview report must show app rows")
        xcodeRow.tap()

        XCTAssertTrue(app.staticTexts["Classify Activity"].waitForExistence(timeout: 3.0))
        saveScreenshot("08_report_sheet_classify")

        let splitTab = app.segmentedControls.buttons["Split Time"].firstMatch
        XCTAssertTrue(splitTab.waitForExistence(timeout: 3.0))
        splitTab.tap()
        XCTAssertTrue(app.staticTexts["WORK"].waitForExistence(timeout: 3.0))
        XCTAssertTrue(app.staticTexts["RELAX"].exists)
        XCTAssertTrue(app.buttons["Use app category"].exists)
        saveScreenshot("09_report_sheet_split")

        let track = app.descendants(matching: .any)["Work and relax split"].firstMatch
        XCTAssertTrue(track.waitForExistence(timeout: 3.0), "Split tab must show the split track")
        let percentLabel = app.staticTexts.matching(
            NSPredicate(format: "label ENDSWITH %@", "% work")
        ).firstMatch
        XCTAssertTrue(percentLabel.waitForExistence(timeout: 3.0))

        track.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.5)).press(forDuration: 0.2)
        XCTAssertTrue(waitForPercent(percentLabel, in: 15...35),
                      "Press at 25% must set about 25% work, got \(percentLabel.label)")
        saveScreenshot("09b_report_sheet_split_25")

        track.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.5)).tap()
        XCTAssertTrue(waitForPercent(percentLabel, in: 50...70),
                      "Tap at 60% must set about 60% work, got \(percentLabel.label)")

        track.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: track.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)))
        XCTAssertTrue(waitForPercent(percentLabel, in: 80...100),
                      "Drag to 90% must set about 90% work, got \(percentLabel.label)")
        saveScreenshot("09c_report_sheet_split_90")

        // Restore the shared sample split, then close the sheet.
        app.buttons["Use app category"].firstMatch.tap()
        XCTAssertTrue(waitForPercent(percentLabel, in: 95...100),
                      "Use app category must restore the default split, got \(percentLabel.label)")

        dismissSheet(app, title: "Split Time")
        XCTAssertTrue(app.staticTexts["Split Time"].waitForNonExistence(timeout: 5.0),
                      "Report sheet must close on a pull down")
    }

    /// Polls the "<n>% work" label until it lands in `range`.
    @MainActor
    private func waitForPercent(_ label: XCUIElement, in range: ClosedRange<Int>, timeout: TimeInterval = 3.0) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            let value = Int(label.label.components(separatedBy: "%").first ?? "") ?? -1
            if range.contains(value) { return true }
            _ = label.waitForExistence(timeout: 0.2)
        }
        return false
    }

    @MainActor
    func testLightModeNativeLiquidGlassBottomSheet() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--skip-onboarding", "--simulate-multidevice", "--theme-light"]
        app.launch()

        app.swipeUp()
        let xcodeRow = app.staticTexts["Xcode"].firstMatch
        XCTAssertTrue(xcodeRow.waitForExistence(timeout: 3.0))
        xcodeRow.tap()

        XCTAssertTrue(app.staticTexts["Classify Activity"].waitForExistence(timeout: 3.0))
        let otherBtn = app.collectionViews.buttons["Other"].firstMatch.exists
            ? app.collectionViews.buttons["Other"].firstMatch
            : app.staticTexts["Other"].firstMatch
        XCTAssertTrue(otherBtn.isHittable, "Other button must be hittable without scrolling in Light Mode too")
        saveScreenshot("07_native_sheet_light")
    }
}
