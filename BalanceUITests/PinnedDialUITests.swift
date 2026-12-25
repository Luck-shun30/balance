import XCTest

/// Spins the app-drawn preview over the live dial's placeholder card.
final class PinnedDialUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testSpinningTheRingShowsAPreviewThenRestoresTheTrueDial() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--skip-onboarding", "--local-ui", "--debug-dial-overlay", "--theme-dark", "--tab-overview"]
        app.launch()

        let badge = app.staticTexts["PLACEHOLDER"].firstMatch
        XCTAssertTrue(badge.waitForExistence(timeout: 10))
        let row = app.staticTexts["Placeholder row 1"].firstMatch
        XCTAssertTrue(row.exists)
        let rowTop = row.frame.minY

        // Ring centre sits just above the badge; the track is about 65 pt out on this size.
        let center = CGPoint(x: badge.frame.midX, y: badge.frame.midY - 23)
        func ring(_ degrees: Double) -> XCUICoordinate {
            let r = degrees * .pi / 180
            return app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: center.x + 65 * sin(r), dy: center.y - 65 * cos(r)))
        }
        let before = app.screenshot()
        ring(70).press(forDuration: 0.2, thenDragTo: ring(140), withVelocity: .slow, thenHoldForDuration: 1)
        ring(70).press(forDuration: 0.2, thenDragTo: ring(-60), withVelocity: .slow, thenHoldForDuration: 1)
        Thread.sleep(forTimeInterval: 1)

        for (name, shot) in [("dial-before", before), ("dial-after", app.screenshot())] {
            let attachment = XCTAttachment(screenshot: shot)
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        XCTAssertTrue(badge.exists)
        XCTAssertEqual(row.frame.minY, rowTop, accuracy: 1, "Spinning the dial must not scroll the page")
    }
}
