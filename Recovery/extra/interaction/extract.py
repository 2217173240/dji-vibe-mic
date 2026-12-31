from pathlib import Path
import sys, re
src = testsrc = Path('tree')
app = src/'Sources/MenuApp'
tests = testsrc/'Tests/MenuAppTests'
script = (src/'Scripts/test-core-linux.sh').read_text()
Path('Package.swift').write_text(script.split('cat > "$stage/Package.swift" <<\'SWIFT\'\n', 1)[1].split('\nSWIFT\n', 1)[0])
def out(path, text):
    path = Path(path)
    if not path.exists() or path.read_text() != text: path.write_text(text)
def cut(s, a, b):
    i = s.index(a)
    return s[i:s.index(b, i)] + '\n}\n'
dc = (app/'DictationCheck.swift').read_text()
bg = (app/'Beat.swift').read_text()
ca = (app/'Calibration.swift').read_text()
ps = (app/'DeviceStatus.swift').read_text()
tm = (app/'StreamWorker.swift').read_text()
from pathlib import Path
keyboard = Path('Sources/MenuApp/Keyboard.swift').read_text()
def excerpt(begin, end):
    i = keyboard.index(begin)
    return keyboard[i:keyboard.index(end, i)]
pre = '''import Foundation
nonisolated func uptimeMS() -> Int { Int(ProcessInfo.processInfo.systemUptime * 1000) }
enum DeliveryStatus: Equatable { case window, activity, secure, denied, expired, interrupted, posted }
import RemoteCore
import Observation
typealias AudioDeviceID = UInt32
let kCGNullWindowID: UInt32 = 0
let kAudioObjectUnknown: UInt32 = 0
extension DictationSession {
    init(id: Int) {
        self.init(client: 8, device: 9, sample: DictationSample(bar: UInt32(id), input: .virtual, running: true))!
    }
}
enum CGEventType { case leftMouseDown, rightMouseDown, otherMouseDown, keyDown, keyUp, flagsChanged, scrollWheel }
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
swift = pre + excerpt('struct Focus {', '    static func activity()') + stub
swift += excerpt('    static let doubleTapDelays', '    struct Playback {') + playback
swift += excerpt('    private static func postRelease', '    /// Only the settings window')
swift += excerpt('    func blockedReason(at end:', '\n}\n') + '\n}\n'
swift += cut(ps, 'enum CodexInput {','    static func inspect(')
swift += cut(dc, 'struct DictationSample {','    static func read(')
swift += cut(dc, 'struct DictationSession: Equatable {','    static func current(')
swift += cut(bg, 'struct BeatHighlight {','\n}')
swift += ca[ca.index('@Observable\nfinal class Calibration {'):]
out('Replay/Platform.swift',swift)
groups = {
    'BeatTests': '''beatUsesDeviceEdgesAndCannotCommitAnAction clocksMustAgreeBeforeConfirmingSend
        displayAndSelectorShareEveryBoundary heldWakeAndConfirmedChoiceNeverSweepToAnotherAction
        hiddenSelectorOrLateMainQueueCanNeverConfirmSend usbConfirmsOnlyTheSelectedActionAfterRelease
        bluetoothUsesSameTimingInsideAndOutsidePractice practiceDelayDoesNotAffectUSBOrScreenTaps
        bluetoothPracticeNeverReplaysLateSelections lostSelectorAfterConfirmationCannotSend
        visualAndPhysicalSlotsFollowOrder highlightCrossesBothGapsWithoutChangingSelection
        anUnarmedOrConfirmedBeatCannotSlideToAnotherAction''',
    'InteractionTests': '''supportedBluetoothTransmitterNames offlinePracticeRemainsIsolated
        usbCancelDuringSendConfirmation switchingTransportsDropsPendingSequence timeoutsNeverPlayBackActions
        reconnectionAtTheTailOfATriple staleFirstPressCannotBecomeDouble validButBackloggedBluetoothCannotSend
        cancelThenResetCannotTurnTailOfTripleIntoSend usbResetPreservesRejectionAfterBounce''',
    'SinglePressTests': '''ButtonRun directPressRequiresReleaseAndIdleAndNeverOpensSelector
        directPressCannotSurviveAmbiguity directUSBAndPreviewNeverIssueAnEditingAction diagnosticsRequireAllIdleEvidence
        liveSession onePressStopsOnlyTheOriginalCapture captureEndingBetweenReportsCancelsEvenIfTheWindowIsReused
        startingDictationWhileTheMenuIsUpCancelsPendingActions
        aPressDuringDictationCannotConfirmAnOlderSendEvenIfCaptureEndsBeforeRelease
        aWithheldStopDoesNotBlockTheNextAttempt aSlowSessionCheckCannotDeliverALateToggle
        repeatedStopsDoNotToggleALingeringBarOrBlockANewCapture usbStopRechecksTheSessionAfterRelease''',
    'CalibrationTests': '''CalibrationRun calibrationChecksThePressByteEvenWhenTheReportIsFresh calibrationCannotUseAConfirmationBeforeItsTargetLitUp calibrationUsesIndependentChecksThenWaitsForTimeout
        calibrationRejectsFaultsAndUnverifiedActions personalizedTimingIsIdenticalInNormalAndPractice
        calibrationKeepsTheTimelineInsideTheSession''',
}
for name, ids in groups.items():
    code = (tests/(name+'.swift')).read_text()
    body = 'import Foundation\nimport Testing\nimport RemoteCore\n@testable import MenuApp\n'
    for ident in ids.split():
        # Preserve the entire original top-level test/helper, including @Test(arguments: ...).
        match = re.search(r'^@(?:MainActor|Test)[^\n]*(?:\n)?(?:func |class )'+ident+r'\b', code, flags=re.M)
        if match is None: raise RuntimeError(ident)
        start = match.start()
        body += '\n' + code[start:code.index('\n}',start)+2]+'\n'
    out('ReplayTests/'+name+'.swift',body)
    print(name, body.count('@Test'), flush=True)
    for ident in ids.split():
        match = re.search(r'^@(?:MainActor|Test)[^\n]*(?:\n)?(?:func |class )'+ident+r'\b', body, flags=re.M)
        snippet = body[match.start():body.index('\n}',match.start())+2]
        assert snippet in code, ident
for part in ['Interaction','BeatTimeline']:
    out('Replay/'+part+'.swift', (app/(part+'.swift')).read_text())
for part in ['ReceiverPracticeTests','ReconnectTests']:
    path = Path('ReplayTests/'+part+'.swift')
    if not path.exists(): path.symlink_to((tests/(part+'.swift')).resolve())
for part in ['Boundary','Entry','Delayed']:
    out('ReplayTests/'+part+'.swift', (Path(__file__).resolve().parent/(part+'.swift')).read_text())
assert 'guard stillValid, !Task.isCancelled else {' in swift
assert 'let stillValid = validateSecondTap()' in swift
assert 'var value = 4999' in Path('ReplayTests/BeatTests.swift').read_text()
assert 'var time = 889' in Path('ReplayTests/BeatTests.swift').read_text()
assert 'observed <= practiceStartedAt' in Path('Replay/Interaction.swift').read_text()
assert 'time <= practiceStartedAt' in Path('Replay/Interaction.swift').read_text()
