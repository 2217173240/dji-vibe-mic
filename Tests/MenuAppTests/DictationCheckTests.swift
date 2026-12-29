import AppKit
import RemoteCore
import Testing
@testable import MenuApp

@MainActor @Test func dictationCheckNeverInjectsAnEditOrBareKey() {
    #expect(DictationCheck.canAutomate(.standard(.dictate)))
    #expect(DictationCheck.canAutomate(Shortcut(1, [.maskControl, .maskAlternate])))
    for shortcut in [Shortcut.standard(.send), .standard(.undo), Shortcut(36, [.maskAlternate, .maskControl]),
                     Shortcut(63), Shortcut(12, .maskCommand), Shortcut(51), Shortcut(2)] {
        #expect(!DictationCheck.canAutomate(shortcut))
    }
}

@MainActor @Test func unrelatedCaptureAndWindowAloneDoNotConfirmCodex() {
    #expect(!DictationSample(bar: nil, input: .idle, running: false).busy)
    for sample in [
        DictationSample(bar: nil, input: .virtual, running: true),
        DictationSample(bar: nil, input: .other, running: false),
        DictationSample(bar: 7, input: .idle, running: false),
        DictationSample(bar: 7, input: .idle, running: true),
        DictationSample(bar: 7, input: .virtual, running: false),
        DictationSample(bar: 7, input: .ambiguous, running: true),
        DictationSample(bar: 7, input: .other, running: true),
    ] {
        #expect(sample.busy)
        var evidence = DictationEvidence()
        for _ in 0...2 {
            #expect(evidence.observe(sample) == true)
            evidence.wrote(0.5)
        }
        #expect(!evidence.reading && !evidence.passed && evidence.writes == 0)
        #expect(!evidence.mayStop(now: sample, automatic: true, uninterrupted: true))
    }
}

@MainActor @Test func onlyFreshSignalDuringConfirmedCapturePasses() {
    var evidence = DictationEvidence()
    let live = DictationSample(bar: 42, input: .virtual, running: true)
    evidence.wrote(0.5)
    #expect(evidence.observe(live) == true)
    evidence.wrote(0.5)
    #expect(!evidence.reading)
    #expect(evidence.observe(live) == true)
    #expect(evidence.reading && evidence.writes == 0 && !evidence.signal)
    evidence.wrote(.nan)
    evidence.wrote(0.4)
    evidence.wrote(0)
    evidence.wrote(0.2)
    #expect(!evidence.signal && evidence.writes == 3)
    evidence.wrote(0.4)
    #expect(evidence.passed)
    #expect(evidence.mayStop(now: live, automatic: true, uninterrupted: true))
    #expect(!evidence.mayStop(now: live, automatic: false, uninterrupted: true))
    #expect(!evidence.mayStop(now: live, automatic: true, uninterrupted: false))
    for stale in [
        DictationSample(bar: 42, input: .idle, running: false),
        DictationSample(bar: 42, input: .other, running: true),
        DictationSample(bar: nil, input: .virtual, running: true),
        DictationSample(bar: 43, input: .virtual, running: true),
    ] {
        #expect(evidence.observe(stale) == false)
        #expect(!evidence.mayStop(now: stale, automatic: true, uninterrupted: true))
    }
}

@MainActor @Test func codexBarMustBeAtTheBottomOfItsOwnScreen() {
    let screen = CGRect(x: -1440, y: 0, width: 1440, height: 900)
    let visible = CGRect(x: -1440, y: 40, width: 1440, height: 830)
    let bar = CGRect(x: -1080, y: 664, width: 720, height: 180)
    #expect(BeatPlacement.capsule(bar, visible: visible, screen: screen, top: 900) != nil)
    for wrong in [bar.offsetBy(dx: 90, dy: 0), bar.offsetBy(dx: 0, dy: -200),
                  CGRect(x: -918, y: 816, width: 397, height: 28)] {
        #expect(BeatPlacement.capsule(wrong, visible: visible, screen: screen, top: 900) == nil)
    }
}
