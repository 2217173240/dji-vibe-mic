import Foundation

nonisolated enum ProjectLinks {
    static let repository = "https://github.com/Misakago/dji-vibe-mic"
    static var compatibility: URL { URL(string: repository + "/issues/5")! }
    static func guide(_ language: String?) -> URL {
        let page =
            switch language {
            case "zh-Hans": "/blob/main/README.zh-Hans.md"
            case "zh-Hant": "/blob/main/README.zh-Hant.md"
            case "ja": "/blob/main/README.ja.md"
            case "ko": "/blob/main/README.ko.md"
            default: ""
            }
        return URL(string: repository + page)!
    }
    @MainActor private static var page: URL { guide(AppLanguage.shared.code) }
    @MainActor static var migrate: URL { URL(string: page.absoluteString + "#install")! }
    static func notes(_ version: StableVersion) -> URL {
        URL(string: repository + "/releases/tag/v" + version.description)!
    }
    @MainActor static var repair: URL { URL(string: page.absoluteString + "#repair")! }
    @MainActor static var codex: URL { URL(string: page.absoluteString + "#codex")! }
}
