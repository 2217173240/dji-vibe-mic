from pathlib import Path
src = (Path(__import__('sys').argv[1])/'Sources/MenuApp/Keyboard.swift').read_text()
def excerpt(begin, end):
    i = src.index(begin)
    return src[i:src.index(end, i)]
pre = '''import Foundation
nonisolated func uptimeMS() -> Int { Int(ProcessInfo.processInfo.systemUptime * 1000) }
enum DeliveryStatus: Equatable { case window, activity, secure, denied, expired, interrupted, posted }
struct DictationSession: Equatable { let id: Int }
nonisolated enum CGEventType { case leftMouseDown, rightMouseDown, otherMouseDown, keyDown, keyUp, flagsChanged, scrollWheel }
typealias CGWindowID = UInt32
final class CGEvent {
    let name: String
    var timestamp: UInt64 = 0
    init(_ name: String) { self.name = name }
    enum Destination { case cghidEventTap }
    func post(tap: Destination) { fatalError("No production keyboard in replay") }
}
func mach_absolute_time() -> UInt64 { fatalError("No system clock") }
struct Shortcut {
    let standalone: Int? = 63
    let doubleTap = true
}
'''
stub = '''
    static func current(since: Int?, blocked: (DeliveryStatus) -> Void) -> Focus? {
        fatalError("No production focus access in replay")
    }
    static func events(for shortcut: Shortcut) -> [CGEvent] {
        ["d1", "u1", "d2", "u2"].map(CGEvent.init)
    }
'''
playback = '''
    struct Playback {
        var now: @MainActor () -> Int
        var sleep: @MainActor (Int) async -> Void
        var current: @MainActor ((DeliveryStatus) -> Void) -> Focus?
        var authorized: @MainActor () -> Bool
        var secureInput: @MainActor () -> Bool
        var activity: @MainActor () -> [UInt32]
        var frontmostPID: @MainActor () -> pid_t?
        var modifiersEmpty: @MainActor () -> Bool
        var foregroundWindow: @MainActor (pid_t) -> CGWindowID?
        var post: @MainActor (CGEvent) -> Void
        static var live: Playback { fatalError("Real delivery is not permitted in this test") }
    }
'''
out = pre + excerpt('struct Focus {', '    static func activity()') + stub
out += excerpt('    static let doubleTapDelays', '    struct Playback {') + playback
out += excerpt('    private static func postRelease', '    /// Only the settings window')
out += excerpt('    func blockedReason(at end:', '\n}\n') + '\n}\n'
Path('Replay/Platform.swift').write_text(out)
