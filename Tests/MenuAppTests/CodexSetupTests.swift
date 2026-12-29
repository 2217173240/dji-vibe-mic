import AppKit
import RemoteCore
import Testing
@testable import MenuApp

@MainActor @Test func setupUsesOnlyTheSettingsHomepage() {
    #expect(CodexSetup.settings.absoluteString == "codex://settings")
    #expect(CodexSetup.bundleID == "com.openai.codex")
    #expect(ProjectLinks.codex.fragment == "codex")
}

@MainActor @Test func noDeviceNeedsNeitherShortcutAccessNorAConnectionForPractice() throws {
    let domain = "guide.test." + UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let hub = Hub(defaults: defaults)
    hub.prepareControls()
    #expect(!hub.showsShortcutAccess)
    #expect(!hub.accessibility)
    #expect(hub.diagnosticSummary.contains("inactive/"))
    hub.section = .practice
    hub.tap()
    #expect(!hub.showsShortcutAccess)
    hub.paused = true
    #expect(!hub.showsShortcutAccess)
    #expect(!hub.showingGuide)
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
    #expect(!hub.showingGuide)
}

#if DEBUG
    @MainActor @Test func guideUsesOneNonactivatingWindowWithLocalFallback() {
        _ = NSApplication.shared
        var closed = 0
        let guide = CodexSetup(shortcut: .standard(.dictate)) { closed += 1 }
        let panel = guide.preview(examples: false)
        #expect(panel.styleMask.contains(.nonactivatingPanel))
        #expect(!panel.hidesOnDeactivate)
        #expect(panel.isMovableByWindowBackground)
        #expect(panel.level == .floating)
        #expect(panel.styleMask.contains(.closable))
        #expect(panel.frame.width > 300 && panel.frame.width < 430)
        #expect(panel.frame.height > 250 && panel.frame.height < 500)
        let width = panel.frame.width
        let examples = guide.preview(examples: true)
        #expect(examples === panel)
        #expect(examples.frame.width > width)
        let offline = guide.preview(examples: false, unavailable: true)
        #expect(offline === panel && offline.frame.width == width)
        #expect(!panel.isVisible)
        guide.close()
        #expect(closed == 1)
    }
#endif
