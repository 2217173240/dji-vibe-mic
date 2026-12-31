import Testing
import RemoteCore
@testable import MenuApp

@MainActor @Test func queuedFirstUSBCannotVerifyAnExperimentalReceiverBeforePractice() {
    final class Clock { var now = 5000 }
    for offset in [-168, -2, -1, 0, 1] {
        let clock = Clock()
        let input = Interaction(now: { clock.now })
        defer { input.cancel() }
        var pulses = 0
        input.onPhysicalPracticePress = { source in
            if source == .usb { pulses += 1 }
        }
        input.reset(.normal, changedDevice: true)
        clock.now = 7000
        input.cancel()
        input.practicing = true
        clock.now = 7001
        input.usb(true, at: 7000 + offset)
        clock.now = max(clock.now, 7001 + offset)
        input.usb(false, at: 7001 + offset)
        print("ENTRY initial offset=\(offset) pulses=\(pulses)")
        if offset <= 0 { #expect(pulses == 0, "offset=\(offset)") }
        if offset > 0 { #expect(pulses == 1, "offset=\(offset)") }
    }
}

@MainActor @Test func oldRadioDownBeforePracticeDoesNotCreatePulse() {
    final class Clock { var now = 5000 }
    for shift in [-2, -1, 0, 1] {
        let clock = Clock()
        let input = Interaction(now: { clock.now })
        defer { input.cancel() }
        var pulses = 0
        input.onPhysicalPracticePress = { source in if source == .bluetooth { pulses += 1 } }
        input.reset(.normal, changedDevice: true)
        for i in -16 ... -2 {
            let stamp = 7000 + shift + i * 110
            clock.now = stamp
            input.receive(.button(pressed: false, milliseconds: 32_000 + i*110), arrived: stamp)
        }
        clock.now = 7000
        input.cancel()
        input.practicing = true
        for i in -1 ... 1 {
            let stamp = 7000 + shift + i * 110
            clock.now = max(7001, stamp)
            input.receive(.button(pressed: i == 0, milliseconds: 32_000 + i*110), arrived: stamp)
        }
        print("ENTRY BT offset=\(shift) pulses=\(pulses)")
        if shift <= 0 { #expect(pulses == 0, "shift=\(shift)") }
        if shift > 0 { #expect(pulses == 1, "shift=\(shift)") }
    }
}
