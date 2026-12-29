import Foundation
import RemoteCore
import Testing
@testable import MenuApp

@Test func setupUsesTheDocumentedSettingsLink() {
    #expect(CodexSetup.settings.absoluteString == "codex://settings")
    #expect(CodexSetup.bundleID == "com.openai.codex")
    #expect(ProjectLinks.codex.fragment == "codex")
}

@Test func voiceRequiresAnUnambiguousSettingsSidebarInTheClientsLanguage() {
    let examples: [(String, [String])] = [
        ("Voice", ["General", "Appearance", "Notifications", "Keyboard shortcuts"]),
        ("语音", ["常规", "外观", "通知", "键盘快捷键"]),
        ("音声", ["一般", "外観", "通知", "キーボードショートカット"]),
        ("음성 스타일", ["일반", "테마 설정", "알림", "키보드 단축키"]),
    ]
    for (voice, siblings) in examples {
        var buttons = [""] + siblings.reversed() + [""]
        buttons.insert(voice, at: 2)
        #expect(CodexSetup.voiceIndex(in: buttons) == 2)
        #expect(CodexSetup.voiceIndex(in: [voice]) == nil)
        #expect(CodexSetup.voiceIndex(in: buttons + [voice]) == nil)
        #expect(CodexSetup.voiceIndex(in: buttons + [siblings[0]]) == nil)
        for missing in siblings {
            #expect(CodexSetup.voiceIndex(in: buttons.filter { $0 != missing }) == nil)
        }
        #expect(CodexSetup.voiceIndex(in: siblings + [voice + "…"]) == nil)
        for (other, _) in examples where other != voice {
            #expect(CodexSetup.voiceIndex(in: siblings + [other]) == nil)
            #expect(CodexSetup.voiceIndex(in: buttons + [other]) == nil)
        }
    }
    #expect(CodexSetup.voiceIndex(in: []) == nil)
}

@MainActor @Test func setupHintUsesTheActualShortcutAndDoesNotLaunchWithoutAnInput() throws {
    let domain = "setup.test." + UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let hub = Hub(defaults: defaults)
    #expect(hub.codexHint().contains("听写麦克风"))
    #expect(hub.codexHint().contains("⌃⌥D"))
    hub.save(Shortcut(96, [.maskShift, .maskCommand]), for: .dictate)
    #expect(hub.codexHint().contains("⇧⌘F5"))
    #expect(hub.codexHint(spoken: true).contains("Shift，Command，F5"))
    #expect(!hub.codexHint().contains("⌃⌥D"))
    hub.configureCodex()
    #expect(!hub.openingCodex && !hub.codexUnavailable)
}
