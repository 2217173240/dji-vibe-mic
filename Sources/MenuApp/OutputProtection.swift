import CoreAudio
import CryptoKit
import Foundation
import RemoteCore

/// Recovery is scoped to an arriving headset, never to a user's general
/// choice of output. Core Audio notifications don't identify who made a change.
nonisolated struct OutputHistory {
    enum Selection: Equatable { case unknown, headset, other(Data) }
    enum Reason: String { case none, noHistory, unavailable, outsideWindow, cooldown, rejected, unconfirmed }
    private(set) var target: Data?
    private var previous: Selection = .unknown
    private var fallback: Data?
    private var attemptedWindows = Set<Int>()
    private var lastWrite: Int?
    private var awaiting: Int?
    private(set) var conflicts = 0
    private(set) var restored = 0
    private(set) var reason = Reason.none

    mutating func observe(_ selection: Selection, targetAvailable: Bool, window: Int?, now: Int) -> Bool {
        if let awaiting {
            if selection == target.map(Selection.other) {
                restored &+= 1
                self.awaiting = nil
            } else if now >= awaiting || selection != .headset {
                self.awaiting = nil
                reason = .unconfirmed
            }
        }
        guard selection != .unknown else { return false }
        defer { previous = selection }
        if case .other(let key) = selection {
            // A disappearing headset may make macOS fall back to speakers.
            // Don't learn that transient fallback as a private listening route.
            if key == fallback {
                // The old device came back without being selected. Neither route
                // is now a reliable indication of the user's intent.
                if targetAvailable { target = nil }
            } else if key == target || target == nil || targetAvailable || fallback != nil {
                target = key
                fallback = nil
            } else {
                fallback = key
            }
            reason = .none
            return false
        }
        if previous != .headset { conflicts &+= 1 }
        guard target != nil else { reason = .noHistory; return false }
        guard let window else {
            if reason == .none { reason = .outsideWindow }
            return false
        }
        // A different headset can arrive before the first six-second window
        // ends. Even a cooldown rejection consumes its own window only.
        guard !attemptedWindows.contains(window) else { return false }
        guard targetAvailable else { reason = .unavailable; return false }
        attemptedWindows = attemptedWindows.filter { $0 > now }
        attemptedWindows.insert(window)
        guard lastWrite.map({ now - $0 >= 3000 }) ?? true else { reason = .cooldown; return false }
        lastWrite = now
        awaiting = now + 350
        reason = .none
        return true
    }

    mutating func rejected() {
        awaiting = nil
        reason = .rejected
    }
}

/// Device IDs are ephemeral. Only a newly observed DJI output can arm its own
/// recovery window. An extra transmitter must not re-arm an existing one.
nonisolated struct PlaybackArrivals {
    private var deadlines: [AudioDeviceID: Int] = [:]
    mutating func update(_ outputs: Set<AudioDeviceID>, now: Int) {
        let added = outputs.subtracting(deadlines.keys)
        deadlines = deadlines.filter { outputs.contains($0.key) }
        for id in added { deadlines[id] = now + 6000 }
    }
    func window(_ id: AudioDeviceID?, now: Int) -> Int? {
        guard let id, let deadline = deadlines[id], now < deadline else { return nil }
        return deadline
    }
}

/// No disk history. Only a per-process digest survives the callback, even
/// when a Bluetooth UID contains a hardware address. Never log identifiers.
struct OutputProtection {
    enum Role: CaseIterable { case effects, output }
    private let salt = SymmetricKey(size: .bits256)
    private var history = [Role: OutputHistory]()
    private var arrivals = PlaybackArrivals()
    private(set) var needsConfirmation = false
    var summary: String {
        Role.allCases.map { role in
            let h = history[role] ?? OutputHistory()
            return "\(role) \(h.conflicts)/\(h.restored) \(h.reason.rawValue)"
        }.joined(separator: " · ")
    }

    mutating func resume() { arrivals = PlaybackArrivals() }

    static func isTransmitter(_ device: AudioHardwareDevice) -> Bool {
        guard let transport = try? device.transportType,
              [kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE].contains(transport),
              let name = try? device.name else { return false }
        return MicModel.bluetoothCandidate(name)
    }

    private func key(_ device: AudioHardwareDevice) -> Data? {
        guard let uid = try? device.uid, !uid.isEmpty else { return nil }
        // Some built-in outputs share a UID between speakers and the jack.
        var identity = Data(uid.utf8)
        var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyDataSource,
            mScope: kAudioObjectPropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
        if AudioObjectHasProperty(device.id, &address) {
            var source: UInt32 = 0
            var size = UInt32(MemoryLayout.size(ofValue: source))
            guard AudioObjectGetPropertyData(device.id, &address, 0, nil, &size, &source) == noErr,
                  size == MemoryLayout.size(ofValue: source) else { return nil }
            withUnsafeBytes(of: source) { identity.append(contentsOf: $0) }
        }
        return Data(HMAC<SHA256>.authenticationCode(for: identity, using: salt))
    }

    private func valid(_ device: AudioHardwareDevice, _ role: Role) -> Bool {
        guard (try? device.isAlive) == true, (try? device.outputStreamConfiguration.isEmpty) == false,
              let transport = try? device.transportType else { return false }
        if [kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE,
            kAudioDeviceTransportTypeUSB].contains(transport) {
            guard let name = try? device.name, !name.isEmpty, !MicModel.bluetoothCandidate(name),
                  !Receiver.matches(name) else { return false }
        }
        switch role {
        case .effects: return (try? device.canBeDefaultSoundEffectsDevice) == true
        case .output: return (try? device.canBeDefaultOutputDevice) == true
        }
    }

    private func current(_ role: Role) -> AudioHardwareDevice? {
        let system = AudioHardwareSystem.shared
        switch role {
        case .effects: return try? system.defaultSoundEffectsDevice
        case .output: return try? system.defaultOutputDevice
        }
    }

    mutating func update(devices: [AudioHardwareDevice], headsets: Set<AudioDeviceID>, now: Int) {
        arrivals.update(headsets, now: now)
        needsConfirmation = false
        // If alerts follow the main output, let macOS move them together.
        // If they differ, restore alerts first so they cannot follow the wrong device.
        let linked = history[.output]?.target == history[.effects]?.target
        let roles: [Role] = linked ? [.output, .effects] : [.effects, .output]
        for role in roles {
            var h = history[role] ?? OutputHistory()
            defer { history[role] = h }
            let source = current(role)
            let choice: OutputHistory.Selection
            if let source, headsets.contains(source.id) {
                choice = .headset
            } else if let source, valid(source, role), let id = key(source) {
                choice = .other(id)
            } else {
                choice = .unknown
            }
            let previous = h.target.flatMap { id -> AudioHardwareDevice? in
                if choice == .other(id) { return source }
                guard choice != .unknown else { return nil }
                return devices.first {
                    !headsets.contains($0.id) && (try? $0.outputStreamConfiguration.isEmpty) == false
                        && key($0) == id && valid($0, role)
                }
            }
            guard h.observe(choice, targetAvailable: previous != nil,
                            window: arrivals.window(source?.id, now: now), now: now) else { continue }
            guard let destination = previous, valid(destination, role), key(destination) == h.target,
                  let check = current(role), check.id == source?.id, Self.isTransmitter(check) else {
                h.rejected()
                continue
            }
            do {
                switch role {
                case .effects: try AudioHardwareSystem.shared.setDefaultSoundEffectsDevice(destination)
                case .output: try AudioHardwareSystem.shared.setDefaultOutputDevice(destination)
                }
                needsConfirmation = true
            } catch { h.rejected() }
        }
    }
}
