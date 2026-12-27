import XCTest
import SwiftUI
@testable import Balance

final class PinnedDialTests: XCTestCase {
    private let center = CGPoint(x: 100, y: 100)

    func testFingerAngleIsClockwiseFromTop() {
        XCTAssertEqual(DialMapping.fingerDegrees(CGPoint(x: 100, y: 0), center: center), 0, accuracy: 0.001)
        XCTAssertEqual(DialMapping.fingerDegrees(CGPoint(x: 200, y: 100), center: center), 90, accuracy: 0.001)
        XCTAssertEqual(DialMapping.fingerDegrees(CGPoint(x: 0, y: 100), center: center), -90, accuracy: 0.001)
    }

    func testAngleRatioMappingBothWays() {
        XCTAssertEqual(DialMapping.ratioText(degrees: 180), "1.0 : 1")
        XCTAssertEqual(DialMapping.ratioText(degrees: 240), "2.0 : 1")
        XCTAssertEqual(DialMapping.ratioText(degrees: 120), "0.5 : 1")
        XCTAssertEqual(DialMapping.ratioText(degrees: DialHaptics.minDegrees), "< 0.1 : 1")
        XCTAssertEqual(DialMapping.ratioText(degrees: DialHaptics.maxDegrees), "89.0 : 1")
        XCTAssertEqual(DialMapping.degrees(workMinutes: 120, relaxMinutes: 60) ?? -1, 240, accuracy: 0.001)
        XCTAssertEqual(DialMapping.degrees(workMinutes: 30, relaxMinutes: 60) ?? -1, 120, accuracy: 0.001)
        XCTAssertNil(DialMapping.degrees(workMinutes: 0, relaxMinutes: 0))
    }

    func testTheRingShowsTheWorkShareOfTheCircle() {
        // 14% work covers 14% of the ring.
        XCTAssertEqual(DialMapping.degrees(workMinutes: 14, relaxMinutes: 86) ?? -1, 50.4, accuracy: 0.001)
        XCTAssertEqual(DialMapping.degrees(workMinutes: 600, relaxMinutes: 0), 360)
        XCTAssertEqual(DialMapping.degrees(workMinutes: 0, relaxMinutes: 600), 0)
        for angle in [30.0, 180, 240, 330] {
            XCTAssertEqual(DialMapping.ratio(degrees: angle), angle / (360 - angle), accuracy: 0.0001)
        }
    }

    func testCrossingTheTopHoldsTheEndWithoutJumping() {
        var spin = DialSpin(fingerDegrees: 5)
        spin.move(toFingerDegrees: -5)
        XCTAssertEqual(spin.degrees, DialHaptics.minDegrees)
        spin.move(toFingerDegrees: 5)
        XCTAssertEqual(spin.degrees, 5, accuracy: 0.001)

        spin = DialSpin(fingerDegrees: -10)
        XCTAssertEqual(spin.degrees, 350, accuracy: 0.001)
        spin.move(toFingerDegrees: 10)
        XCTAssertEqual(spin.degrees, DialHaptics.maxDegrees)
        spin.move(toFingerDegrees: -10)
        XCTAssertEqual(spin.degrees, 350, accuracy: 0.001)
    }

    func testCrossingTheBottomKeepsGoing() {
        var spin = DialSpin(fingerDegrees: 170)
        spin.move(toFingerDegrees: -170)
        XCTAssertEqual(spin.degrees, 190, accuracy: 0.001)
    }

    func testEndStopHoldsThenFollowsTheFingerAgain() {
        var spin = DialSpin(fingerDegrees: 170)
        spin.move(toFingerDegrees: -80)  // 280
        spin.move(toFingerDegrees: 20)   // 380, past the 356 stop
        XCTAssertEqual(spin.degrees, DialHaptics.maxDegrees)
        spin.move(toFingerDegrees: -60)  // 300
        XCTAssertEqual(spin.degrees, 300, accuracy: 0.001)

        spin = DialSpin(fingerDegrees: 90)
        spin.move(toFingerDegrees: -30)  // -30, past the 4 stop
        XCTAssertEqual(spin.degrees, DialHaptics.minDegrees)
        spin.move(toFingerDegrees: 30)
        XCTAssertEqual(spin.degrees, 30, accuracy: 0.001)
    }

    func testExtraTurnsPastAStopAreForgotten() {
        var spin = DialSpin(fingerDegrees: 10)
        for _ in 0..<5 {
            for step in [130.0, -110.0, 10.0] { spin.move(toFingerDegrees: step) }
        }
        XCTAssertEqual(spin.degrees, DialHaptics.maxDegrees)
        // Five turns in, one turn back is enough to leave the stop.
        for step in [-110.0, 130.0, 10.0] { spin.move(toFingerDegrees: step) }
        XCTAssertLessThan(spin.degrees, DialHaptics.maxDegrees)

        for _ in 0..<5 {
            for step in [-110.0, 130.0, 10.0] { spin.move(toFingerDegrees: step) }
        }
        XCTAssertEqual(spin.degrees, DialHaptics.minDegrees)
        for step in [130.0, -110.0, 10.0] { spin.move(toFingerDegrees: step) }
        XCTAssertGreaterThan(spin.degrees, DialHaptics.minDegrees)
    }

    func testOnlyTheRingBandTakesTouches() {
        let layout = DialCardLayout(size: CGSize(width: 440, height: 260))
        let c = layout.ringCenter
        let r = layout.trackDiameter / 2
        let ring = DialRingShape().path(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
        XCTAssertTrue(ring.contains(CGPoint(x: c.x, y: c.y - r)))
        XCTAssertTrue(ring.contains(CGPoint(x: c.x + r + 26, y: c.y)))
        XCTAssertTrue(ring.contains(CGPoint(x: c.x - r + 26, y: c.y)))
        XCTAssertFalse(ring.contains(c))
        XCTAssertFalse(ring.contains(CGPoint(x: c.x + r + 40, y: c.y)))
    }

    func testRingFitsTheCardOnLargeAndSmallScreens() {
        XCTAssertEqual(DialCardLayout(size: CGSize(width: 440, height: 260)).diameter, 196)
        for size in [CGSize(width: 320, height: 260), CGSize(width: 375, height: 260)] {
            let layout = DialCardLayout(size: size)
            XCTAssertGreaterThan(layout.diameter, 100)
            XCTAssertGreaterThanOrEqual(layout.ringCenter.y - layout.diameter / 2,
                                        layout.card.minY + DialCardLayout.padding + DialCardLayout.headerHeight)
            XCTAssertLessThanOrEqual(layout.ringCenter.y + layout.diameter / 2, layout.card.maxY)
        }
    }

    func testTheSpinKnowsHowFarItWasPushedPastAStop() {
        var spin = DialSpin(fingerDegrees: 340)
        XCTAssertEqual(spin.overshoot, 0, accuracy: 0.001)
        spin.move(toFingerDegrees: 20)  // 380
        XCTAssertEqual(spin.overshoot, 380 - DialHaptics.maxDegrees, accuracy: 0.001)

        spin = DialSpin(fingerDegrees: 20)
        spin.move(toFingerDegrees: -20)
        XCTAssertEqual(spin.overshoot, -20 - DialHaptics.minDegrees, accuracy: 0.001)
    }
}
