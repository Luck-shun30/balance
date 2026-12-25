import XCTest
import UIKit
@testable import Balance

@MainActor
final class SheetAndTitleFontTests: XCTestCase {
    func testLargeAndInlineNavigationTitlesUseTheThemeFont() throws {
        BrandTheme.applyNavigationTitleFonts()
        let bar = UINavigationBar.appearance()
        for attributes in [bar.largeTitleTextAttributes, bar.titleTextAttributes] {
            let font = try XCTUnwrap(attributes?[.font] as? UIFont)
            XCTAssertEqual(font.fontName, "BarlowSemiCondensed-Bold")
            // No fixed color, so the title follows light and dark.
            XCTAssertNil(attributes?[.foregroundColor])
        }
    }

    /// The report sheet uses this height plus its tab bar clearance.
    func testHostSheetDetentHeightMatchesTheReportSheet() {
        XCTAssertEqual(HostAppNativeRoleSheet.detentHeight, 520)
    }
}
