import Foundation
import Testing
import RemoteCore
@testable import MenuApp

@MainActor @Test func entryReplay() {
    final class Clock { var t = 5000 }
    let strict = ProcessInfo.processInfo.environment["STRICT"] == "1"
    var usb = 0, usbSame = 0, bt = 0, btSame = 0, freshUSB = 0, freshBT = 0, usbTrials = 0, btTrials = 0
    for p in Pace.allCases { for direct in [false, true] {
        for lag in 0...171 { for duration in [0, 1, 90, 169, 170, 699, 700] {
            let clock = Clock()
            let input = Interaction(now: { clock.t })
            var pulses = 0
            input.reset(p)
            input.directDictation = { direct ? .toggle : nil }
            input.canSend = { fatalError("Preview asked for keyboard access") }
            input.onPhysicalPracticePress = { source in precondition(source == .usb); pulses += 1 }
            input.onResult = { _, _ in fatalError("Unexpected action") }
            input.practicing = true
            let stamp = 5000 - lag
            clock.t += 1
            input.usb(true, at: stamp)
            clock.t = max(clock.t, stamp + duration)
            input.usb(false, at: stamp + duration)
            usb += pulses
            if lag == 0 { usbSame += pulses }
            usbTrials += 1
            precondition(pulses == (!strict && lag + 1 < 170 && duration < 700 ? 1 : 0))
            input.cancel()
        }}
        for lag in 0...171 {
            let clock = Clock()
            let input = Interaction(now: { clock.t })
            var pulses = 0
            input.reset(p)
            input.directDictation = { direct ? .toggle : nil }
            input.canSend = { fatalError("Preview asked for keyboard access") }
            input.onPhysicalPracticePress = { source in precondition(source == .bluetooth); pulses += 1 }
            input.onResult = { _, _ in fatalError("Unexpected action") }
            input.practicing = true
            // Freshness must be tested at the earlier baseline as well as the queued press.
            for tick in -1...1 {
                let arrival = 5000 - lag + tick * 110
                clock.t = max(5001, arrival)
                input.receive(.button(pressed: tick == 0, milliseconds: 80_000 + tick * 110), arrived: arrival)
            }
            bt += pulses
            if lag == 0 { btSame += pulses }
            btTrials += 1
            precondition(pulses == (!strict && lag + 111 < 170 ? 1 : 0))
            input.cancel()
        }
        for source in [Link.usb, .bluetooth] {
            let clock = Clock()
            let input = Interaction(now: { clock.t })
            input.reset(p)
            input.directDictation = { direct ? .toggle : nil }
            input.canSend = { fatalError("Preview asked for keyboard access") }
            input.onPhysicalPracticePress = { source in
                if source == .usb { freshUSB += 1 } else { freshBT += 1 }
            }
            input.practicing = true
            if source == .usb {
                clock.t = 5001
                input.usb(true, at: 5001)
                clock.t = 5002
                input.usb(false, at: 5002)
            } else {
                for tick in 0...2 {
                    clock.t = 5001 + tick * 110
                    input.receive(.button(pressed: tick == 1, milliseconds: 80_000 + tick * 110), arrived: clock.t)
                }
            }
            input.cancel()
        }
    }}
    #expect(freshUSB == 6 && freshBT == 6)
    print("strict=\(strict) queuedUSB=\(usb)/\(usbTrials) sameUSB=\(usbSame) queuedBT=\(bt)/\(btTrials) sameBT=\(btSame) freshUSB=\(freshUSB)/6 freshBT=\(freshBT)/6")
}

@MainActor @Test func queuedIdleMayPrimeTheFirstFreshPress() {
    final class Clock { var t = 5000 }
    var trials = 0, accepted = 0
    for p in Pace.allCases { for lead in 1...110 { for lag in [0, 1, 59, 60, 169, 170] {
        let clock = Clock()
        let input = Interaction(now: { clock.t })
        input.reset(p)
        input.practicing = true
        var pulses = 0
        input.onPhysicalPracticePress = { source in precondition(source == .bluetooth); pulses += 1 }
        input.canSend = { fatalError("Practice requested access") }
        let stamp = 5000 + lead
        // The first idle is timestamped at or before entry. The press is strictly newer.
        for tick in -1...1 {
            let arrival = stamp + tick * 110
            clock.t = max(stamp + lag, arrival)
            input.receive(.button(pressed: tick == 0, milliseconds: 8000 + tick * 110), arrived: arrival)
        }
        precondition(pulses == (lag + 110 < 170 ? 1 : 0))
        trials += 1
        accepted += pulses
        input.cancel()
    }}}
    print("earlierIdleFreshPress=\(trials) acceptedAfterFreshBaseline=\(accepted) expiredBaselineRejected=\(trials - accepted)")
}
