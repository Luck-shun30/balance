import XCTest
@testable import Balance

final class AppNamingTests: XCTestCase {
    func testRealDisplayNamesAreNeverAltered() {
        for name in ["YouTube", "iTerm", "macOS", "VS Code", "Visual Studio Code", "cmux", "Booking.com",
                     "Node.js", "T-Mobile", "1Password", "Things 3", "iMovie", "eBay", "Final Cut Pro",
                     "Someone's MacBook Air"] {
            XCTAssertEqual(AppNameResolver.resolve(displayName: name, bundleIdentifier: "com.acme.other"), name)
        }
    }

    func testResolution() {
        let cases: [(name: String?, bundle: String?, expected: String)] = [
            (nil, "com.microsoft.VSCode", "VS Code"),
            (nil, "com.apple.dt.Xcode", "Xcode"),
            (nil, "com.todesktop.230313mzl4w4u92", "Cursor"),
            (nil, "com.anthropic.claudefordesktop", "Claude"),
            (nil, "com.tinyspeck.slackmacgap", "Slack"),
            (nil, "com.cmuxterm.app", "cmux"),
            (nil, "com.googlecode.iterm2", "iTerm"),
            (nil, "com.google.Chrome.helper.renderer", "Google Chrome"),
            ("com.spotify.client", nil, "Spotify"),
            ("VisualStudioCode", nil, "Visual Studio Code"),
            ("Google_Chrome", nil, "Google Chrome"),
            ("Slack Helper (Renderer)", nil, "Slack"),
            ("Raycast.app", nil, "Raycast"),
            (nil, "com.acme.SuperEditor", "Super Editor"),
            (nil, "com.acme.my-cool_tool.mac", "My Cool Tool"),
            (nil, "ABCDE12345.com.acme.PhotoBooth.helper", "Photo Booth"),
            (nil, "com.acme.MyYouTubeViewer", "My YouTube Viewer"),
            (nil, "com.acme.HTMLEditor", "HTML Editor"),
            (nil, "com.acme.Painter2024", "Painter 2024"),
            (nil, "com.nvidia.gfnpc.mall", "GeForce NOW")
        ]
        for c in cases {
            XCTAssertEqual(
                AppNameResolver.resolve(displayName: c.name, bundleIdentifier: c.bundle), c.expected,
                "\(c.name ?? "nil") / \(c.bundle ?? "nil")"
            )
        }
    }

    func testUnreadableValuesFallBack() {
        for raw in ["", "3F2504E0-4F89-11D3-9A0C-0305E82C3301", "9f86d081884c7d65",
                    "com.acme.9f86d081884c7d65", "token.fc.app.0a1b2c3d4e5f6071"] {
            XCTAssertNil(AppNameResolver.resolve(displayName: nil, bundleIdentifier: raw), raw)
            XCTAssertEqual(AppNameResolver.displayName(raw), "App", raw)
        }
    }

    func testHostFriendlyNameUsesResolver() {
        XCTAssertEqual(ClassificationSearch.friendlyName("com.freebuff.desktop"), "Freebuff")
        XCTAssertEqual(ClassificationSearch.friendlyName("YouTube"), "YouTube")
    }

    /// Saved tags are keyed by these strings. The expected hints are what the previous
    /// build produced, even where the name now shown differs.
    func testStableKeyInputsAreUnchanged() {
        func hint(_ name: String?, _ bundle: String?, category: String? = "Productivity") -> String {
            AppNameResolver.legacyNameHint(
                displayName: name, bundleIdentifier: bundle, categoryName: category, deviceLabel: "Mac"
            )
        }
        XCTAssertEqual(hint("VisualStudioCode", nil), "VisualStudioCode")
        XCTAssertEqual(hint("com.microsoft.VSCode", nil), "VSCode")
        XCTAssertEqual(hint(nil, "com.tinyspeck.slackmacgap"), "Slackmacgap")
        XCTAssertEqual(hint(nil, "com.spotify.client"), "Spotify")
        XCTAssertEqual(hint(nil, "notion.id"), "notion.id")
        XCTAssertEqual(hint(nil, nil), "Productivity (Mac)")
        XCTAssertEqual(hint(nil, nil, category: nil), "Mac App")

        // SHA-256 prefix of "VisualStudioCode", not of the shown "Visual Studio Code".
        XCTAssertEqual(
            AppNameResolver.externalKey(prefix: "app", identifier: hint("VisualStudioCode", nil)),
            "token.ext.app.f0c6338183a551de"
        )
    }
}
