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
    /// Pitch Black (#000000) dark / System Grouped (#F2F2F7) light
    static let canvasMidnight = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.0, green: 0.0, blue: 0.0, alpha: 1.0)
            : UIColor(red: 242.0 / 255.0, green: 242.0 / 255.0, blue: 247.0 / 255.0, alpha: 1.0)
    })

    /// Charcoal Glass (#141416) dark / Crisp White (#FFFFFF) light
    static let surfaceGraphite = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 20.0 / 255.0, green: 20.0 / 255.0, blue: 22.0 / 255.0, alpha: 1.0)
            : UIColor(red: 255.0 / 255.0, green: 255.0 / 255.0, blue: 255.0 / 255.0, alpha: 1.0)
    })

    /// Raised Secondary Surface (#1C1C1E) dark / (#E5E5EA) light
    static let raisedSurface = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 28.0 / 255.0, green: 28.0 / 255.0, blue: 30.0 / 255.0, alpha: 1.0)
            : UIColor(red: 229.0 / 255.0, green: 229.0 / 255.0, blue: 234.0 / 255.0, alpha: 1.0)
    })

    static let textPrimary = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark ? .white : .black
    })

    static let textSecondary = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 142.0 / 255.0, green: 142.0 / 255.0, blue: 147.0 / 255.0, alpha: 1.0)
            : UIColor(red: 108.0 / 255.0, green: 108.0 / 255.0, blue: 112.0 / 255.0, alpha: 1.0)
    })

    static let textMuted = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 72.0 / 255.0, green: 72.0 / 255.0, blue: 74.0 / 255.0, alpha: 1.0)
            : UIColor(red: 174.0 / 255.0, green: 174.0 / 255.0, blue: 178.0 / 255.0, alpha: 1.0)
    })

    static let divider = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 1.0, alpha: 0.08)
            : UIColor(white: 0.0, alpha: 0.08)
    })

    static let cardBorder = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 1.0, alpha: 0.06)
            : UIColor(white: 0.0, alpha: 0.06)
    })

    static let accentBlue = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 10.0 / 255.0, green: 132.0 / 255.0, blue: 255.0 / 255.0, alpha: 1.0)
            : UIColor(red: 0.0 / 255.0, green: 122.0 / 255.0, blue: 255.0 / 255.0, alpha: 1.0)
    })

    static let workGreen = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 48.0 / 255.0, green: 209.0 / 255.0, blue: 88.0 / 255.0, alpha: 1.0)
            : UIColor(red: 52.0 / 255.0, green: 199.0 / 255.0, blue: 89.0 / 255.0, alpha: 1.0)
    })

    static let alertRed = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 255.0 / 255.0, green: 69.0 / 255.0, blue: 58.0 / 255.0, alpha: 1.0)
            : UIColor(red: 215.0 / 255.0, green: 0.0 / 255.0, blue: 21.0 / 255.0, alpha: 1.0)
    })

    static let screenGutter: CGFloat = 20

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
        let fontName: String
        switch weight {
        case .black, .heavy: fontName = "BarlowCondensed-Bold"
        case .bold: fontName = "BarlowSemiCondensed-Bold"
        case .semibold: fontName = "BarlowSemiCondensed-SemiBold"
        case .medium: fontName = "BarlowSemiCondensed-Medium"
        case .regular: fontName = "BarlowSemiCondensed-Regular"
        default: fontName = "BarlowSemiCondensed-Bold"
        }
        return Font.custom(fontName, size: size)
    }

    static func roundedMetricFont(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        ReportFontRegistration.registerFontsIfNeeded()
        let fontName: String
        switch weight {
        case .black, .heavy, .bold: fontName = "BarlowCondensed-Bold"
        case .semibold: fontName = "BarlowCondensed-SemiBold"
        default: fontName = "BarlowCondensed-Medium"
        }
        return Font.custom(fontName, size: size).monospacedDigit()
    }

    static func secondaryFont(size: CGFloat = 13, weight: Font.Weight = .regular) -> Font {
        ReportFontRegistration.registerFontsIfNeeded()
        let fontName: String
        switch weight {
        case .black, .heavy, .bold: fontName = "Inter-Bold"
        case .semibold: fontName = "Inter-SemiBold"
        case .medium: fontName = "Inter-Medium"
        case .regular: fontName = "Inter-Regular"
        default: fontName = "Inter-Regular"
        }
        return Font.custom(fontName, size: size)
    }

    static func telemetryFont(size: CGFloat = 12, weight: Font.Weight = .bold) -> Font {
        secondaryFont(size: size, weight: weight).monospacedDigit()
    }

    static func captionFont(size: CGFloat = 13, weight: Font.Weight = .regular) -> Font {
        secondaryFont(size: size, weight: weight)
    }
}
