import XCTest

/// The dial is part of the page: it scrolls away, and only its ring spins it.
final class PinnedDialUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launch() -> (app: XCUIApplication, dial: XCUIElement) {
        let app = XCUIApplication()
        app.launchArguments = ["--skip-onboarding", "--simulate-multidevice", "--theme-dark", "--tab-overview"]
        app.launch()
        let dial = app.descendants(matching: .any)["Daily ratio"].firstMatch
        XCTAssertTrue(dial.waitForExistence(timeout: 10))
        return (app, dial)
    }

    /// A point `radius` from the dial's centre, clockwise from the top.
    @MainActor
    private func point(_ app: XCUIApplication, _ dial: XCUIElement, degrees: Double, radius: CGFloat) -> XCUICoordinate {
        let r = degrees * .pi / 180
        let frame = dial.frame
        return app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame.midX + radius * sin(r), dy: frame.midY - radius * cos(r)))
    }

    @MainActor
    private func keep(_ shot: XCUIScreenshot, as name: String) {
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testSpinningTheRingShowsAPreviewThenSpringsHome() throws {
        let (app, dial) = launch()
        let value = dial.value as? String
        let top = dial.frame.minY
        let radius = dial.frame.width / 2 - 12

        // The preview goes the moment the finger lifts, so this checks the return.
        point(app, dial, degrees: 70, radius: radius)
            .press(forDuration: 0.2, thenDragTo: point(app, dial, degrees: 140, radius: radius),
                   withVelocity: .slow, thenHoldForDuration: 1)
        point(app, dial, degrees: 70, radius: radius)
            .press(forDuration: 0.05, thenDragTo: point(app, dial, degrees: -60, radius: radius))
        Thread.sleep(forTimeInterval: 1)

        keep(app.screenshot(), as: "dial-after-spin")
        XCTAssertEqual(dial.value as? String, value, "The true ratio must return")
        XCTAssertEqual(dial.frame.minY, top, accuracy: 1, "Spinning the ring must not scroll the page")
    }

    @MainActor
    func testADragThroughTheMiddleOfTheRingScrollsTheDialAway() throws {
        let (app, dial) = launch()
        let top = dial.frame.minY
        let middle = point(app, dial, degrees: 0, radius: 0)

        middle.press(forDuration: 0.05, thenDragTo: middle.withOffset(CGVector(dx: 0, dy: -300)),
                     withVelocity: .slow, thenHoldForDuration: 0.2)
        Thread.sleep(forTimeInterval: 1)

        XCTAssertTrue(!dial.exists || dial.frame.minY < top - 150, "The dial must scroll with the page")
    }
}
