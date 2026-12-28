import Foundation

nonisolated enum ProjectLinks {
    static let repository = "https://github.com/Misakago/dji-vibe-mic"
    static let migrate = URL(string: repository + "#install")!
    static func notes(_ version: StableVersion) -> URL {
        URL(string: repository + "/releases/tag/v" + version.description)!
    }
    static let repair = URL(string: repository + "#repair")!
}
