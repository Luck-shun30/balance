import XCTest
@testable import Balance

final class DialHapticsTests: XCTestCase {
    /// The angle at which the ring reads `ratio` : 1.
    private func angle(_ ratio: Double) -> Double { 360 * ratio / (1 + ratio) }

    func testDetentEveryTenthBelowThreeToOne() {
        XCTAssertNil(DialHaptics.event(from: angle(0.51), to: angle(0.59)))
        XCTAssertEqual(DialHaptics.event(from: angle(0.59), to: angle(0.61)), .detent)
        XCTAssertEqual(DialHaptics.event(from: angle(2.11), to: angle(2.09)), .detent)
        XCTAssertNil(DialHaptics.event(from: angle(2.91), to: angle(2.99)))
        XCTAssertEqual(DialHaptics.event(from: angle(2.99), to: angle(3.01)), .detent)
    }

    func testDetentEveryHalfAboveThreeToOne() {
        XCTAssertNil(DialHaptics.event(from: angle(3.05), to: angle(3.45)))
        XCTAssertEqual(DialHaptics.event(from: angle(3.45), to: angle(3.55)), .detent)
        XCTAssertNil(DialHaptics.event(from: angle(3.55), to: angle(3.95)))
        XCTAssertEqual(DialHaptics.event(from: angle(4.05), to: angle(3.95)), .detent)
    }

    func testOneToOneBoundaryBeatsDetent() {
        XCTAssertEqual(DialHaptics.event(from: 183, to: 178), .boundary)
        XCTAssertEqual(DialHaptics.event(from: 178, to: 180), .boundary)
    }

    func testEndStopsFireOnceOnArrival() {
        XCTAssertEqual(DialHaptics.event(from: 350, to: DialHaptics.maxDegrees), .endStop)
        XCTAssertEqual(DialHaptics.event(from: 10, to: DialHaptics.minDegrees), .endStop)
        XCTAssertNil(DialHaptics.event(from: DialHaptics.maxDegrees, to: DialHaptics.maxDegrees))
        XCTAssertNil(DialHaptics.event(from: DialHaptics.minDegrees, to: DialHaptics.minDegrees))
    }

    func testThrottleThinsFastDetentsButKeepsBumps() {
        var throttle = DialHapticThrottle()
        XCTAssertTrue(throttle.admit(.detent, at: 1.000))
        XCTAssertFalse(throttle.admit(.detent, at: 1.010))
        XCTAssertTrue(throttle.admit(.boundary, at: 1.011))
        XCTAssertFalse(throttle.admit(.boundary, at: 1.050))
        XCTAssertTrue(throttle.admit(.release, at: 1.051))
        XCTAssertTrue(throttle.admit(.detent, at: 1.100))
    }
}
