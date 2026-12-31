import Foundation
import RemoteCore
import Testing
@testable import MenuApp

@MainActor private final class PlaybackCase {
    enum Fault: CaseIterable { case none, ended, changedMode, disconnect, changedSession, reused, activity, stall, toggleEnded, revoked }
    let fault: Fault
    let step: Int
    var now = 5_000
    var session: DictationSession? = .init(id: 1)
    var events = [String]()
    var status = [DeliveryStatus]()
    var sleeps = 0
    var permission = true
    var front = Int32(5)
    let snapshot = Focus(pid: 5, window: 8, inputStamp: Array(repeating: 0, count: 7))
    lazy var input = Interaction(now: { [unowned self] in now })
    init(_ fault: Fault, step: Int) {
        self.fault = fault
        self.step = step
        input.reset(.normal, changedDevice: true)
        input.directDictation = { [unowned self] in self.fault == .toggleEnded ? .toggle : session.map(Interaction.DirectPress.stop) }
        input.canSend = { [unowned self] in permission }
        input.captureFocus = { [unowned self] _, _ in snapshot }
        input.onResult = { [unowned self] action, focus in
            #expect(action == .dictate)
            #expect(focus != nil)
            focus?.send(Shortcut(), playback: playback()) { [unowned self] result in
                status.append(result)
                if result == .posted { input.didPost() } else { input.didFailDelivery() }
            }
        }
    }
    func playback() -> Focus.Playback {
        Focus.Playback(
            now: { self.now },
            sleep: { ms in
                self.now += ms
                self.sleeps += 1
                if self.sleeps == self.step {
                    switch self.fault {
                    case .none: break
                    case .reused:
                        self.input.captureEnded()
                    case .ended, .toggleEnded:
                        self.session = nil
                        self.input.captureEnded()
                    case .changedMode:
                        self.input.reset(.normal, changedMode: true)
                    case .disconnect:
                        self.input.reset(.normal, changedDevice: true)
                    case .changedSession:
                        self.session = .init(id: 2)
                    case .activity: self.front = 6
                    case .stall: self.now += 220
                    case .revoked: self.permission = false
                    }
                }
            },
            current: { _ in self.snapshot },
            authorized: { self.permission }, secureInput: { false },
            activity: { self.snapshot.inputStamp }, frontmostPID: { self.front },
            modifiersEmpty: { true }, foregroundWindow: { _ in self.snapshot.window },
            post: { self.events.append($0.name) })
    }
    func trigger() {
        for tick in 0...14 {
            now = 5_000 + tick * 110
            input.receive(.button(pressed: tick == 12, milliseconds: tick * 110 + 42_000), arrived: now)
        }
    }
}

@MainActor @Test func stopDoubleModifierMustNotOutliveItsSession() async throws {
    for fault in PlaybackCase.Fault.allCases {
        for step in [1,2,3] {
            if step == 3 && ![.ended,.changedSession,.reused,.none,.toggleEnded].contains(fault) { continue }
            let r = PlaybackCase(fault, step: step)
            defer { r.input.cancel() }
            r.trigger()
            #expect(r.events == ["d1"])
            for _ in 0..<100 where r.status.isEmpty { await Task.yield() }
            let label = "\(fault)-\(step)"
            print("DELIVERY \(label) \(r.events) \(r.status)")
            if fault == .none || fault == .toggleEnded || step == 3 {
                #expect(r.events == ["d1","u1","d2","u2"], "\(label)")
                #expect(r.status == [.posted], "\(label)")
            } else {
                #expect(r.events == ["d1","u1"], "\(label)")
                #expect(r.status == [fault == .activity ? .window : (fault == .revoked ? .denied : .interrupted)], "\(label)")
            }
        }
    }
}

@MainActor @Test func interruptedStopAllowsRetryButPostedStopDeduplicates() async throws {
    for fault in [PlaybackCase.Fault.none, .ended, .changedSession, .reused] {
        let r = PlaybackCase(fault, step: 2)
        defer { r.input.cancel() }
        r.trigger()
        for _ in 0..<100 where r.status.isEmpty { await Task.yield() }
        #expect(r.status.count == 1)
        r.session = .init(id: 1)
        for tick in 15...22 {
            let arrived = 5000 + tick * 110
            r.now = max(r.now, arrived)
            r.input.receive(.button(pressed: tick == 20, milliseconds: tick*110+42000), arrived: arrived)
        }
        for _ in 0..<100 { await Task.yield() }
        print("RETRY \(fault) \(r.events) \(r.status)")
        if fault == .none { #expect(r.status == [.posted]) }
        else {
            #expect(r.events == ["d1","u1", "d1","u1","d2","u2"])
            #expect(r.status == [.interrupted, .posted])
        }
    }
}

@MainActor @Test func menuSendRecheckedRightBeforeDoubleTapCommit() async {
    enum Fault: CaseIterable { case none, noAccess, captureStarted, stalled99, stalled100, cancellationDuringCheck }
    for fault in Fault.allCases {
        let r = PlaybackCase(.none, step: 2)
        defer { r.input.cancel() }
        r.input.directDictation = { [unowned r] in
            guard r.sleeps == 2 else { return nil }
            switch fault {
            case .none, .noAccess: return nil
            case .captureStarted: return .stop(.init(id: 3))
            case .stalled99: r.now += 99; return nil
            case .stalled100: r.now += 100; return nil
            case .cancellationDuringCheck: r.input.cancel(); return nil
            }
        }
        r.input.canSend = { [unowned r] in fault != .noAccess || r.sleeps != 2 }
        r.input.onResult = { [unowned r] action, focus in
            #expect(action == .send && focus != nil)
            focus?.send(Shortcut(), playback: r.playback()) { [unowned r] status in
                r.status.append(status)
                if status == .posted { r.input.didPost() } else { r.input.didFailDelivery() }
            }
        }
        for tick in 0...37 {
            r.now = 5000 + tick * 110
            r.input.receive(.button(pressed: tick == 12 || tick == 35, milliseconds: tick*110 + 42_000), arrived: r.now)
        }
        for _ in 0..<100 where r.status.isEmpty { await Task.yield() }
        print("MENU \(fault) \(r.events) \(r.status)")
        if fault == .none || fault == .stalled99 {
            #expect(r.events == ["d1","u1","d2","u2"])
            #expect(r.status == [.posted])
        } else {
            #expect(r.events == ["d1","u1"])
            #expect(r.status == [.interrupted])
        }
    }
}
