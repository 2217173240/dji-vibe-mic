import CoreAudio
import Foundation
import MicAudio
import RemoteCore

/// A hardware identity. Never resolve the receiver through the current default.
nonisolated struct Receiver: Equatable, Sendable {
    let uid: String
    let name: String
    // A replug can reuse the Core Audio UID and USB port. Capture can
    // stay active even when HID has no permission to report the change.
    var instance: UInt64 = 0

    static func matches(_ name: String) -> Bool {
        MicModel.receiverCandidate(name)
    }

    /// A new USB product must independently identify as DJI on the audio side.
    /// Original 4011 devices can have only a generic USB Audio manufacturer.
    static func belongsToDJI(manufacturer: String, modelUID: String) -> Bool {
        let words = (manufacturer + " " + modelUID).lowercased().split { !$0.isLetter && !$0.isNumber }
        return words.contains("dji")
    }
}

nonisolated struct AudioRoute: Equatable, Sendable {
    enum Source: Equatable, Sendable { case bluetooth, usb(Receiver) }
    let device: AudioDeviceID
    let source: Source
}

/// Observe IO and detect whether macOS routes playback to a DJI headset.
/// Only OutputProtection may restore a previous playback route.
final class AudioRoutes {
    private var component = ComponentCache()
    private let system = AudioHardwareSystem.shared
    private var observing: [(AudioObjectID, AudioObjectPropertyAddress, AudioObjectPropertyListenerBlock)] = []
    private var watched: Set<AudioObjectID> = []
    var onChange: () -> Void = {}
    var onRestart: () -> Void = {}
    private var protection: OutputProtection?
    private var confirmation: Task<Void, Never>?
    private var queued = false
    private var generation = 0
    var playbackSummary: String { protection?.summary ?? "inactive" }
    var observingAll: Bool { observing.count == watched.count + 4 }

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

        // Choose one complete path first. A receiver that lacks its audio
        // endpoint or permissions must not take controls from usable Bluetooth.
        // Buttons can still be tried in Practice if neither mic is ready.
        func controlLink(
            preference: Preference, bluetoothLive: Bool, receiverLive: Bool, microphoneAllowed: Bool
        ) -> Link? {
            preference.select(bluetooth: bluetoothLive && !hfpRunning,
                              usb: receiverLive && microphoneAllowed && receiver != nil)
                ?? preference.select(bluetooth: bluetoothLive, usb: receiverLive)
        }

        /// The route a reader would get. This lookup never starts capture.
        func availableRoute(
            preference: Preference, bluetoothLive: Bool, usbAttached: Bool, microphoneAllowed: Bool
        ) -> AudioRoute? {
            guard inputReady, runningKnown, let virtualID else { return nil }
            switch preference.select(bluetooth: bluetoothLive && !hfpRunning,
                                     usb: usbAttached && microphoneAllowed && receiver != nil) {
            case .bluetooth: return AudioRoute(device: virtualID, source: .bluetooth)
            case .usb: return receiver.map { AudioRoute(device: virtualID, source: .usb($0)) }
            case nil: return nil
            }
        }

        func route(
            preference: Preference, bluetoothLive: Bool, usbAttached: Bool, microphoneAllowed: Bool,
            enabled: Bool
        ) -> AudioRoute? {
            guard enabled, virtualRunning else { return nil }
            return availableRoute(
                preference: preference, bluetoothLive: bluetoothLive, usbAttached: usbAttached,
                microphoneAllowed: microphoneAllowed)
        }
    }

    private(set) var state = Snapshot()

    private func observe(_ id: AudioObjectID, selector: AudioObjectPropertySelector) {
        var address = AudioObjectPropertyAddress(
            mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        let token = generation
        let listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            DispatchQueue.main.async {
                guard let self, self.generation == token else { return }
                if selector == kAudioHardwarePropertyServiceRestarted {
                    self.stop()
                    self.onRestart()
                } else if !self.queued {
                    self.queued = true
                    DispatchQueue.main.async { [weak self] in
                        guard let self, self.generation == token else { return }
                        self.queued = false
                        self.onChange()
                    }
                }
            }
        }
        if AudioObjectAddPropertyListenerBlock(id, &address, .main, listener) == noErr {
            observing.append((id, address, listener))
        }
    }

    func forgetPlayback() { protection = nil }

    func stop() {
        confirmation?.cancel()
        confirmation = nil
        protection?.resume()
        removeListeners()
    }

    private func removeListeners() {
        generation &+= 1
        queued = false
        for (id, var address, listener) in observing {
            AudioObjectRemovePropertyListenerBlock(id, &address, .main, listener)
        }
        observing.removeAll()
        watched = []
    }

    static func mayCapture(inputStreams: Int?) -> Bool {
        inputStreams != 0 // unknown remains conservative
    }

    func update(observeChanges: Bool, protect: Bool, inventory: USB.Inventory, force: Bool = false) {
        // Fail closed on loss of the audio service. An old route must not
        // retain a decoder or a capture session after its device disappears.
        let devices = (try? system.devices) ?? []
        let matches = devices.filter {
            (try? $0.transportType) == kAudioDeviceTransportTypeVirtual && (try? $0.uid) == VM_DEVICE_UID
        }
        let virtual = matches.count == 1 ? matches.first : nil
        let receivers: [(Receiver, AudioHardwareDevice)] = devices.compactMap { device in
            guard case .single(_, _, _, let instance) = inventory,
                (try? device.transportType) == kAudioDeviceTransportTypeUSB,
                let name = try? device.name, Receiver.matches(name),
                let uid = try? device.uid, !uid.isEmpty,
                (try? device.inputStreamConfiguration.isEmpty) == false
            else { return nil }
            return (Receiver(uid: uid, name: name, instance: instance), device)
        }
        let headset = devices.filter { OutputProtection.isTransmitter($0) }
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
        if receivers.count == 1, let (receiver, device) = receivers.first,
           inventory.acceptsAudio(named: receiver.name, manufacturer: {
               Receiver.belongsToDJI(manufacturer: (try? device.manufacturer) ?? "",
                                     modelUID: (try? device.modelUID) ?? "")
           }) {
            updated.receiver = receiver
        }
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
        let headsetIDs = Set(headset.map(\.id))
        let watch = headsetIDs.union([virtual?.id].compactMap { $0 })
        if !observeChanges {
            stop()
        } else if !observingAll || watch != watched {
            removeListeners()
            watched = watch
            // Learn the two previous routes before a transmitter arrives.
            observe(system.id, selector: kAudioHardwarePropertyDefaultOutputDevice)
            observe(system.id, selector: kAudioHardwarePropertyDefaultSystemOutputDevice)
            observe(system.id, selector: kAudioHardwarePropertyDevices)
            observe(system.id, selector: kAudioHardwarePropertyServiceRestarted)
            for id in watch { observe(id, selector: kAudioDevicePropertyDeviceIsRunningSomewhere) }
        }
        if !protect {
            forgetPlayback()
            confirmation?.cancel()
            confirmation = nil
        } else if observeChanges {
            if protection == nil { protection = OutputProtection() }
            let outputs = headset.filter { (try? $0.outputStreamConfiguration.isEmpty) == false }
            protection?.update(devices: devices, headsets: Set(outputs.map(\.id)), now: uptimeMS())
            if protection?.needsConfirmation == true {
                confirmation?.cancel()
                confirmation = Task { [weak self] in
                    do { try await Task.sleep(for: .milliseconds(380)) } catch { return }
                    guard let self, !Task.isCancelled else { return }
                    self.confirmation = nil
                    self.onChange()
                }
            }
        }
        if !headsetIDs.isEmpty && confirmation == nil {
            updated.playbackRisk = .detect(headsets: headsetIDs,
                output: try? system.defaultOutputDevice?.id,
                effects: try? system.defaultSoundEffectsDevice?.id)
        }
        state = updated
    }
}
