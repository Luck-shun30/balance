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
        XCTAssertEqual(DialMapping.ratioText(degrees: 0), "1.0 : 1")
        XCTAssertEqual(DialMapping.ratioText(degrees: 80), "2.0 : 1")
        XCTAssertEqual(DialMapping.ratioText(degrees: -150), "0.5 : 1")
        XCTAssertEqual(DialMapping.ratioText(degrees: -300), "< 0.1 : 1")
        XCTAssertEqual(DialMapping.degrees(workMinutes: 120, relaxMinutes: 60), 80, accuracy: 0.001)
        XCTAssertEqual(DialMapping.degrees(workMinutes: 30, relaxMinutes: 60), -150, accuracy: 0.001)
        XCTAssertEqual(DialMapping.degrees(workMinutes: 0, relaxMinutes: 0), 0)
        XCTAssertEqual(DialMapping.degrees(workMinutes: 600, relaxMinutes: 1), DialHaptics.maxDegrees)
    }

    func testCrossingTheTopSwitchesSides() {
        var spin = DialSpin(fingerDegrees: 5)
        spin.move(toFingerDegrees: -5)
        XCTAssertEqual(spin.degrees, -5, accuracy: 0.001)
        spin.move(toFingerDegrees: 5)
        XCTAssertEqual(spin.degrees, 5, accuracy: 0.001)
    }

    func testCrossingTheBottomKeepsGoing() {
        var spin = DialSpin(fingerDegrees: 170)
        spin.move(toFingerDegrees: -170)
        XCTAssertEqual(spin.degrees, 190, accuracy: 0.001)
    }

    func testEndStopHoldsThenFollowsTheFingerAgain() {
        var spin = DialSpin(fingerDegrees: 170)
        spin.move(toFingerDegrees: -80)  // 280
        spin.move(toFingerDegrees: 20)   // 380, past the 330 stop
        XCTAssertEqual(spin.degrees, DialHaptics.maxDegrees)
        spin.move(toFingerDegrees: -60)  // 300
        XCTAssertEqual(spin.degrees, 300, accuracy: 0.001)
    }

    func testExtraTurnsPastAStopAreForgotten() {
        var spin = DialSpin(fingerDegrees: 0)
        for _ in 0..<5 {
            for step in [120.0, -120.0, 0.0] { spin.move(toFingerDegrees: step) }
        }
        for step in [-120.0, 120.0, 0.0] { spin.move(toFingerDegrees: step) }
        XCTAssertLessThan(spin.degrees, DialHaptics.maxDegrees + 0.001)
        for step in [-120.0, 120.0, 0.0] { spin.move(toFingerDegrees: step) }
        XCTAssertLessThan(spin.degrees, DialHaptics.maxDegrees)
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
        XCTAssertEqual(DialCardLayout.pinnedHeight(available: 757), 260)
        XCTAssertEqual(DialCardLayout.pinnedHeight(available: 554), 208)
        XCTAssertEqual(DialCardLayout(size: CGSize(width: 440, height: 260)).diameter, 196)
        for size in [CGSize(width: 320, height: 208), CGSize(width: 375, height: 208)] {
            let layout = DialCardLayout(size: size)
            XCTAssertGreaterThan(layout.diameter, 100)
            XCTAssertGreaterThanOrEqual(layout.ringCenter.y - layout.coverDiameter / 2,
                                        layout.card.minY + DialCardLayout.padding + DialCardLayout.headerHeight - 1)
            XCTAssertLessThanOrEqual(layout.ringCenter.y + layout.coverDiameter / 2, layout.card.maxY)
        }
    }
}
