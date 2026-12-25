import XCTest
@testable import Balance

@MainActor
final class OnboardingFlowTests: XCTestCase {

    func testPagesWalkForwardAndBack() {
        XCTAssertNil(OnboardingPage.welcome.previous)
        XCTAssertNil(OnboardingPage.recap.next)
        for page in OnboardingPage.allCases.dropLast() {
            XCTAssertEqual(page.next?.previous, page)
        }
    }

    func testEditingFromRecapReturnsThere() {
        XCTAssertEqual(OnboardingPage.workApps.destination(editingFromRecap: true), .recap)
        XCTAssertEqual(OnboardingPage.workApps.destination(editingFromRecap: false), .relaxApps)
        XCTAssertNil(OnboardingPage.recap.destination(editingFromRecap: false))
    }

    func testOnlyOptionalPagesSkip() {
        let fixed = OnboardingPage.allCases.filter { !$0.isSkippable }
        XCTAssertEqual(fixed, [.welcome, .privacy, .recap])
    }

    func testLaunchArgument() {
        XCTAssertEqual(OnboardingPage.requested(in: ["app", "--onboarding-step", "6"]), .access)
        XCTAssertNil(OnboardingPage.requested(in: ["app", "--onboarding-step", "99"]))
        XCTAssertNil(OnboardingPage.requested(in: ["app", "--onboarding-step"]))
        XCTAssertNil(OnboardingPage.requested(in: ["app"]))
    }

    func testDialRatioAndLimits() {
        XCTAssertEqual(OnboardingDial(degrees: 0).ratioText, "1.0 : 1")
        XCTAssertEqual(OnboardingDial(degrees: 80).ratio, 2.0, accuracy: 0.001)
        XCTAssertEqual(OnboardingDial(degrees: -300).ratioText, "< 0.1 : 1")
        XCTAssertEqual(OnboardingDial(degrees: 0).nudged(by: 1000).degrees, 330)
        XCTAssertEqual(OnboardingDial(degrees: 0).nudged(by: -1000).degrees, -300)
        let dial = OnboardingDial(degrees: 47)
        XCTAssertEqual(dial.workMinutes + dial.relaxMinutes, OnboardingDial.exampleTotalMinutes)
    }

    func testSortingExampleApps() {
        var sort = OnboardingSort()
        XCTAssertEqual(sort.ratioText, "—")
        sort.place(.work)
        XCTAssertEqual(sort.ratioText, "All work")
        while sort.current != nil { sort.place(.relax) }
        sort.place(.work) // nothing left to place
        XCTAssertEqual(sort.count(in: .work), 1)
        XCTAssertEqual(sort.count(in: .relax), OnboardingSort.examples.count - 1)
        sort.reset()
        XCTAssertEqual(sort.current, OnboardingSort.examples.first)
    }

    func testDropTarget() {
        XCTAssertEqual(OnboardingSort.bucket(forDragX: -80, y: 120), .work)
        XCTAssertEqual(OnboardingSort.bucket(forDragX: 80, y: 120), .relax)
        XCTAssertNil(OnboardingSort.bucket(forDragX: 80, y: 10))
        XCTAssertNil(OnboardingSort.bucket(forDragX: 0, y: 120))
    }

    func testSplitSharesTheWholeHour() {
        let split = OnboardingSplit(workPercent: 25)
        XCTAssertEqual(split.workMinutes, 15)
        XCTAssertEqual(split.relaxMinutes, 45)
        XCTAssertEqual(split.nudged(by: -100).workPercent, 0)
        XCTAssertEqual(split.nudged(by: 100).workPercent, 100)
    }

    func testDefaultGoalMatchesPreviousOnboarding() {
        let draft = OnboardingGoalDraft()
        XCTAssertEqual(draft.ratioText, "2.4 : 1")
        XCTAssertEqual(draft.ratioRange.min, 2.0, accuracy: 0.001)
        XCTAssertEqual(draft.ratioRange.max, 2.8, accuracy: 0.001)
        let goals = draft.goals(now: Date())
        XCTAssertEqual(goals.map(\.type), [.dailyWorkTarget, .dailyRelaxCeiling, .workToRelaxRatioRange])
        XCTAssertEqual(goals.map(\.targetMinutes), [240, 100, 240])
    }

    func testZeroRelaxGoalKeepsFifteenMinuteFloor() {
        var draft = OnboardingGoalDraft()
        draft.relaxHours = 0
        draft.relaxMinutes = 0
        XCTAssertNil(draft.ratio)
        XCTAssertEqual(draft.ratioText, "—")
        XCTAssertEqual(draft.savedRelaxMinutes, 15)
        XCTAssertEqual(draft.ratioRange.min, 13.6, accuracy: 0.001)
    }

    func testHoldPulsesBuild() {
        XCTAssertEqual(OnboardingHold.pulseCount(at: 0), 1)
        XCTAssertEqual(OnboardingHold.pulseCount(at: 1), OnboardingHold.pulsePoints.count)
        let gaps = zip(OnboardingHold.pulsePoints.dropFirst(), OnboardingHold.pulsePoints).map { $0 - $1 }
        XCTAssertEqual(gaps, gaps.sorted(by: >), "pulses must speed up")
        XCTAssertLessThan(OnboardingHold.intensity(at: 0), OnboardingHold.intensity(at: 0.9))
    }
}
