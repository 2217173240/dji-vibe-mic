import Foundation
import Testing
import RemoteCore
@testable import MenuApp

private func verify(_ value: Bool, _ reason: @autoclosure () -> String = "", line: Int = #line) {
    if !value { fatalError("Line \(line): \(reason())") }
}

private let cut = 10_000
private func quiet(_ p: Pace) -> Int { p.rawValue + 110 }
private func width(_ p: Pace) -> Int {
    switch p { case .fast: 400; case .normal: 500; case .relaxed: 650 }
}
private func lane(_ ms: Int, _ p: Pace) -> TapAction? {
    for (i, action) in [TapAction.dictate, .send, .undo].enumerated() {
        let begin = 550 + i * (width(p) + 150)
        if (begin..<(begin + width(p))).contains(ms) { return action }
    }
    return nil
}

private enum Change: CaseIterable {
    case exitSelector, exitDirect, switchToDirect, switchToSelector
    case practiceToDirect, practiceToSelector, enterDirect, enterSelector
    var entering: Bool { self == .enterDirect || self == .enterSelector }
    var exiting: Bool { self == .exitSelector || self == .exitDirect }
    var beforePractice: Bool { exiting || self == .practiceToDirect || self == .practiceToSelector }
    var afterPractice: Bool { entering || self == .practiceToDirect || self == .practiceToSelector }
    var direct: Bool { self == .exitDirect || self == .switchToDirect || self == .practiceToDirect || self == .enterDirect }
    var previousDirect: Bool { (entering || exiting) ? direct : !direct }
}

@MainActor private final class Trace {
    private final class Clock { var time = cut - 1000 }
    private let clock = Clock()
    var time: Int { get { clock.time } set { clock.time = newValue } }
    private var direct = false
    private(set) var beat: Beat?
    private(set) var practice = 0
    private(set) var focusStamps: [Int] = []
    private(set) var actions: [TapAction] = []
    private(set) var resultStamps: [Int?] = []
    private(set) var baseline = 0
    lazy var input = Interaction(now: { [clock] in clock.time })
    let change: Change
    let before: Pace
    let after: Pace
    let tag: String
    var wanted: TapAction?
    var wantedStamp: Int?
    init(_ change: Change, _ p: Pace, _ q: Pace, _ label: String) {
        self.change = change
        before = p
        after = q
        tag = "\(change) \(p)→\(q) \(label)"
        direct = change.previousDirect
        input.directDictation = { [unowned self] in direct ? .toggle : nil }
        input.canSend = { [unowned self] in !input.practicing }
        input.captureFocus = { [unowned self] at, _ in focusStamps.append(at); return Focus(stamp: at) }
        input.onPhysicalPracticePress = { [unowned self] link in verify(link == .usb); practice += 1 }
        input.onBeat = { [unowned self] in beat = $0 }
        input.selectorVisible = { [unowned self] in beat != nil }
        input.onResult = { [unowned self] action, focus in
            actions.append(action)
            resultStamps.append(focus?.stamp)
        }
        input.reset(p)
        if change.beforePractice { input.practicing = true }
    }
    func flip() {
        time = cut
        direct = change.direct
        if change.entering || change.exiting {
            input.cancel() // Hub.editing = nil
            input.practicing = change.entering
        } else {
            input.reset(before, changedMode: true)
        }
        if before != after { input.reset(after) }
        baseline = focusStamps.count
        silent()
    }
    func edge(_ down: Bool, _ stamp: Int, _ host: Int? = nil) {
        let at = host ?? stamp
        verify(at >= time && at >= stamp, "\(tag) host reversed")
        time = at
        input.usb(down, at: stamp)
    }
    func silent(_ allowCanceledFresh: Bool = false) {
        verify(!input.isPending && beat == nil && actions.isEmpty, "\(tag) old gesture pending")
        verify(allowCanceledFresh || focusStamps.count == baseline, "\(tag) old focus acquired")
    }
    // Arm a 1 ms fresh press. In selector mode, confirm in the middle of Send.
    func recover(_ t: Int, lag: Int = 0, releaseLag: Int? = nil, elapsed: Int? = nil, confirmationLag: Int = 0) {
        let prior = focusStamps.count
        let priorPractice = practice
        edge(true, t, t + lag)
        edge(false, t + 1, t + 1 + (releaseLag ?? lag))
        verify(input.isPending && actions.isEmpty, "\(tag) fresh press rejected at \(t)")
        verify(practice == priorPractice + (change.afterPractice ? 1 : 0), "\(tag) practice indicator")
        let captures = change.afterPractice ? 0 : 1
        verify(focusStamps.count == prior + captures, "\(tag) wrong capture count")
        wantedStamp = change.afterPractice ? nil : t
        if !change.afterPractice { verify(focusStamps.last == t, "\(tag) wrong focus") }
        var up = t + 1
        if direct {
            verify(beat == nil, "\(tag) direct menu")
            wanted = .dictate
        } else {
            verify(beat?.start == t && beat?.armed == true && beat?.selection == nil, "\(tag) selector")
            let dt = elapsed ?? (550 + width(after) + 150 + width(after) / 2)
            let candidate = lane(dt, after)
            let accepted = candidate != nil && confirmationLag < 170 && lane(dt + confirmationLag, after) == candidate
            edge(true, t + dt, t + dt + confirmationLag)
            up = t + dt + 1
            edge(false, up, up + confirmationLag)
            if !accepted {
                silent(true)
                return
            }
            verify(input.isPending && beat?.selection == candidate, "\(tag) second press lost")
            verify(focusStamps.count == prior + captures, "\(tag) refocus")
            wanted = candidate
        }
        time = max(time, up + 128) // Actual Task reads a virtual time 18 ms after idle deadline.
    }
}

@MainActor private final class Batch {
    var list: [Trace] = []
    var count = 0
    var live = 0
    var preview = 0
    var rejected = 0
    func append(_ run: Trace) async throws {
        list.append(run)
        if list.count >= 384 { try await flush() }
    }
    func flush() async throws {
        // Wait for the actual Interaction timer tasks, not a second recognizer.
        let until = ContinuousClock.now + .seconds(10)
        while list.contains(where: { $0.input.isPending }) {
            verify(ContinuousClock.now < until, "Task timeout")
            try await Task.sleep(for: .milliseconds(1))
        }
        for run in list {
            if let wanted = run.wanted {
                verify(run.actions == [wanted] && run.resultStamps == [run.wantedStamp], "\(run.tag) result/focus \(run.actions) \(run.resultStamps)")
                if run.wantedStamp == nil { preview += 1 } else { live += 1 }
            } else {
                verify(run.actions.isEmpty && run.resultStamps.isEmpty, "\(run.tag) unexpected result")
                rejected += 1
            }
            verify(run.beat == nil, "\(run.tag) selector still visible")
            run.input.cancel()
        }
        count += list.count
        list.removeAll(keepingCapacity: true)
    }
}

@MainActor @Test func transitionSweep() async throws {
    let batch = Batch()
    var queued = 0, held = 0, reordered = 0, lagCases = 0, guards = 0, fresh = 0
    for p in Pace.allCases { for q in Pace.allCases { for change in Change.allCases {
        let guardMS = max(quiet(p), quiet(q))
        if !change.entering {
            // All 172 down timestamps relative to an inclusive transition cutoff.
            for age in 0...171 { for duration in [0, 1, 169, 170, 699, 700] {
                let down = cut - age
                let up = down + duration
                let r = Trace(change, p, q, "queued \(age) \(duration)")
                r.flip()
                r.edge(true, down, cut + 1)
                r.silent()
                r.edge(false, up, max(up, cut + 1))
                r.silent()
                verify(r.practice == 0, r.tag)
                r.recover(down + quiet(q) + 1)
                try await batch.append(r)
                queued += 1
            }}
            // A newer press has already arrived before the late old HID event.
            for age in [0, 1, 168, 169, 170, 171] { for down in [false, true] { for released in [false, true] {
                let r = Trace(change, p, q, "late old \(age) \(down) \(released)")
                r.flip()
                r.edge(true, cut + 1)
                if released { r.edge(false, cut + 2) }
                verify(r.input.isPending, r.tag)
                r.edge(down, cut - age, cut + 3)
                r.silent(true)
                r.recover(cut + 3 + quiet(q) + 1)
                try await batch.append(r)
                reordered += 1
            }}}
        }
        // A real press started before switching. Its release is never a new press.
        for age in [0, 1, 169, 170] { for delta in [0, 1, 2, 169, 170, 699, 700, guardMS - 1, guardMS, guardMS + 1] { for lag in [0, 1, 169, 170, 171] {
            let r = Trace(change, p, q, "held \(age) \(delta) \(lag)")
            r.edge(true, cut - age)
            verify(r.input.isPending, r.tag)
            r.flip()
            let up = cut + delta
            let host = max(cut + 1, up + lag)
            r.edge(false, up, host)
            r.silent()
            verify(r.practice == 0, r.tag)
            let freshAt = delta > guardMS && lag >= 170 ? host + guardMS + 1 : max(host, cut + guardMS) + 1
            r.recover(freshAt)
            try await batch.append(r)
            held += 1
        }}}
        // An early retry on the last two blocked milliseconds extends the full quiet period.
        for delta in [-1, 0, 1] {
            let r = Trace(change, p, q, "guard \(delta)")
            r.edge(true, cut - 1)
            r.flip()
            r.edge(false, cut + 1)
            let retry = cut + guardMS + delta
            if delta <= 0 {
                r.edge(true, retry)
                r.edge(false, retry + 1)
                r.silent()
                r.recover(retry + guardMS + 1)
            } else { r.recover(retry) }
            try await batch.append(r)
            guards += 1
        }
        // Independent lateness at the first down and release, preserving host order.
        for lag in 0...171 {
            let r = Trace(change, p, q, "age \(lag)")
            r.flip()
            if lag < 170 {
                r.recover(cut + 1, lag: lag)
                fresh += 1
            } else {
                r.edge(true, cut + 1, cut + 1 + lag)
                r.edge(false, cut + 2, cut + 2 + lag)
                r.silent()
                r.recover(cut + 1 + lag + quiet(q) + 1)
            }
            try await batch.append(r)
            lagCases += 1
        }
        for lag in [1, 168, 169, 170, 171] {
            let r = Trace(change, p, q, "release age \(lag)")
            r.flip()
            if lag < 170 {
                r.recover(cut + 1, releaseLag: lag)
                fresh += 1
            } else {
                r.edge(true, cut + 1)
                r.edge(false, cut + 2, cut + 2 + lag)
                r.silent(true)
                r.recover(cut + 2 + lag + quiet(q) + 1)
            }
            try await batch.append(r)
            lagCases += 1
        }
    }}}
    try await batch.flush()
    print("transitions=\(batch.count) queued=\(queued) held=\(held) lateEvents=\(reordered) quietBoundary=\(guards) lag=\(lagCases) freshImmediate=\(fresh) liveWithFreshFocus=\(batch.live) previewWithoutFocus=\(batch.preview) rejectedFinal=\(batch.rejected)")
}

@MainActor @Test func confirmationEdges() async throws {
    let batch = Batch()
    for p in Pace.allCases { for change in [Change.exitSelector, .switchToSelector, .practiceToSelector, .enterSelector] {
        for i in 0..<3 {
            let start = 550 + i * (width(p) + 150)
            for point in [start, start + width(p)] { for offset in -1...1 { for lag in [0, 1, 149, 150, 168, 169, 170, 171] {
                let r = Trace(change, p, p, "slot \(point + offset) \(lag)")
                r.flip()
                r.recover(cut + 1, elapsed: point + offset, confirmationLag: lag)
                try await batch.append(r)
            }}}
        }
    }}
    try await batch.flush()
    print("confirmationEdges=\(batch.count) live=\(batch.live) practice=\(batch.preview) rejected=\(batch.rejected)")
}

@Test func clicksByMillisecond() {
    var trials = 0, commits = 0
    for p in Pace.allCases {
        for dt in 2...(550 + 3 * width(p) + 300 + 1) {
            let candidate = lane(dt, p)
            for hold in [0, 1, 699, 700] { for grace in [-1, 0, 18, 150, 151] {
                var clicks = Clicks(pace: p)
                clicks.update(pressed: true, at: cut)
                clicks.update(pressed: false, at: cut + 1)
                clicks.update(pressed: true, at: cut + dt)
                let up = cut + dt + hold
                clicks.update(pressed: false, at: up)
                let actual = clicks.resolve(at: up + 110 + grace)
                let expected = hold < 700 && (0...150).contains(grace) ? candidate : nil
                verify(actual == expected, "Clicks \(p) \(dt) \(hold) \(grace)")
                if actual != nil {
                    commits += 1
                    verify(clicks.resolve(at: up + 261) == nil)
                }
                trials += 1
            }}
        }
    }
    print("Clicks=\(trials) accepted=\(commits) noResult=\(trials - commits)")
}
