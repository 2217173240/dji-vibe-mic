import RadioFixtures
import RemoteCore
import Testing
@testable import MenuApp

/// Deterministic status reports, with unrelated host and transmitter epochs.
/// canSend stays false, so these tests never inspect another app or send keys.
@MainActor private final class Replay {
    private var host = 5_000
    private var device = 123_000
    private(set) var actions: [TapAction] = []
    private(set) var progress: [Int] = []
    private(set) var checks = 0
    private lazy var interaction = Interaction(now: { [unowned self] in self.host })
    private let pace: Pace

    init(_ pace: Pace = .normal, order: BeatOrder = .standard) {
        self.pace = pace
        interaction.setOrder(order)
        interaction.reset(pace)
        interaction.canSend = { [unowned self] in self.checks += 1; return false }
        interaction.onResult = { [unowned self] action, _ in self.actions.append(action) }
        interaction.onProgress = { [unowned self] count in
            if count > 0 { self.progress.append(count) }
        }
        reconnect()
    }

    func useDirectPress(_ enabled: Bool) { interaction.directDictation = { enabled ? .toggle : nil } }

    func reconnect() { interaction.reset(pace, changedDevice: true) }
    func cancel() { interaction.cancel() }

    func report(_ down: Bool = false, delay: Int = 0, hostStep: Int = 110, radioStep: Int = 110) {
        interaction.receive(.button(pressed: down, milliseconds: device), arrived: host - delay)
        host += hostStep
        device += radioStep
    }

    func receive(_ event: Radio.Signal, at time: Int) {
        host = 5_000 + time
        interaction.receive(event, arrived: host)
    }

    func gap() {
        interaction.receive(.discontinuity(milliseconds: device), arrived: host)
        host += 110
        device += 110
    }

    func idle(_ count: Int) { for _ in 0..<count { report() } }

    func choose(_ action: TapAction) {
        report(true)
        let timing = BeatTiming(pace: pace, bluetoothDelay: 550)
        let slot = timing.window(action)
        idle((slot.lowerBound + timing.slot / 2 + 550) / Clicks.reportMS - 1)
        report(true)
        idle(6)
    }

    func taps(_ count: Int, spacing: Int = 5) {
        for _ in 0..<count {
            report(true)
            idle(spacing - 1)
        }
        idle(14)
    }
}

@MainActor @Test func firstEligibleReportAfterReconnect() {
    for (pace, firstTick) in [(Pace.fast, 8), (.normal, 9), (.relaxed, 11)] {
        for action in BeatOrder.standard.actions {
            let replay = Replay(pace)
            replay.idle(firstTick)
            replay.choose(action)
            #expect(replay.actions == [action])
            #expect(replay.progress.first == 1)
        }
    }
}

@MainActor @Test func reconnectNeverReinterpretsTheTailOfABurst() {
    for (pace, firstTick) in [(Pace.fast, 8), (.normal, 9), (.relaxed, 11)] {
        for first in 0..<firstTick {
            for gap in 2...firstTick {
                for count in 1...5 {
                    let replay = Replay(pace)
                    replay.idle(first)
                    replay.taps(count, spacing: gap)
                    #expect(replay.actions.isEmpty && replay.progress.isEmpty && replay.checks == 0)
                    replay.choose(.dictate)
                    #expect(replay.actions == [.dictate])
                }
            }
        }
    }
}

@MainActor @Test func unreliableWarmupCannotArmSend() {
    let faults: [(Replay) -> Void] = [
        { $0.gap() }, { $0.report(true) }, { $0.report(delay: 170) },
        { $0.report(hostStep: 0, radioStep: 0) }, { $0.report(radioStep: -110) },
        { $0.report(radioStep: 220) }, { $0.report(hostStep: 300) },
        { $0.report(hostStep: -110) }, { $0.reconnect() },
    ]
    for fault in faults {
        let replay = Replay()
        replay.idle(8)
        fault(replay)
        replay.taps(2)
        #expect(replay.actions.isEmpty && replay.checks == 0)
        replay.choose(.dictate)
        #expect(replay.actions == [.dictate])
    }
    let replay = Replay()
    for _ in 0..<10 { replay.report(hostStep: 0) }
    replay.taps(2)
    #expect(replay.actions.isEmpty && replay.checks == 0)
}

@MainActor @Test func cancelBeforeReleasePreemptsSend() {
    for pace in Pace.allCases {
        let replay = Replay(pace)
        replay.idle(14)
        replay.report(true)
        let timing = BeatTiming(pace: pace, bluetoothDelay: 550)
        replay.idle((timing.window(.send).lowerBound + timing.slot / 2 + 550) / 110 - 1)
        replay.report(true)
        replay.cancel()
        replay.idle(30)
        #expect(replay.actions.isEmpty)
    }
}

@MainActor @Test func bothClocksMustConfirmAQuietWindow() {
    for elapsed in [989, 990, 991, 1030] {
        let replay = Replay()
        replay.idle(8)
        replay.report(hostStep: elapsed - 880)
        replay.choose(.dictate)
        #expect(replay.actions == (elapsed < 990 ? [] : [.dictate]))
    }
    let slow = Replay()
    for _ in 0..<8 { slow.report(hostStep: 125) }
    slow.taps(2)  // Host advanced 1000 ms, transmitter only 880 ms.
    #expect(slow.actions.isEmpty && slow.checks == 0)
}

@MainActor @Test func everyReconnectCutInASelectionIsSafe() {
    for pace in Pace.allCases {
        for gap in 2...((BeatTiming(pace: pace, bluetoothDelay: 550).duration + 550) / 110) {
            for cut in 0...gap + 2 {
                let replay = Replay(pace)
                replay.idle(14)
                for tick in 0...gap + 28 {
                    if tick == cut { replay.reconnect() }
                    replay.report(tick == 0 || tick == gap)
                }
                #expect(replay.actions.isEmpty)
            }
        }
    }
}

@MainActor @Test(arguments: BeatOrder.choices)
func firstSendThroughPacketDecoder(order: BeatOrder) {
    let timing = BeatTiming(pace: .normal, bluetoothDelay: 550, order: order)
    let midpoint = timing.window(.send).lowerBound + timing.slot / 2
    let confirm = 9 + (midpoint + timing.confirmationDelay) / Clicks.reportMS
    // A single missing frame or a whole lost report must never produce Send.
    for version in 0...2 {
        let stream = (0...46).flatMap { report($0 == 9 || $0 == confirm, version: version) }
        let bytes = packets(stream, group: 1)
        let packet = 132
        for lost in [0, 1, 22] {
            // Loss after the second idle report cannot revoke an already confirmed action.
            for start in 0...(confirm + 2) {
                var radio = Radio()
                let replay = Replay(order: order)
                for index in stream.indices {
                    if (start * 22..<(start * 22 + lost)).contains(index) { continue }
                    let offset = index * packet
                    radio.ingest(bytes.subdata(in: offset..<(offset + packet))) { event in
                        replay.receive(event, at: index * 5 - 105)
                    }
                }
                let expected: [TapAction] = lost == 0 ? [.send] : []
                #expect(replay.actions == expected)
            }
        }
    }
}

private enum Transition: CaseIterable {
    case pace, cancel, reconnectAfterCancel, reconnectFirst, repeated
}

@MainActor private extension Replay {
    func changePace(_ next: Pace, during transition: Transition) {
        switch transition {
        case .pace: interaction.reset(next)
        case .cancel:
            cancel()
            interaction.reset(next)
        case .reconnectAfterCancel:
            cancel()
            interaction.reset(next, changedDevice: true)
        case .reconnectFirst:
            reconnect()
            interaction.reset(next)
        case .repeated:
            cancel()
            interaction.reset(next)
            interaction.reset(next, changedDevice: true)
        }
    }

    func interruptedTriple(_ next: Pace, _ transition: Transition, second: Int, gap: Int, jitter: [Int]) {
        idle(14)
        let start = host
        report(true)
        host = start
        changePace(next, during: transition)
        for index in 1...(second + gap + 10) {
            host = start + index * Clicks.reportMS + jitter[index % jitter.count]
            report(index == second || index == second + gap)
        }
    }
}

/// Rebuilding recognizers can follow a settings change, cancellation or a
/// device change. Check every pace pair with independent host/device clocks.
@MainActor @Test(arguments: Pace.allCases, Pace.allCases)
func changingPaceDuringAnInterruptedTripleCannotSend(before: Pace, after: Pace) {
    let patterns = [
        [0], [0, 40, 0, -40], [0, 100, 0, -100], [0, -80, 80],
        [0, -100, -150, -50], [0, 160, 80],
    ]
    let tick = Clicks.reportMS
    for second in 2...(max(before.rawValue, after.rawValue) / tick) {
        for gap in 2...((BeatTiming(pace: after, bluetoothDelay: 550).duration + 550) / tick + 1) {
            for jitter in patterns {
                for transition in Transition.allCases {
                    let replay = Replay(before)
                    replay.interruptedTriple(after, transition, second: second, gap: gap, jitter: jitter)
                    #expect(!replay.actions.contains(.send), "\(transition), taps \(second) + \(gap), \(jitter)")
                    replay.idle(30)
                    replay.choose(.dictate)
                    #expect(replay.actions.last == .dictate)
                }
            }
        }
    }
}

/// A missing report or adjacent highs interrupt the recognizer internally.
/// By the time settings rebuild it there is no deadline left to cancel.
@MainActor @Test(arguments: Pace.allCases, Pace.allCases)
func resetPreservesRadioRejection(before: Pace, after: Pace) {
    for lost in [false, true] {
        let replay = Replay(before)
        replay.idle(14)
        replay.report(true)
        if lost { replay.gap() } else { replay.report(true) }
        replay.changePace(after, during: .pace)
        replay.idle(1)
        replay.taps(2)
        #expect(replay.actions.isEmpty)
        #expect(replay.checks == 1)
        replay.choose(.dictate)
        #expect(replay.actions == [.dictate])
    }
}

@MainActor @Test func practiceRequiresANewPhysicalPress() {
    final class Clock { var time = 5000 }
    for link in [Link.usb, .bluetooth] {
        for offset in [-2, -1, 0, 1] {
            let clock = Clock()
            let input = Interaction(now: { clock.time })
            defer { input.cancel() }
            var pulses = [Link]()
            input.onPhysicalPracticePress = { pulses.append($0) }
            input.canSend = { Issue.record("Practice checked shortcut access"); return false }
            clock.time = 7000
            input.practicing = true
            clock.time += 1
            let down = 7000 + offset
            if link == .usb {
                input.usb(true, at: down)
                clock.time = max(clock.time, down + 1)
                input.usb(false, at: down + 1)
            } else {
                // A queued idle can establish a baseline, never a press.
                for tick in -1...1 {
                    let time = down + tick * Clicks.reportMS
                    clock.time = max(clock.time, time)
                    input.receive(.button(pressed: tick == 0, milliseconds: time + 5000), arrived: time)
                }
            }
            #expect(pulses == (offset > 0 ? [link] : []), "\(link), offset \(offset)")
            #expect(input.isPending == (offset > 0))
        }
    }
}

@MainActor @Test func aSplitReportCannotVerifyAnOldPressInPractice() {
    final class Clock { var time = 5000 }
    // With five frames per packet, the pressed byte arrives at 5150,
    // the checked report at 5200 and its release at 5325.
    for entry in [5149, 5150, 5151, 5175, 5199, 5200] {
        let clock = Clock()
        let input = Interaction(now: { clock.time })
        defer { input.cancel() }
        var pulses: [Int] = []
        input.onPhysicalPracticePress = { _ in pulses.append(clock.time) }
        input.canSend = { Issue.record("Practice checked shortcut access"); return false }
        clock.time = entry
        input.practicing = true
        var radio = Radio()
        let stale = entry >= 5150
        let bytes = packets((0...21).flatMap { report($0 == 1 || (stale && $0 == 20)) })
        let width = 5 * 125 + 7
        for start in stride(from: 0, to: bytes.count, by: width) {
            let arrived = 5000 + start / width * 25
            clock.time = max(entry, arrived)
            radio.ingest(bytes[start..<min(start + width, bytes.count)], arrived: arrived) { event, buttonAt in
                input.receive(event, arrived: arrived, buttonAt: buttonAt)
            }
        }
        // Counting pulses alone can hide a stale press swallowing the fresh one.
        #expect(pulses == (stale ? [7400] : [5325]), "entry at \(entry)")
    }
}

@MainActor @Test func splitButtonAgeDoesNotShiftTheBeat() {
    final class Clock { var time = 4890 }
    for age in [169, 170] {
        let clock = Clock()
        let input = Interaction(now: { clock.time })
        defer { input.cancel() }
        var since: Int?
        var beat: Beat?
        input.onBeat = { beat = $0 }
        input.canSend = { true }
        input.captureFocus = { time, _ in since = time; return nil }
        input.receive(.button(pressed: false, milliseconds: 110), arrived: 4890, buttonAt: 4845)
        clock.time = 4955 + age
        input.receive(.button(pressed: true, milliseconds: 220), arrived: 5000, buttonAt: 4955)
        #expect(since == (age < 170 ? 4955 : nil))
        #expect(beat?.start == (age < 170 ? 5000 : nil))
    }
}

@MainActor @Test func delayedIdleTailDoesNotCancelAnInTimeConfirmation() {
    final class Clock { var time = 5000 }
    let clock = Clock()
    let input = Interaction(now: { clock.time })
    defer { input.cancel() }
    var actions: [TapAction] = []
    input.onResult = { action, _ in actions.append(action) }
    for tick in 0...25 {
        let time = 5000 + tick * Clicks.reportMS
        // An idle byte waits 183 ms for validation. The next report is
        // coalesced into the same callback. The actor takes only 2 ms.
        let arrived = time + (tick == 14 ? 116 : tick == 15 ? 6 : 0)
        let buttonAt = tick == 14 ? arrived - 183 : arrived
        clock.time = arrived + 2
        let event = Radio.Signal.button(pressed: tick == 1 || tick == 23, milliseconds: time)
        input.receive(event, arrived: arrived, buttonAt: buttonAt)
    }
    #expect(actions == [.send])
}

@MainActor @Test func delayedUSBReleaseAcrossPracticeExitLeavesTheNextPressUsable() {
    final class Clock { var time = 5000 }
    for queuedDown in [false, true] {
        let clock = Clock()
        let input = Interaction(now: { clock.time })
        defer { input.cancel() }
        input.practicing = true
        var beat: Beat?
        var checks = 0
        input.onBeat = { beat = $0 }
        input.canSend = { checks += 1; return false }
        input.onResult = { _, _ in Issue.record("Unexpected action") }
        clock.time = 5999
        if !queuedDown { input.usb(true, at: clock.time) }
        clock.time = 6000
        input.cancel()
        input.practicing = false
        clock.time = 6100
        if queuedDown { input.usb(true, at: 5999) }
        input.usb(false, at: 6001)
        #expect(checks == 0 && beat == nil && !input.isPending)
        clock.time = 6000 + Pace.normal.rawValue + Clicks.reportMS + 1
        input.usb(true, at: clock.time)
        clock.time += 1
        input.usb(false, at: clock.time)
        #expect(checks == 1 && input.isPending)
        #expect(beat?.armed == true && beat?.selection == nil)
    }
}

@MainActor @Test func queuedUSBPressCannotEscapePracticeOrABounceGuard() {
    final class Clock { var time = 5000 }
    for (practice, bounce) in [(true, false), (true, true), (false, true)] {
        for offset in [-169, -2, -1, 0, 1] {
            let clock = Clock()
            let input = Interaction(now: { clock.time })
            defer { input.cancel() }
            var checks = 0
            input.canSend = {
                checks += 1
                return false
            }
            input.practicing = practice
            if bounce {
                for (time, down) in [(6000, true), (6020, false), (6030, true), (6050, false)] {
                    clock.time = time
                    input.usb(down, at: time)
                }
            }
            // The bounce guard ends at 7020. A queued press may arrive
            // just after closing Practice or changing the beat order.
            clock.time = 7021
            if practice {
                input.cancel()
                input.practicing = false
            } else {
                input.setOrder(.legacy)
            }
            let prior = checks
            clock.time += max(0, offset)
            input.usb(true, at: 7021 + offset)
            #expect(checks - prior == (offset > 0 ? 1 : 0))
            #expect(input.isPending == (offset > 0))
        }
    }
}

@MainActor @Test(arguments: [false, true])
func queuedRadioPressCannotCrossAModeChange(leavingPractice: Bool) {
    final class Clock { var time = 5000 }
    let clock = Clock()
    let input = Interaction(now: { clock.time })
    input.practicing = leavingPractice
    var actions = [TapAction]()
    input.onResult = { action, _ in actions.append(action) }
    clock.time += 111
    input.directDictation = { .toggle }
    if leavingPractice {
        input.cancel()
        input.practicing = false
    } else {
        input.reset(.normal, changedMode: true)
    }
    // An idle report and a press are both waiting on the main actor.
    for tick in 0...19 {
        let arrived = 5000 + tick * 110
        clock.time = max(clock.time, arrived)
        input.receive(.button(pressed: tick == 1 || tick == 17, milliseconds: 110 * (tick + 1)), arrived: arrived)
        if tick == 3 { #expect(actions.isEmpty) }
    }
    #expect(actions == [.dictate])
}

@MainActor @Test func radioInterruptionsRequireQuietOnBothClocks() {
    for direct in [false, true] {
        for shift in [0, 1, 30] {
            let replay = Replay()
            replay.useDirectPress(direct)
            var radio = Radio()
            let ticks = 0...49
            let bytes = packets(ticks.flatMap { tick in
                var status = report(tick == 12 || tick == 23 || (!direct && tick == 46))
                if tick == 13 { status[9] ^= 1 }
                return status
            }, group: 1)
            let width = 132 * 22
            for tick in ticks {
                // The corrupt report and first idle arrive together. At tick
                // 23 the device has seen 990 ms of quiet, the host 990 - shift.
                let delay = tick == 13 ? 110 + shift : tick == 14 ? shift : 0
                let start = tick * width
                radio.ingest(bytes.subdata(in: start..<(start + width))) { signal in
                    replay.receive(signal, at: tick * 110 + delay)
                }
                if tick == 23 { #expect(replay.checks == (shift == 0 ? 2 : 1)) }
            }
            #expect(radio.interruptions == 1)
            let expected: [TapAction] = shift == 0 ? [direct ? .dictate : .send] : []
            #expect(replay.actions == expected)
        }
    }
}

@MainActor @Test func aSplitPressCannotOpenTheSelectorBeforeRadioRecovery() {
    final class Clock { var time = 5000 }
    let bytes = packets((0...49).flatMap { tick in
        var status = report(tick == 23 || tick == 46)
        if tick == 13 { status[9] ^= 1 }
        return status
    }, group: 1)
    // The corrupt report and the first verified idle arrive at 6540.
    // Processing the interruption at 6560 starts a 990 ms guard.
    for pressedAt in [7485, 7529, 7530, 7549, 7550, 7551] {
        let clock = Clock()
        let input = Interaction(now: { clock.time })
        defer { input.cancel() }
        var checks = 0
        var actions: [TapAction] = []
        input.canSend = { checks += 1; return false }
        input.onResult = { action, _ in actions.append(action) }
        var radio = Radio()
        func feed(_ range: Range<Int>, at arrived: Int) {
            clock.time = max(clock.time, arrived)
            radio.ingest(bytes[range], arrived: arrived) { event, buttonAt in
                input.receive(event, arrived: arrived, buttonAt: buttonAt)
            }
        }
        let eligible = pressedAt >= 7550
        let width = 22 * 132
        for tick in 0...49 {
            let start = tick * width
            if tick == 23 {
                let split = start + 13 * 132
                feed(start..<split, at: pressedAt)
                feed(split..<(start + width), at: 7560)
                #expect(checks == (eligible ? 1 : 0))
            } else {
                if tick == 13 { clock.time = 6560 }
                feed(start..<(start + width), at: tick == 13 ? 6540 : 5000 + tick * 110)
            }
        }
        #expect(radio.interruptions == 1)
        #expect(actions == (eligible ? [.send] : []))
        #expect(checks == 1) // If the first press was early, the second starts a fresh menu.
    }
}

@MainActor @Test func radioRecoveryComparesLikeForLikeWhenReportsAreSplit() {
    final class Clock { var time = 5000 }
    for pace in Pace.allCases {
        let ticks = pace.rawValue / Clicks.reportMS + 1
        for (idleTail, pressTail) in [(0, 1), (45, 46), (45, 45), (45, 44), (0, 0)] {
            let clock = Clock()
            let input = Interaction(now: { clock.time })
            defer { input.cancel() }
            input.practicing = true
            input.reset(pace)
            input.reset(pace, changedDevice: true)
            var pulses: [Int] = []
            input.canSend = { Issue.record("Practice checked shortcut access"); return false }
            input.onPhysicalPracticePress = { _ in pulses.append(clock.time) }
            let early = pressTail > idleTail
            let fresh = 2 * ticks + 1
            for tick in 0...(fresh + 1) {
                let arrived = 5200 + tick * Clicks.reportMS
                let down = tick == ticks || (early && tick == fresh)
                clock.time = arrived
                input.receive(.button(pressed: down, milliseconds: 110 + tick * Clicks.reportMS),
                              arrived: arrived, buttonAt: arrived - (tick == ticks ? pressTail : idleTail))
                if tick == ticks { #expect(input.isPending == !early) }
            }
            let accepted = early ? fresh : ticks
            #expect(pulses == [5200 + (accepted + 1) * Clicks.reportMS])
        }
    }
}

@MainActor @Test func rejectedRadioPressCannotUseQueuedIdleReports() {
    for adjacent in [true, false] {
        let replay = Replay()
        replay.idle(12)
        replay.report(true)
        if !adjacent { replay.report() }
        // A repeated high or an early confirmation interrupts selection.
        replay.report(true, hostStep: 0)
        replay.report(hostStep: 80)
        replay.idle(8)
        replay.report(true)
        #expect(replay.checks == 1)
        replay.idle(10)
        replay.choose(.dictate)
        #expect(replay.actions == [.dictate])
    }
}

@MainActor @Test func lateEdgeAcrossReconnectCancelsANewerUSBPress() {
    final class Clock { var time = 5000 }
    let clock = Clock()
    let input = Interaction(now: { clock.time })
    defer { input.cancel() }
    input.reset(.normal, changedDevice: true)
    clock.time = 5991
    input.usb(true, at: 5991)
    clock.time = 5992
    input.usb(false, at: 5992)
    #expect(input.isPending)
    clock.time = 5995
    input.usb(true, at: 5989)
    #expect(!input.isPending)
}

/// A confirmation can be fully on time on all three report clocks while
/// its button byte already proves that the user pressed before the beat.
@MainActor @Test func bluetoothConfirmationCannotPredateItsVisibleBeat() {
    final class Clock { var time = 4700 }
    let data = packets((0..<20).flatMap { report($0 == 1 || $0 == 16) })
    let packetSize = 3 + 5 * 125 + 3 + 1
    for order in [BeatOrder.standard, .legacy] {
        for offset in [-1, 0, 1] {
            let clock = Clock()
            let input = Interaction(now: { clock.time })
            defer { input.cancel() }
            input.setOrder(order)
            input.setBluetoothDelay(5)
            var beat: Beat?
            var results: [TapAction] = []
            var pressed: [Int] = []
            input.onBeat = { beat = $0 }
            input.onResult = { action, _ in results.append(action) }
            var radio = Radio()
            for (packet, base) in stride(from: 0, to: data.count, by: packetSize).enumerated() {
                // Wake completes at 5000. Deliver the next 50 packets at
                // 24 ms intervals before resuming the nominal 25 ms cadence.
                clock.time = 5000 + (packet - 8) * 25 - min(50, max(0, packet - 8))
                if packet == 72 { clock.time += offset }
                radio.ingest(data[base..<(base + packetSize)], arrived: clock.time) { signal, buttonAt in
                    if case .button(true, _) = signal { pressed.append(buttonAt ?? -1) }
                    input.receive(signal, arrived: clock.time, buttonAt: buttonAt)
                }
                // The button byte is here. The report completes at 6600.
                if packet == 72 {
                    #expect(beat?.selection == nil)
                    #expect(beat?.active(at: clock.time) == (offset < 0 ? nil : order.actions[1]))
                }
            }
            #expect(radio.validReports == 20)
            #expect(pressed == [4950, 6550 + offset])
            #expect(results == (offset < 0 ? [] : [order.actions[1]]))
        }
    }
}
