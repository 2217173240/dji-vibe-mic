import Foundation
import Observation

/// Keep the override local to this app. System prompts and the HAL device
/// name are managed by macOS and must not follow this preference.
@Observable
final class AppLanguage {
    enum Choice: String, CaseIterable {
        case system, english = "en", chinese = "zh-Hans", traditionalChinese = "zh-Hant", japanese = "ja", korean = "ko"

        var name: String {
            switch self {
            case .system: localized("跟随系统")
            case .english: "English"
            case .chinese: "简体中文"
            case .traditionalChinese: "繁體中文"
            case .japanese: "日本語"
            case .korean: "한국어"
            }
        }
    }

    static let shared = AppLanguage()
    private let defaults: UserDefaults
    private let resources: Bundle
    private let translations: [Choice: Bundle]
    private static let key = "interfaceLanguage"

    var choice: Choice {
        didSet {
            if choice == .system { defaults.removeObject(forKey: Self.key) }
            else { defaults.set(choice.rawValue, forKey: Self.key) }
        }
    }

    init(defaults: UserDefaults = .standard, resources: Bundle = .main) {
        self.defaults = defaults
        self.resources = resources
        var bundles = [Choice: Bundle]()
        for option in Choice.allCases where option != .system {
            if let url = resources.url(forResource: option.rawValue, withExtension: "lproj") {
                bundles[option] = Bundle(url: url)
            }
        }
        translations = bundles
        choice = Choice(rawValue: defaults.string(forKey: Self.key) ?? "") ?? .system
    }

    var code: String {
        choice == .system ? (resources.preferredLocalizations.first ?? "en") : choice.rawValue
    }

    var locale: Locale { Locale(identifier: code) }

    var bundle: Bundle { translations[choice] ?? resources }
}

// SwiftUI resolves string literals through its locale environment. AppKit,
// computed labels and accessibility announcements need the same translation.
func localized(_ key: String.LocalizationValue, comment: StaticString? = nil) -> String {
    let language = AppLanguage.shared
    return String(localized: key, bundle: language.bundle, locale: language.locale, comment: comment)
}

func localizedKey(_ key: String) -> String {
    AppLanguage.shared.bundle.localizedString(forKey: key, value: nil, table: nil)
}
