import XCTest
@testable import Balance

final class DialHapticsTests: XCTestCase {
    func testDetentEveryTenDegrees() {
        XCTAssertNil(DialHaptics.event(from: 11, to: 19))
        XCTAssertEqual(DialHaptics.event(from: 19, to: 21), .detent)
        XCTAssertEqual(DialHaptics.event(from: -19, to: -21), .detent)
    }

    func testOneToOneBoundaryBeatsDetent() {
        XCTAssertEqual(DialHaptics.event(from: 3, to: -2), .boundary)
        XCTAssertEqual(DialHaptics.event(from: -2, to: 0), .boundary)
    }

    func testEndStopsFireOnceOnArrival() {
        XCTAssertEqual(DialHaptics.event(from: 325, to: DialHaptics.maxDegrees), .endStop)
        XCTAssertEqual(DialHaptics.event(from: -295, to: DialHaptics.minDegrees), .endStop)
        XCTAssertNil(DialHaptics.event(from: DialHaptics.maxDegrees, to: DialHaptics.maxDegrees))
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
