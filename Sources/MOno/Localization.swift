import Foundation

enum Language: String, CaseIterable {
    case system = ""
    case fr, en, de, es, it

    /// Each language is listed under its own name, recognizable whatever the
    /// displayed language.
    var label: String {
        switch self {
        case .system: L("language.system")
        case .fr: "Français"
        case .en: "English"
        case .de: "Deutsch"
        case .es: "Español"
        case .it: "Italiano"
        }
    }
}

/// The choice is stored in the app's AppleLanguages key, the one System
/// Settings > Language & Region > Applications also uses: both stay in sync,
/// and AppKit's own panels follow on the next launch.
enum Localization {
    private static let key = "AppleLanguages"
    private static var code = resolveCode()
    private static var bundle = makeBundle()

    private static var override: [String]? {
        Bundle.main.bundleIdentifier
            .flatMap { UserDefaults.standard.persistentDomain(forName: $0) }?[key] as? [String]
    }

    static var selected: Language {
        guard let code = override?.first?.split(separator: "-").first else { return .system }
        return Language(rawValue: String(code)) ?? .system
    }

    static func select(_ language: Language) {
        if language == .system {
            UserDefaults.standard.removeObject(forKey: key)
        } else {
            UserDefaults.standard.set([language.rawValue], forKey: key)
        }
        code = resolveCode()
        bundle = makeBundle()
    }

    static var isGerman: Bool { code == "de" }

    /// Displayed language, combined with the Mac's region.
    static var locale: Locale {
        var c = Locale.Components(locale: .current)
        c.languageComponents = Locale.Language.Components(identifier: code)
        c.languageComponents.region = Locale.current.region
        return Locale(components: c)
    }

    static func string(_ key: String) -> String { bundle.localizedString(forKey: key, value: nil, table: nil) }

    private static func resolveCode() -> String {
        // Read from the global domain: Locale.preferredLanguages would still
        // contain the app's previous choice.
        let system = CFPreferencesCopyValue(key as CFString, kCFPreferencesAnyApplication,
                                            kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as? [String]
        let preferences = override ?? system ?? Locale.preferredLanguages
        return Bundle.preferredLocalizations(from: Bundle.main.localizations, forPreferences: preferences).first ?? "en"
    }

    private static func makeBundle() -> Bundle {
        Bundle.main.path(forResource: code, ofType: "lproj").flatMap(Bundle.init(path:)) ?? .main
    }
}

func L(_ key: String) -> String { Localization.string(key) }
