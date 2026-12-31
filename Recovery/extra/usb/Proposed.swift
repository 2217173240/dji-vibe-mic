@MainActor @Test(arguments: Pace.allCases)
func crossingUSBReleaseCannotConfirmANewChoice(pace: Pace) {
    final class Clock { var time = 5000 }
    for leavingPractice in [false, true] {
        for held in [false, true] {
            let clock = Clock()
            let input = Interaction(now: { clock.time })
            defer { input.cancel() }
            input.reset(pace)
            input.practicing = leavingPractice
            input.directDictation = { .toggle }
            var beat: Beat?
            input.onBeat = { beat = $0 }
            input.onResult = { _, _ in Issue.record("Unexpected action across a mode change") }
            if held { input.usb(true, at: 5000) }
            clock.time = 5001
            input.directDictation = { nil }
            if leavingPractice {
                input.cancel()
                input.practicing = false
            } else {
                input.reset(pace, changedMode: true)
            }
            clock.time = 5002
            if !held { input.usb(true, at: 5001) }
            input.usb(false, at: 5002)
            #expect(!input.isPending && beat == nil)

            let start = 5001 + pace.rawValue + Clicks.reportMS + 1
            for down in [start, start + pace.window(.send).lowerBound] {
                clock.time = down
                input.usb(true, at: down)
                clock.time += 1
                input.usb(false, at: clock.time)
                #expect(beat?.start == start && beat?.armed == true)
            }
            #expect(beat?.selection == .send)
        }
    }
}
