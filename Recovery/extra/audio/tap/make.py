from pathlib import Path
i=Path('after/Sources/MenuApp/Interaction.swift').read_text()
k=Path('after/Sources/MenuApp/Keyboard.swift').read_text()
b=Path('after/Sources/MenuApp/BeatTimeline.swift').read_text()
prefix='''
import Foundation
import RemoteCore
typealias CGWindowID = UInt32
typealias CGEvent = FakeEvent
enum CGEventType { case leftMouseDown, rightMouseDown, otherMouseDown, keyDown, keyUp, flagsChanged, scrollWheel }
enum DeliveryStatus { case window, posted, interrupted, denied, activity, secure, expired }
struct DictationSession:Equatable { let client:Int }
final class FakeEvent { let val:Int;init(_ val:Int){self.val=val} }
struct Shortcut { let standalone:Bool?=true;let doubleTap=true }
nonisolated func uptimeMS()->Int {0}
struct Focus {
    let pid:pid_t
    let window:CGWindowID
    let inputStamp:[UInt32]
    private static let interactions:[CGEventType]=[.leftMouseDown,.rightMouseDown,.otherMouseDown,.keyDown,.keyUp,.flagsChanged,.scrollWheel]
    static func current(since:Int?,blocked:(DeliveryStatus)->Void)->Focus? {nil}
    static func events(for shortcut:Shortcut)->[CGEvent] { (1...4).map(FakeEvent.init) }
    struct Playback {
        var now:@MainActor ()->Int
        var sleep:@MainActor (Int) async->Void
        var current:@MainActor ((DeliveryStatus)->Void)->Focus?
        var authorized:@MainActor ()->Bool = {true}
        var secureInput:@MainActor ()->Bool = {false}
        var activity:@MainActor ()->[UInt32] = {[0,0,0,0,0,0,0]}
        var frontmostPID:@MainActor ()->pid_t? = {5}
        var modifiersEmpty:@MainActor ()->Bool = {true}
        var foregroundWindow:@MainActor (pid_t)->CGWindowID? = {_ in 6}
        var post:@MainActor (CGEvent)->Void
    }
    private static func postRelease(_ event: CGEvent, using post: (@MainActor (CGEvent) -> Void)?) { post!(event) }
'''
part = prefix + k[k.index('    static let doubleTapDelays'):k.index('    struct Playback {')] + k[k.index('    private static func finishDoubleTap('):k.index('    /// Only the settings window')] + k[k.index('    func blockedReason(at end:') :].replace('playback: Playback = .live','playback: Playback')
Path('tap/Focus.swift').write_text(part)
Path('tap/Interaction.swift').write_text(i)
Path('tap/BeatTimeline.swift').write_text(b)
