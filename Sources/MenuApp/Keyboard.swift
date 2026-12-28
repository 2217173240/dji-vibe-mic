@preconcurrency import ApplicationServices
import AppKit
import Carbon.HIToolbox
import RemoteCore

extension Shortcut {
    var keycaps: [String] {
        if standalone != nil {
            return [
                [
                    54: "右 ⌘", 55: "左 ⌘", 56: "左 ⇧", 58: "左 ⌥", 59: "左 ⌃",
                    60: "右 ⇧", 61: "右 ⌥", 62: "右 ⌃", 63: "fn",
                ][key] ?? "fn"
            ]
        }
        var caps: [String] = []
        if flags.contains(.maskControl) { caps.append("⌃") }
        if flags.contains(.maskAlternate) { caps.append("⌥") }
        if flags.contains(.maskShift) { caps.append("⇧") }
        if flags.contains(.maskCommand) { caps.append("⌘") }
        let symbols: [UInt16: String] = [
            36: "↩", 48: "⇥", 49: "空格", 51: "⌫", 53: "Esc", 64: "F17", 71: "Clear", 76: "⌤", 79: "F18", 80: "F19",
            90: "F20",
            96: "F5", 97: "F6", 98: "F7", 99: "F3", 100: "F8", 101: "F9", 103: "F11", 105: "F13", 106: "F16",
            107: "F14", 109: "F10", 111: "F12", 113: "F15", 114: "Help", 115: "↖", 116: "⇞", 117: "⌦",
            118: "F4", 119: "↘", 120: "F2", 121: "⇟", 122: "F1", 123: "←", 124: "→", 125: "↓", 126: "↑",
        ]
        return caps + [symbols[key] ?? translatedKey()]
    }

    /// VoiceOver should pronounce a shortcut even when its punctuation
    /// setting skips the modifier glyphs or the Return arrow.
    var spoken: String {
        let names: [Character: String] = [
            "⌃": "Control", "⌥": "Option", "⇧": "Shift", "⌘": "Command", "↩": "Return", "⌤": "Enter",
            "⇥": "Tab", "⌫": "Delete", "⌦": "向前删除", "↖": "Home", "↘": "End", "⇞": "上一页", "⇟": "下一页",
            "←": "向左", "→": "向右", "↓": "向下", "↑": "向上",
        ]
        return keycaps.map { cap in
            cap.map { names[$0] ?? String($0) }.joined()
        }.joined(separator: "，")
    }

    private func translatedKey() -> String {
        let fallback = "键 \(key)"
        guard let input = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
            let raw = TISGetInputSourceProperty(input, kTISPropertyUnicodeKeyLayoutData)
        else { return fallback }
        let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue()
        guard let bytes = CFDataGetBytePtr(data) else { return fallback }
        let layout = UnsafeRawPointer(bytes).assumingMemoryBound(to: UCKeyboardLayout.self)
        var state: UInt32 = 0
        var length = 0
        var result = [UniChar](repeating: 0, count: 8)
        let status = UCKeyTranslate(
            layout, key, UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
            OptionBits(kUCKeyTranslateNoDeadKeysMask), &state, result.count, &length, &result)
        guard status == noErr, length > 0 else { return fallback }
        return String(utf16CodeUnits: result, count: length).uppercased()
    }
}

/// This only holds object identities for one gesture. No value, selected text,
/// screen contents or clipboard is requested from any application.
struct Focus {
    let pid: pid_t
    let window: AXUIElement
    let element: AXUIElement

    // Counters only. No key codes or mouse coordinates are read. This also
    // catches focus changes in editors that expose a single shared AX element.
    private let inputStamp: [UInt32]
    private static func activity() -> [UInt32] {
        [CGEventType.leftMouseDown, .rightMouseDown, .otherMouseDown, .keyDown, .flagsChanged, .scrollWheel].map {
            CGEventSource.counterForEventType(.combinedSessionState, eventType: $0)
        }
    }

    static var allowed: Bool {
        #if compiler(>=6.4)
            if #available(macOS 27.3, *) {
                let scope = kAXTrustedCheckOptionTargetBundleIdentifier as String
                return AXIsProcessTrustedWithOptions([scope: kAXTrustedCheckTargetAllApplications] as CFDictionary)
                    || CGPreflightPostEventAccess()
            }
        #endif
        return AXIsProcessTrusted() || CGPreflightPostEventAccess()
    }

    static func request() {
        let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        var options: [String: Any] = [prompt: true]
        #if compiler(>=6.4)
            if #available(macOS 27.3, *) {
                options[kAXTrustedCheckOptionTargetBundleIdentifier as String] = kAXTrustedCheckTargetAllApplications
            }
        #endif
        _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
    }

    static func current() -> Focus? {
        guard allowed, !IsSecureEventInputEnabled(),
            let app = NSWorkspace.shared.frontmostApplication,
            app.processIdentifier != getpid(), !app.isTerminated,
            CGEventSource.flagsState(.combinedSessionState).intersection(Shortcut.mask.union(.maskSecondaryFn))
                .isEmpty
        else { return nil }
        let stamp = activity()
        let target = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(target, 0.04)
        var trustworthy = true
        func identity(_ name: String) -> AXUIElement? {
            var ref: CFTypeRef?
            let code = AXUIElementCopyAttributeValue(target, name as CFString, &ref)
            if code == .apiDisabled || code == .cannotComplete || code == .invalidUIElement {
                trustworthy = false
            }
            guard code == .success, let ref, CFGetTypeID(ref) == AXUIElementGetTypeID() else { return nil }
            return (ref as! AXUIElement)
        }
        let window = identity(kAXFocusedWindowAttribute)
        let element = identity(kAXFocusedUIElementAttribute)
        guard trustworthy, let window, let element, stamp == activity() else { return nil }
        return Focus(pid: app.processIdentifier, window: window, element: element, inputStamp: stamp)
    }

    /// Construct the entire chord before posting anything, including releases.
    static func events(for shortcut: Shortcut) -> [CGEvent] {
        guard let source = CGEventSource(stateID: .privateState) else { return [] }
        var sequence: [CGEvent] = []
        for step in shortcut.strokes {
            guard
                let event = CGEvent(
                    keyboardEventSource: source, virtualKey: step.key,
                    keyDown: step.pressed)
            else { return [] }
            if step.modifier { event.type = .flagsChanged }
            event.flags = step.flags
            sequence.append(event)
        }
        return sequence
    }

    func send(_ shortcut: Shortcut) -> Bool {
        guard let end = Self.current(), pid == end.pid, window == end.window, element == end.element,
            inputStamp == end.inputStamp
        else { return false }
        let sequence = Self.events(for: shortcut)
        guard !sequence.isEmpty, Self.activity() == inputStamp,
            NSWorkspace.shared.frontmostApplication?.processIdentifier == pid
        else { return false }
        for event in sequence { event.post(tap: .cghidEventTap) }
        return true
    }
}
