import MicAudio

/// Milliseconds on a monotonic clock. Bluetooth advances on checked status reports,
/// USB advances on HID timestamps plus a one-shot timer. No wall-clock deadlines.
public enum TapAction: Int, Sendable, CaseIterable, Codable {
    // Stored shortcut IDs must remain stable across presentation changes.
    case dictate = 1, send, undo
}

/// A complete permutation. Shortcut IDs never depend on display position.
public struct BeatOrder: Hashable, Sendable {
    public let actions: [TapAction]

    private init(_ actions: [TapAction]) { self.actions = actions }

    public static let standard = Self([.dictate, .send, .undo])
    public static let legacy = Self([.dictate, .undo, .send])
    public static let choices: [Self] = TapAction.allCases.flatMap { first in
        let rest = TapAction.allCases.filter { $0 != first }
        return [Self([first] + rest), Self([first] + rest.reversed())]
    }

    public var stored: [Int] { actions.map(\.rawValue) }

    public static func restored(_ ids: [Int]?, upgrading: Bool) -> Self {
        choices.first { $0.stored == ids } ?? (upgrading ? legacy : standard)
    }
}

public enum Pace: Int, Sendable, CaseIterable, Codable {
    // Preserve the quiet interval used to arm a newly connected device.
    case fast = 770, normal = 880, relaxed = 1100

    public static func restored(_ stored: Int) -> Self {
        switch stored {
        case 320: .fast
        case 400: .normal
        case 600: .relaxed
        default: Self(rawValue: stored) ?? .normal
        }
    }

    public var slot: Int {
        switch self {
        case .fast: 400
        case .normal: 500
        case .relaxed: 650
        }
    }

    public var duration: Int { BeatTiming(pace: self).duration }
    public func window(_ action: TapAction) -> Range<Int> { BeatTiming(pace: self).window(action) }
    public func action(at elapsed: Int) -> TapAction? { BeatTiming(pace: self).action(at: elapsed) }
}

/// One immutable schedule drives both rendering and recognition. Bluetooth
/// uses the same profile in Practice and normal operation.
public struct BeatTiming: Equatable, Sendable {
    fileprivate let quiet: Int
    public let order: BeatOrder
    public let slot: Int
    public let confirmationDelay: Int

    public static let defaultDelay = 550
    public static let allowedDelay = 0...1100

    public init(pace: Pace, bluetoothDelay: Int? = nil, order: BeatOrder = .standard) {
        self.order = order
        quiet = pace.rawValue + Clicks.reportMS
        slot = pace.slot + (bluetoothDelay == nil ? 0 : 350)
        confirmationDelay = bluetoothDelay.map { Self.allowedDelay.contains($0) ? $0 : Self.defaultDelay } ?? 0
    }

    private static let gap = 150
    public var duration: Int { Clicks.minimumSpacing + 3 * slot + 2 * Self.gap }

    public func window(_ action: TapAction) -> Range<Int> {
        let index = order.actions.firstIndex(of: action)!
        let start = Clicks.minimumSpacing + index * (slot + Self.gap)
        return start..<(start + slot)
    }

    public func action(at elapsed: Int) -> TapAction? {
        order.actions.first { window($0).contains(elapsed) }
    }
}

/// A direct press may select Dictate only. All other actions require a
/// second press in a visible slot. Both paths require release and an idle guard.
public struct Clicks: Sendable {
    public static let reportMS = Int(VM_REPORT_MS)
    public static let minimumSpacing = 550
    private static let holdLimit = 700
    public private(set) var start: Int?
    public private(set) var direct = false
    public private(set) var selection: TapAction?
    public private(set) var isDown = false
    public private(set) var deadline: Int?
    private var lastTime = 0
    private var blockedUntil = -1
    public let timing: BeatTiming

    public init(pace: Pace = .normal, bluetoothPreview: Bool = false, order: BeatOrder = .standard) {
        // A mouse click needs the same visual windows, without radio latency.
        timing = BeatTiming(pace: pace, bluetoothDelay: bluetoothPreview ? 0 : nil, order: order)
    }
    fileprivate init(timing: BeatTiming) { self.timing = timing }

    /// Only the second down edge is projected back onto the visible timeline.
    /// Hold, release, packet freshness and quiet intervals use raw timestamps.
    public func confirmationAction(after elapsed: Int) -> TapAction? {
        timing.action(at: elapsed - timing.confirmationDelay)
    }

    public func isBlocked(at time: Int) -> Bool { time <= blockedUntil }

    private mutating func clear() {
        start = nil
        direct = false
        selection = nil
        deadline = nil
        isDown = false
    }

    public mutating func interrupt(at now: Int) {
        clear()
        lastTime = max(lastTime, now)
        blockedUntil = max(blockedUntil, lastTime + timing.quiet)
    }

    public mutating func update(pressed: Bool, at now: Int, directDictation: Bool = false) {
        guard now >= lastTime else { interrupt(at: lastTime); return }
        lastTime = now
        if isBlocked(at: now) {
            if pressed { interrupt(at: now) }
            return
        }
        guard pressed != isDown else { return }
        if pressed {
            if let start {
                guard selection == nil, let action = confirmationAction(after: now - start) else {
                    interrupt(at: now)
                    return
                }
                selection = action
            } else {
                start = now
                direct = directDictation
                if direct { selection = .dictate }
            }
            isDown = true
            deadline = now + Self.holdLimit
        } else {
            guard let start, let deadline, now < deadline else { interrupt(at: now); return }
            isDown = false
            // Allow an extra idle report to reject bounce or a third press.
            self.deadline = selection == nil ? start + timing.duration + timing.confirmationDelay : now + Self.reportMS
        }
    }

    public mutating func resolve(at now: Int) -> TapAction? {
        guard let deadline, now >= deadline else { return nil }
        guard now >= lastTime, !isDown, now - deadline <= 150 else {
            interrupt(at: now)
            return nil
        }
        lastTime = now
        let result = selection
        if direct, let start { blockedUntil = start + Self.minimumSpacing - 1 }
        clear()
        // Suppress an immediate follow-up without making expiry an action.
        if result != nil { blockedUntil = max(blockedUntil, now + Self.reportMS) }
        return result
    }
}

/// A physical consumer report can expose either volume usage, or both together.
/// Only a transition of the union represents a button edge.
public struct Shutter: Sendable {
    public static let vendor = 0x2ca3
    public static let product = 0x4011
    private var active: Set<UInt32> = []
    public init() {}

    public mutating func edge(page: UInt32, usage: UInt32, pressed: Bool) -> Bool? {
        guard page == 0x0c, usage == 0xe9 || usage == 0xea else { return nil }
        let previous = !active.isEmpty
        if pressed { active.insert(usage) } else { active.remove(usage) }
        return previous == !active.isEmpty ? nil : !active.isEmpty
    }
}

public enum Link: String, Sendable { case bluetooth, usb }
public enum Preference: String, CaseIterable, Sendable {
    // Keep the persisted values of the original three modes.
    case automatic, preferReceiver, bluetooth, usb

    public var receiverFirst: Bool { self == .preferReceiver || self == .usb }

    public func select(bluetooth: Bool, usb: Bool) -> Link? {
        if receiverFirst && usb { return .usb }
        if self != .usb, bluetooth { return .bluetooth }
        if self != .bluetooth, usb { return .usb }
        return nil
    }

    // The HID collection is opened exclusively. Leave it alone when
    // Bluetooth wins, but watch for the receiver to return when preferred.
    public func monitorReceiver(bluetoothReady: Bool) -> Bool {
        select(bluetooth: bluetoothReady, usb: true) == .usb
    }
}

/// No wall-clock timer can commit Return on Bluetooth. Only a fresh, checked
/// idle report can confirm a selection after release.
public struct RadioClicks: Sendable {
    public private(set) var clicks: Clicks
    public private(set) var ready = false
    private var lastTime = 0

    public init(pace: Pace = .normal, bluetoothDelay: Int? = nil, order: BeatOrder = .standard) {
        clicks = Clicks(timing: BeatTiming(pace: pace, bluetoothDelay: bluetoothDelay, order: order))
    }

    // Only device reports can establish quiet on the sampled path.
    public var isBlocked: Bool { clicks.isBlocked(at: lastTime) }

    public mutating func interrupt() {
        clicks.interrupt(at: lastTime)
        ready = false
    }

    public mutating func consume(_ signal: Radio.Signal, directDictation: Bool = false) -> TapAction? {
        switch signal {
        case .discontinuity(let time):
            lastTime = time
            interrupt()
        case .button(let pressed, let time):
            let gap = lastTime != 0 && time - lastTime != Clicks.reportMS
            lastTime = time
            if gap { interrupt() }
            guard ready else {
                if pressed { clicks.interrupt(at: time) }
                ready = !pressed
                return nil
            }
            // Adjacent positive samples could mean a hold or two taps.
            // Never turn an ambiguous hold into a confirmation.
            if pressed && clicks.isDown { interrupt(); return nil }
            clicks.update(pressed: pressed, at: time, directDictation: directDictation)
            return clicks.resolve(at: time)
        }
        return nil
    }
}
