//
//  BalanceTests.swift
//  BalanceTests
//
//  Created by Lakshan Suresh on 10/30/26.
//

import XCTest
@testable import Balance

final class BalanceTests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    func testExample() throws {
        // This is an example of a functional test case.
        // Use XCTAssert and related functions to verify your tests produce the correct results.
        // Any test you write for XCTest can be annotated as throws and async.
        // Mark your test throws to produce an unexpected failure when your test encounters an uncaught error.
        // Mark your test async to allow awaiting for asynchronous code to complete. Check the results with assertions afterwards.
        // XCTest Documentation
        // https://developer.apple.com/documentation/xctest
    }

    func testPerformanceExample() throws {
        // This is an example of a performance test case.
        self.measure {
            // Put the code you want to measure the time of here.
        }
    }

}

/// Covers the device class list: it is rendered inside the Screen Time report
/// extension, and the search must match the real app names that only exist there.
final class AppClassListFilterTests: XCTestCase {

    private let entries = [
        AppClassListEntry(stableKey: "token.fc.app.a", name: "WhatsApp", role: "Relax"),
        AppClassListEntry(stableKey: "token.fc.app.b", name: "Balance", role: "Work"),
        AppClassListEntry(stableKey: "token.fc.app.c", name: "Instagram", role: "Relax"),
        AppClassListEntry(stableKey: "token.fc.app.d", name: "Freebuff Desktop", role: "Other")
    ]

    func testRealNameSearchReturnsThatApp() {
        let result = AppClassListFilter.filter(entries, query: "whatsapp", role: nil)
        XCTAssertEqual(result.map(\.name), ["WhatsApp"])
    }

    func testSearchIsCaseInsensitiveAndMatchesPartOfAName() {
        XCTAssertEqual(AppClassListFilter.filter(entries, query: "BAL", role: nil).map(\.name), ["Balance"])
        XCTAssertEqual(
            AppClassListFilter.filter(entries, query: " freebuff ", role: nil).map(\.name),
            ["Freebuff Desktop"]
        )
    }

    func testRoleFilterCombinesWithSearch() {
        XCTAssertEqual(
            AppClassListFilter.filter(entries, query: "a", role: "Relax").map(\.name),
            ["WhatsApp", "Instagram"]
        )
        XCTAssertTrue(AppClassListFilter.filter(entries, query: "whatsapp", role: "Work").isEmpty)
    }

    func testUnknownNameReturnsNothing() {
        XCTAssertTrue(AppClassListFilter.filter(entries, query: "slack", role: nil).isEmpty)
    }

    /// If the extension ever falls back to placeholder names, the search must not
    /// pretend to find a real app.
    func testPlaceholderNameDoesNotMatchARealQuery() {
        let placeholders = [AppClassListEntry(stableKey: "x", name: "Relax App 12", role: "Relax")]
        XCTAssertTrue(AppClassListFilter.filter(placeholders, query: "instagram", role: nil).isEmpty)
        XCTAssertEqual(AppClassListFilter.filter(placeholders, query: "relax app", role: nil).count, 1)
    }

    /// Guards the report -> search wiring: the name must come from the report row's
    /// `displayTitleHint`, which is the only real-name field the extension has.
    func testReportRowMappingFeedsTheRealNameSearch() {
        let rows = [(stableKey: "token.fc.app.a", displayTitleHint: "WhatsApp", role: "Relax")]
        let mapped = AppClassListFilter.entries(from: rows)
        XCTAssertEqual(AppClassListFilter.filter(mapped, query: "whatsapp", role: nil).map(\.name), ["WhatsApp"])

        let placeholders = [(stableKey: "token.fc.app.b", displayTitleHint: "Relax App 12", role: "Relax")]
        XCTAssertTrue(
            AppClassListFilter.filter(
                AppClassListFilter.entries(from: placeholders), query: "whatsapp", role: nil
            ).isEmpty
        )
    }
}

final class ReportSheetSignalTests: XCTestCase {
    /// The report extension closes its sheet when this shared token moves.
    func testDismissRequestAdvancesTheSharedToken() {
        let before = ReportSheetSignal.dismissToken()
        ReportSheetSignal.requestDismiss()
        XCTAssertEqual(ReportSheetSignal.dismissToken(), before + 1)
    }
}
