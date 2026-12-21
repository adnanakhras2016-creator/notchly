import SwiftUI

/// Arabic (right to left) or English (left to right). Chosen in Settings and
/// read at launch; with no choice the system's first language decides.
enum AppLanguage {
    static let key = "general.language"

    static var code: String {
        if let saved = UserDefaults.standard.string(forKey: key), ["ar", "en"].contains(saved) { return saved }
        return (Locale.preferredLanguages.first ?? "ar").hasPrefix("en") ? "en" : "ar"
    }
    static var isArabic: Bool { code == "ar" }
    static var direction: LayoutDirection { isArabic ? .rightToLeft : .leftToRight }
    /// Western digits in both languages.
    static var locale: Locale { Locale(identifier: isArabic ? "ar-u-nu-latn" : "en-u-nu-latn") }

    /// Takes effect at the next launch, when the bundle picks its strings.
    static func set(_ code: String) {
        UserDefaults.standard.set(code, forKey: key)
        UserDefaults.standard.set([code], forKey: "AppleLanguages")
    }
}
