import XCTest
@testable import Balance

final class WidgetScopeLabelTests: XCTestCase {
    func testLabelShowsOnlyForLiveScreenTime() {
        XCTAssertEqual(WidgetFaceData.scopeLabel(dataSource: "liveScreenTime", isPad: false), "This iPhone")
        XCTAssertEqual(WidgetFaceData.scopeLabel(dataSource: "liveScreenTime", isPad: true), "This iPad")
        XCTAssertNil(WidgetFaceData.scopeLabel(dataSource: "sampleData", isPad: false))
        XCTAssertNil(WidgetFaceData.scopeLabel(dataSource: "manualOnly", isPad: false))
    }

    func testSnapshotFaceUsesTheDataSource() {
        var snapshot = WidgetSnapshot.sample
        XCTAssertNil(snapshot.widgetFace().scopeLabel)

        snapshot.dataSource = .liveScreenTime
        XCTAssertNotNil(snapshot.widgetFace().scopeLabel)
    }

    func testHeaderCarriesTheScope() {
        let live = WidgetFaceData(scopeLabel: "This iPhone")
        XCTAssertEqual(live.compactTitle, "THIS IPHONE")
        XCTAssertEqual(live.titleAccessibilityLabel, "Daily ratio, This iPhone")

        let other = WidgetFaceData()
        XCTAssertEqual(other.compactTitle, "DAILY RATIO")
        XCTAssertEqual(other.titleAccessibilityLabel, "Daily ratio")
    }
}
