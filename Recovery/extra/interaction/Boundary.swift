import Foundation
import RemoteCore
import Testing
@testable import MenuApp

@MainActor private final class ModeProbe {
    var now = 4000
    var shutter = Shutter()
    var captures = 0
    var pulses = 0
    var beat: Beat?
    var results = [TapAction]()
    var direct = false
    let pace: Pace
    let exit: Bool
    let switched = 7000
    var quiet: Int { pace.rawValue + Clicks.reportMS }
    lazy var input = Interaction(now: { [unowned self] in now })

    init(_ pace: Pace, exitPractice: Bool) {
        self.pace = pace
        self.exit = exitPractice
        input.reset(pace)
        input.practicing = exitPractice
        input.reset(pace, changedDevice: true)
        input.canSend = { [unowned self] in captures += 1; return false }
        input.onBeat = { [unowned self] in beat = $0 }
        input.selectorVisible = { [unowned self] in beat != nil }
        input.onPhysicalPracticePress = { [unowned self] _ in pulses += 1 }
        input.onResult = { [unowned self] result, _ in results.append(result) }
        input.directDictation = { [unowned self] in direct ? .toggle : nil }
    }
    func switchMode() {
        now = switched
        if exit {
            input.cancel()
            input.practicing = false
        } else {
            direct = true
            input.reset(pace, changedMode: true)
        }
        captures = 0
        #expect(pulses == 0 && results.isEmpty && !input.isPending && beat == nil)
    }
    func hid(_ stamp: Int, down: Bool, lag: Int = 0) {
        now = max(now, stamp + lag)
        if let edge = shutter.edge(page: 12, usage: 233, pressed: down) {
            input.usb(edge, at: stamp)
        }
    }
    func signal(_ stamp: Int, down: Bool = false, lag: Int = 0) {
        now = max(now, stamp + lag)
        input.receive(.button(pressed: down, milliseconds: stamp + 24000), arrived: stamp)
    }
}

@MainActor @Test func delayedDownAndUpAcrossModeUSB() async throws {
    var count = 0
    for pace in Pace.allCases {
        for exit in [false, true] {
            for held in [false, true] {
                for shift in held ? [-1, 0, 1] : [-1, 0] {
                    for lag in [2, 169] {
                        count += 1
                        let run = ModeProbe(pace, exitPractice: exit)
                        defer { run.input.cancel() }
                        let t = run.switched + shift
                        let label = "\(pace) exit=\(exit) held=\(held) t=\(shift) lag=\(lag)"
                        if held { run.hid(t - 2, down: true) }
                        run.switchMode()
                        if held { run.hid(t, down: false, lag: lag) }
                        else {
                            run.hid(t, down: true, lag: lag)
                            run.hid(t+1, down: false, lag: lag-1)
                        }
                        #expect(run.captures == 0 && run.results.isEmpty && run.pulses == 0 && !run.input.isPending, "\(label)")
                        let fresh = (held ? run.switched : t) + run.quiet + 1
                        run.hid(fresh, down: true)
                        run.hid(fresh+1, down: false)
                        #expect(run.captures == 1 && run.input.isPending, "\(label)")
                        #expect((run.beat != nil) == exit, "\(label)")
                        if exit {
                            run.hid(fresh+750, down: true)
                            run.hid(fresh+751, down: false)
                        }
                        run.now += 128
                        for _ in 0..<200 where run.input.isPending { try await Task.sleep(for: .milliseconds(1)) }
                        #expect(run.results == [.dictate] && !run.input.isPending, "\(label)")
                    }
                }
            }
        }
    }
    print("USB old then fresh", count)
}

@MainActor @Test func delayedDownAndUpAcrossModeRadio() {
    var count = 0
    for pace in Pace.allCases {
        for exit in [false, true] {
            for held in [false, true] {
                for shift in held ? [-1, 0, 1] : [-1, 0] {
                    for lag in [2, 169] {
                        count += 1
                        let run = ModeProbe(pace, exitPractice: exit)
                        defer { run.input.cancel() }
                        let t = run.switched + shift
                        let label = "\(pace) exit=\(exit) held=\(held) t=\(shift) lag=\(lag)"
                        for tick in -20 ... -1 { run.signal(t+tick*110, down: held && tick == -1) }
                        run.switchMode()
                        run.signal(t, down: !held, lag: lag)
                        let firstIdle = shift > 0 ? t : t+110
                        let earliest = max(firstIdle, shift > 0 ? run.switched : t+lag) + run.quiet
                        let offset = (earliest - t + 109) / 110
                        for tick in 1..<offset { run.signal(t+tick*110) }
                        #expect(run.captures == 0 && run.results.isEmpty && run.pulses == 0 && !run.input.isPending, "\(label)")
                        let fresh = t + offset * 110
                        run.signal(fresh, down: true)
                        #expect(run.captures == 1 && run.input.isPending, "\(label)")
                        #expect((run.beat != nil) == exit, "\(label)")
                        for tick in 1...17 { run.signal(fresh+tick*110, down: exit && tick == 14) }
                        #expect(run.results == [.dictate] && !run.input.isPending, "\(label)")
                    }
                }
            }
        }
    }
    print("BT old then fresh", count)
}
