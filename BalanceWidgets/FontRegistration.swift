import CoreText
import Foundation
import UIKit

public enum FontRegistration {
    private static var didRegister = false

    public static func registerFontsIfNeeded() {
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

        let bundles = [Bundle.main, Bundle(for: DummyClass.self)]
        for bundle in bundles {
            for fontFile in fontFiles {
                let name = (fontFile as NSString).deletingPathExtension
                let ext = (fontFile as NSString).pathExtension
                if let url = bundle.url(forResource: name, withExtension: ext) {
                    var error: Unmanaged<CFError>?
                    CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error)
                }
            }
        }
    }

    private final class DummyClass {}
}
