import AppKit
@preconcurrency import ApplicationServices
import Security

/// A user-initiated trip to Settings. No observation of the dictation client
/// during normal use, and no automation of the microphone or shortcut fields.
nonisolated enum CodexSetup {
    static let bundleID = "com.openai.codex"
    static let settings = URL(string: "codex://settings")!

    @MainActor static func open() async -> Bool {
        let workspace = NSWorkspace.shared
        guard let url = workspace.urlForApplication(withBundleIdentifier: bundleID) else { return false }
        let stamp = Focus.activity()
        let deadline = ContinuousClock.now + .seconds(5)
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.promptsUserIfNeeded = false
        guard let app = try? await workspace.open([settings], withApplicationAt: url, configuration: configuration),
            app.bundleIdentifier == bundleID, !app.isTerminated
        else { return false }
        // The documented link ends at Settings. Going one step further is
        // optional and must never trigger a new Accessibility permission prompt.
        if authorized, !Task.isCancelled {
            await selectVoice(pid: app.processIdentifier, stamp: stamp, deadline: deadline)
        }
        return true
    }

    private static var authorized: Bool {
        #if DVM_SDK_27_3 || (SWIFT_PACKAGE && compiler(>=6.4.4))
            if #available(macOS 27.3, *) {
                return AXIsProcessTrustedWithOptions(
                    [kAXTrustedCheckOptionTargetBundleIdentifier as String: bundleID] as CFDictionary)
            }
        #endif
        return AXIsProcessTrusted()
    }

    private static func officialClient(_ pid: pid_t) -> Bool {
        let attributes = [kSecGuestAttributePid as String: pid] as CFDictionary
        let rule =
            #"anchor apple generic and identifier "com.openai.codex" and certificate leaf[subject.OU] = "2DC432GLL2""#
        var code: SecCode?
        var requirement: SecRequirement?
        guard pid > 0,
            SecCodeCopyGuestWithAttributes(nil, attributes, [], &code) == errSecSuccess, let code,
            SecRequirementCreateWithString(rule as CFString, [], &requirement) == errSecSuccess, let requirement
        else { return false }
        return SecCodeCheckValidity(code, [], requirement) == errSecSuccess
    }

    // Match the client's UI language, which may differ from this app's.
    // A standalone "Voice" button could start a conversation. Require a
    // unique navigation item with the other settings buttons as siblings.
    private static let siblings = [
        "Voice": ["General", "Appearance", "Notifications", "Keyboard shortcuts"],
        "语音": ["常规", "外观", "通知", "键盘快捷键"],
        "音声": ["一般", "外観", "通知", "キーボードショートカット"],
        "음성 스타일": ["일반", "테마 설정", "알림", "키보드 단축키"],
    ]

    static func voiceIndex(in buttons: [String]) -> Int? {
        let voices = buttons.indices.filter { siblings[buttons[$0]] != nil }
        guard voices.count == 1, let index = voices.first, let labels = siblings[buttons[index]],
            labels.allSatisfy({ name in buttons.filter { $0 == name }.count == 1 })
        else { return nil }
        return index
    }

    @concurrent private static func selectVoice(
        pid: pid_t, stamp: [UInt32], deadline: ContinuousClock.Instant
    ) async {
        guard officialClient(pid) else { return }
        let app = AXUIElementCreateApplication(pid)
        let enhanced = "AXEnhancedUserInterface"
        var requestedTree = false
        defer {
            // Chromium can return an AX error even after applying the
            // temporary flag. Balance only our request, never an existing one.
            if requestedTree {
                AXUIElementSetAttributeValue(app, enhanced as CFString, kCFBooleanFalse)
            }
        }
        func current() -> Bool {
            !Task.isCancelled && .now < deadline && stamp == Focus.activity()
                && read(app, kAXFrontmostAttribute) as? Bool == true
        }

        // A cold start can finish opening the URL before the first window
        // is ready. Once there is a focused window, never follow a switch.
        var initialWindow: AXUIElement?
        for delay in [0, 120, 180, 250, 350, 450, 500, 550, 600, 650] {
            if delay > 0 {
                do { try await Task.sleep(for: .milliseconds(delay)) } catch { return }
            }
            guard !Task.isCancelled, .now < deadline, stamp == Focus.activity() else { return }
            guard current(), let window = focusedWindow(app) else {
                if initialWindow != nil { return }
                continue
            }
            if let initialWindow, initialWindow != window { return }
            initialWindow = window
            var tree = Sidebar(deadline: deadline)
            tree.visit(window)
            guard tree.complete, current() else { return }
            if let (button, title) = tree.target {
                var owner: pid_t = 0
                guard AXUIElementGetPid(button, &owner) == .success, owner == pid,
                    read(button, kAXEnabledAttribute) as? Bool == true,
                    read(button, kAXTitleAttribute) as? String == title,
                    focusedWindow(app) == window, current()
                else { return }
                // Even an AX timeout can mean the action was delivered.
                AXUIElementPerformAction(button, kAXPressAction as CFString)
                return
            }
            if !tree.webArea, !requestedTree, read(app, enhanced) as? Bool == false {
                requestedTree = true
                AXUIElementSetAttributeValue(app, enhanced as CFString, kCFBooleanTrue)
            }
        }
    }

    private static func read(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        AXUIElementSetMessagingTimeout(element, 0.12)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value
    }

    private static func focusedWindow(_ app: AXUIElement) -> AXUIElement? {
        guard let value = read(app, kAXFocusedWindowAttribute), CFGetTypeID(value) == AXUIElementGetTypeID()
        else { return nil }
        return (value as! AXUIElement)
    }

    /// Only walk structural containers. Don't request the text or value of
    /// any field, list, heading or message.
    private struct Sidebar {
        let deadline: ContinuousClock.Instant
        var remaining = 240
        var complete = true
        var webArea = false
        var target: (AXUIElement, String)?

        mutating func visit(_ element: AXUIElement, depth: Int = 0, web: Bool = false) {
            guard complete, !Task.isCancelled, .now < deadline, depth < 28 else { complete = false; return }
            AXUIElementSetMessagingTimeout(element, 0.12)
            let attribute = kAXChildrenAttribute as CFString
            var count = 0
            let result = AXUIElementGetAttributeValueCount(element, attribute, &count)
            if result == .attributeUnsupported || result == .noValue { return }
            guard result == .success, (0...min(64, remaining)).contains(count) else { complete = false; return }
            // Asking for index zero in an empty Chromium container is an
            // illegal AX request, even while its web view is still loading.
            guard count > 0 else { return }
            var values: CFArray?
            guard AXUIElementCopyAttributeValues(element, attribute, 0, count, &values) == .success,
                let children = values as? [AXUIElement], children.count == count
            else { complete = false; return }
            remaining -= count
            var buttons: [AXUIElement] = []
            for child in children {
                guard complete, !Task.isCancelled, .now < deadline else { complete = false; return }
                switch read(child, kAXRoleAttribute) as? String {
                case "AXGroup", "AXScrollArea": visit(child, depth: depth + 1, web: web)
                case "AXWebArea":
                    webArea = true
                    visit(child, depth: depth + 1, web: true)
                case "AXButton" where web: buttons.append(child)
                default: break
                }
            }
            guard complete, buttons.count >= 5 else { return }
            var labels: [String] = []
            for button in buttons {
                guard .now < deadline, !Task.isCancelled else { complete = false; return }
                labels.append(read(button, kAXTitleAttribute) as? String ?? "")
            }
            guard let index = voiceIndex(in: labels) else { return }
            guard target == nil else { complete = false; return }
            target = (buttons[index], labels[index])
        }
    }
}
