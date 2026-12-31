@MainActor @Test(arguments: [Link.usb, .bluetooth], [-1, 0])
func queuedPressCannotVerifyPractice(source: Link, offset: Int) {
    final class Clock { var time = 5000 }
    let clock = Clock()
    let input = Interaction(now: { clock.time })
    defer { input.cancel() }
    input.practicing = true
    var pulses = [Link]()
    input.onPhysicalPracticePress = { pulses.append($0) }
    input.canSend = { Issue.record("Practice checked shortcut access"); return false }
    // A queued press straddles entry. A later, fresh press must still register.
    for tick in -1...11 {
        let stamp = 5000 + offset + tick * 110
        clock.time = max(5001, stamp)
        let pressed = tick == 0 || tick == 10
        if source == .bluetooth {
            input.receive(.button(pressed: pressed, milliseconds: 8000 + tick * 110), arrived: stamp)
        } else if [0, 1, 10, 11].contains(tick) {
            input.usb(pressed, at: stamp)
        }
        if tick == 1 { #expect(pulses.isEmpty && !input.isPending) }
    }
    #expect(pulses == [source])
}
