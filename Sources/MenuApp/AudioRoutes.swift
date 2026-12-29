import CoreAudio
import Foundation
import MicAudio
import RemoteCore

/// A hardware identity. Never resolve the receiver through the current default.
nonisolated struct Receiver: Equatable, Sendable {
    let uid: String
    let name: String

    static func matches(_ name: String) -> Bool {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return name == "wireless mic rx" || MiniName.matches(name)
    }
}

nonisolated struct AudioRoute: Equatable, Sendable {
    enum Source: Equatable, Sendable { case bluetooth, usb(Receiver) }
    let device: AudioDeviceID
    let source: Source
}

/// Observe IO and detect whether macOS routes playback to a DJI headset.
/// No system route is ever set or restored by the app.
final class AudioRoutes {
    private var component = ComponentCache()
    private let system = AudioHardwareSystem.shared
    private var observing: [(AudioObjectID, AudioObjectPropertyAddress, AudioObjectPropertyListenerBlock)] = []
    private var watched: Set<AudioObjectID> = []
    var onChange: () -> Void = {}
    var onRestart: () -> Void = {}
    private var watchingOutputs = false
    var observingAll: Bool { observing.count == watched.count + (watchingOutputs ? 4 : 2) }

    nonisolated enum PlaybackRisk: String, Sendable {
        case none, output, effects, both

        static func detect(headsets: Set<AudioDeviceID>, output: AudioDeviceID?, effects: AudioDeviceID?) -> Self {
            switch (output.map(headsets.contains) == true, effects.map(headsets.contains) == true) {
            case (true, true): .both
            case (true, false): .output
            case (false, true): .effects
            case (false, false): .none
            }
        }
    }

    nonisolated struct Snapshot: Equatable, Sendable {
        var virtualID: AudioDeviceID?
        var virtualWritable = false
        var virtualRunning = false
        var runningKnown = true
        var driverVersion: String?
        var receiver: Receiver?
        var hfpRunning = false
        var headsetPlayback = false
        var playbackRisk: PlaybackRisk = .none
        var component: InputComponent = .missing
        var inputReady: Bool { component == .ready && virtualID != nil && virtualWritable }
        var bluetoothAvailable: Bool { inputReady && !hfpRunning }

        /// An open button channel is useful even with no audio client.
        /// An audio client conversely does not need HID or Accessibility access.
        func route(
            preference: Preference, bluetoothLive: Bool, usbAttached: Bool, microphoneAllowed: Bool,
            enabled: Bool
        ) -> AudioRoute? {
            guard enabled, virtualRunning, inputReady, let virtualID else { return nil }
            if preference != .usb, bluetoothLive, !hfpRunning {
                return AudioRoute(device: virtualID, source: .bluetooth)
            }
            if preference != .bluetooth, usbAttached, microphoneAllowed, let receiver {
                return AudioRoute(device: virtualID, source: .usb(receiver))
            }
            return nil
        }
    }

    private(set) var state = Snapshot()

    private func observe(_ id: AudioObjectID, selector: AudioObjectPropertySelector) {
        var address = AudioObjectPropertyAddress(
            mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        let listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            DispatchQueue.main.async {
                guard let self, !self.observing.isEmpty else { return }
                if selector == kAudioHardwarePropertyServiceRestarted {
                    self.stop()
                    self.onRestart()
                } else {
                    self.onChange()
                }
            }
        }
        if AudioObjectAddPropertyListenerBlock(id, &address, .main, listener) == noErr {
            observing.append((id, address, listener))
        }
    }

    func stop() {
        for (id, var address, listener) in observing {
            AudioObjectRemovePropertyListenerBlock(id, &address, .main, listener)
        }
        observing.removeAll()
        watched = []
        watchingOutputs = false
    }

    static func mayCapture(inputStreams: Int?) -> Bool {
        inputStreams != 0 // unknown remains conservative
    }

    func update(observeChanges: Bool, force: Bool = false) {
        // Fail closed on loss of the audio service. An old route must not
        // retain a decoder or a capture session after its device disappears.
        let devices = (try? system.devices) ?? []
        let matches = devices.filter {
            (try? $0.transportType) == kAudioDeviceTransportTypeVirtual && (try? $0.uid) == VM_DEVICE_UID
        }
        let virtual = matches.count == 1 ? matches.first : nil
        let receivers: [Receiver] = devices.compactMap { device in
            guard (try? device.transportType) == kAudioDeviceTransportTypeUSB,
                let name = try? device.name, Receiver.matches(name),
                let uid = try? device.uid, !uid.isEmpty,
                (try? device.inputStreamConfiguration.isEmpty) == false
            else { return nil }
            return Receiver(uid: uid, name: name)
        }
        let headset = devices.filter {
            guard let transport = try? $0.transportType,
                [kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE].contains(transport),
                let name = try? $0.name
            else { return false }
            return MiniName.matches(name)
        }
        var updated = Snapshot()
        if let virtual {
            updated.virtualID = virtual.id
            let address = AudioObjectPropertyAddress(
                mSelector: AudioObjectPropertySelector(VM_PCM), mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain)
            updated.virtualWritable = (try? virtual.isPropertySettable(address: address)) == true
            let running = try? virtual.isRunningInAProcess
            updated.runningKnown = running != nil
            updated.virtualRunning = running == true
            if let version = InputComponent.loadedVersion(virtual.id), StableVersion(version) != nil {
                updated.driverVersion = version
            }
        }
        if receivers.count == 1 { updated.receiver = receivers[0] }
        // Playback can suspend serial reports without using the input.
        // Observe both endpoints, but only an active input suppresses capture.
        for endpoint in headset where (try? endpoint.isRunningInAProcess) == true {
            if Self.mayCapture(inputStreams: try? endpoint.inputStreamConfiguration.count) {
                updated.hfpRunning = true
            } else {
                updated.headsetPlayback = true
            }
        }
        updated.component = InputComponent.resolve(
            disk: component.disk(force: force), loaded: virtual != nil,
            version: updated.driverVersion, writable: updated.virtualWritable)
        // Only keep the match, never another device name or ID.
        let headsetIDs = Set(headset.map(\.id))
        if !headsetIDs.isEmpty {
            updated.playbackRisk = .detect(headsets: headsetIDs,
                output: try? system.defaultOutputDevice?.id,
                effects: try? system.defaultSoundEffectsDevice?.id)
        }
        let watch = headsetIDs.union([virtual?.id].compactMap { $0 })
        if !observeChanges {
            stop()
        } else if !observingAll || watch != watched || watchingOutputs != !headsetIDs.isEmpty {
            stop()
            watched = watch
            watchingOutputs = !headsetIDs.isEmpty
            if watchingOutputs {
                observe(system.id, selector: kAudioHardwarePropertyDefaultOutputDevice)
                observe(system.id, selector: kAudioHardwarePropertyDefaultSystemOutputDevice)
            }
            observe(system.id, selector: kAudioHardwarePropertyDevices)
            observe(system.id, selector: kAudioHardwarePropertyServiceRestarted)
            for id in watch { observe(id, selector: kAudioDevicePropertyDeviceIsRunningSomewhere) }
        }
        state = updated
    }
}
