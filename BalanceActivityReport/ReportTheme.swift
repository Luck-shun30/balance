import CoreText
import Foundation
import SwiftUI
import UIKit

enum ReportFontRegistration {
    private static var didRegister = false

    static func registerFontsIfNeeded() {
        guard !didRegister else { return }
        didRegister = true

        let fontFiles = [
            "Barlow-Bold.ttf",
            "Barlow-SemiBold.ttf",
            "Barlow-Medium.ttf",
            "Barlow-Regular.ttf",
            "BarlowCondensed-Bold.ttf",
            "BarlowCondensed-SemiBold.ttf",
            "BarlowCondensed-Medium.ttf",
            "BarlowSemiCondensed-Bold.ttf",
            "BarlowSemiCondensed-SemiBold.ttf",
            "BarlowSemiCondensed-Medium.ttf",
            "BarlowSemiCondensed-Regular.ttf",
            "Inter-Bold.ttf",
            "Inter-SemiBold.ttf",
            "Inter-Medium.ttf",
            "Inter-Regular.ttf"
        ]

        let bundles = [Bundle.main, Bundle(for: BundleAnchor.self)]
        for bundle in bundles {
            for fontFile in fontFiles {
                let name = (fontFile as NSString).deletingPathExtension
                let ext = (fontFile as NSString).pathExtension
                if let url = bundle.url(forResource: name, withExtension: ext)
                    ?? bundle.url(forResource: name, withExtension: ext, subdirectory: "Resources/Fonts")
                    ?? bundle.url(forResource: name, withExtension: ext, subdirectory: "Fonts") {
                    var error: Unmanaged<CFError>?
                    CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error)
                }
            }
        }
    }

    private final class BundleAnchor {}
}

enum ReportBrandTheme {
    // Colour values live in `BalanceDesign`.
    static let canvasMidnight = BalanceDesign.ground
    static let surfaceGraphite = BalanceDesign.surface
    static let raisedSurface = BalanceDesign.raised
    static let textPrimary = BalanceDesign.ink
    static let textSecondary = BalanceDesign.ink2
    static let textMuted = BalanceDesign.ink3
    static let divider = BalanceDesign.rule
    static let cardBorder = BalanceDesign.rule
    /// There is no blue: text on a fill of this must use `BalanceDesign.onAction`.
    static let accentBlue = BalanceDesign.action
    static let workGreen = BalanceDesign.work
    static let alertRed = BalanceDesign.relax

    static let screenGutter: CGFloat = BalanceDesign.gutter

    /// The extension is its own process, so the host's title fonts do not reach
    /// its sheets. Mirrors `BrandTheme.applyNavigationTitleFonts`.
    static func applyNavigationTitleFonts() {
        ReportFontRegistration.registerFontsIfNeeded()
        guard let inline = UIFont(name: "BarlowSemiCondensed-Bold", size: 17) else { return }
        UINavigationBar.appearance().titleTextAttributes = [
            .font: UIFontMetrics(forTextStyle: .headline).scaledFont(for: inline)
        ]
    }

    /// App, site and category names in every report list.
    static var rowNameFont: Font { displayFont(size: AppRowMetrics.nameSize, weight: .semibold) }

    static func displayFont(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        ReportFontRegistration.registerFontsIfNeeded()
        return BalanceDesign.display(size: size, weight: weight)
    }

    static func roundedMetricFont(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        ReportFontRegistration.registerFontsIfNeeded()
        return BalanceDesign.number(size: size, weight: weight)
    }

    static func secondaryFont(size: CGFloat = 13, weight: Font.Weight = .regular) -> Font {
        BalanceDesign.text(size: size, weight: weight)
    }

    static func telemetryFont(size: CGFloat = 12, weight: Font.Weight = .bold) -> Font {
        secondaryFont(size: size, weight: weight).monospacedDigit()
    }

    static func captionFont(size: CGFloat = 13, weight: Font.Weight = .regular) -> Font {
        secondaryFont(size: size, weight: weight)
    }
}
