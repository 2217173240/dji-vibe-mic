import CryptoKit
import Foundation
import Observation
import RemoteCore

/// Keep only the selected delay, scoped to this user, transmitter and pace.
/// A per-installation salt prevents matching the same device across Macs.
struct CalibrationProfile: Equatable {
    private let key: String

    init(transmitter: String, pace: Pace, defaults: UserDefaults) {
        let saltKey = "beatCalibrationSalt"
        let salt = defaults.string(forKey: saltKey) ?? UUID().uuidString
        if defaults.string(forKey: saltKey) == nil { defaults.set(salt, forKey: saltKey) }
        let digest = SHA256.hash(data: Data((salt + transmitter).utf8))
        key = "beat.bluetooth.v1.\(pace.rawValue)." + Data(digest).base64EncodedString()
    }

    func load(_ defaults: UserDefaults) -> Int? {
        guard let delay = defaults.object(forKey: key) as? Int, BeatTiming.allowedDelay.contains(delay) else { return nil }
        return delay
    }

    func save(_ delay: Int?, in defaults: UserDefaults) {
        if let delay {
            guard BeatTiming.allowedDelay.contains(delay) else { return }
            defaults.set(delay, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
    }
}

@Observable
final class Calibration {
    enum Phase { case resting, ready, active, failed, complete }
    private(set) var phase = Phase.resting
    private(set) var round = 0
    private(set) var recognized: TapAction?
    private let order: BeatOrder
    private let targets: [TapAction]
    var target: TapAction? { round < targets.count ? targets[round] : nil }
    var sampling: Bool { round < 3 }
    var approvedDelay: Int? { phase == .complete ? candidate : nil }
    private let pace: Pace
    private let now: () -> Int
    // Calibration owns the inline timeline. It never opens a floating panel.
    private(set) var beat: Beat?
    private let windowVisible: () -> Bool

    private func visible() -> Bool {
        guard let beat else { return false }
        return beat.selection != nil || now() < beat.end
    }
    // No shortcut sink. During verification this is the normal recognizer,
    // unaware of the target, receiving exactly the same reports as the sampler.
    private let verifier: Interaction
    private var candidate: Int?
    private var samples: [Sample] = []
    private var timing: BeatTiming {
        BeatTiming(pace: pace, bluetoothDelay: candidate ?? BeatTiming.allowedDelay.upperBound, order: order)
    }

    private struct Sample {
        let window: Range<Int>
        let device, arrived, processed, button: Int
        var offset: Int { arrived - window.lowerBound - window.count / 2 }
        func fits(_ delay: Int) -> Bool {
            let margin = Clicks.reportMS
            let safe = (window.lowerBound + margin)..<(window.upperBound - margin)
            // Check the raw byte against the visible start only. The three
            // calibrated clocks must still meet the full reporting margin.
            return button >= window.lowerBound
                && [device, arrived, processed].allSatisfy { safe.contains($0 - delay) }
        }
    }

    private struct Report {
        let device, host: Int
        let down: Bool
    }
    @ObservationIgnored private var previous: Report?
    @ObservationIgnored private var quietSince: Report?
    @ObservationIgnored private var wake: Report?
    @ObservationIgnored private var confirmation: Sample?

    init(pace: Pace, order: BeatOrder = .standard, now: @escaping @MainActor () -> Int = uptimeMS,
         windowVisible: @escaping () -> Bool) {
        self.pace = pace
        self.order = order
        // Visit every slot twice, starting verification on the second beat.
        targets = order.actions + order.actions.dropFirst() + order.actions.prefix(1)
        self.now = now
        self.windowVisible = windowVisible
        verifier = Interaction(now: now)
        verifier.practicing = true
        verifier.setOrder(order)
        verifier.reset(pace)
        verifier.selectorVisible = { [weak self] in self?.visible() == true }
        verifier.onBeat = { [weak self] in self?.beat = $0 }
        verifier.onResult = { [weak self] action, _ in self?.recognized = action }
    }

    func stop() {
        verifier.cancel()
        beat = nil
        samples.removeAll()
        confirmation = nil
        candidate = nil
        phase = .failed
    }

    func receive(_ signal: Radio.Signal, arrived: Int, buttonAt: Int? = nil) {
        guard phase != .failed, phase != .complete else { return }
        let time = now()
        let observed = buttonAt ?? arrived
        guard windowVisible(), case .button(let down, let device) = signal, abs(time - arrived) < Clicks.reportMS,
              !down || (observed <= arrived && abs(time - observed) < 170) else {
            stop()
            return
        }
        let report = Report(device: device, host: arrived, down: down)
        let last = previous
        previous = report
        if let last, device - last.device != Clicks.reportMS || arrived < last.host
            || arrived - last.host >= Clicks.reportMS + 170 {
            stop()
            return
        }
        if phase == .resting {
            // No timers. Wait for real idle reports on both clocks.
            if down {
                quietSince = nil
                if !sampling { verifier.reset(pace, changedDevice: true) }
                return
            }
            // Preserve the continuous radio baseline between validation rounds.
            if !sampling { verifier.receive(signal, arrived: arrived, buttonAt: buttonAt) }
            if quietSince == nil { quietSince = report }
            let required = round == 0 ? pace.rawValue + Clicks.reportMS : 2000
            guard let quietSince, min(arrived - quietSince.host, device - quietSince.device) >= required else { return }
            phase = .ready
            recognized = nil
        } else if !sampling {
            verifier.receive(signal, arrived: arrived, buttonAt: buttonAt)
        }
        guard let start = wake else {
            guard down else { return }
            wake = report
            phase = .active
            if sampling { beat = Beat(start: arrived, timing: timing, armed: false, selection: nil) }
            guard visible(), now() - arrived < Clicks.reportMS else { stop(); return }
            return
        }

        let elapsed = device - start.device
        let host = arrived - start.host
        let end = timing.duration + timing.confirmationDelay
        guard abs(host - elapsed) < 170, !(down && last?.down == true) else { stop(); return }
        if down {
            guard let target, confirmation == nil, visible(), elapsed >= Clicks.minimumSpacing,
                  host >= Clicks.minimumSpacing, max(elapsed, host) < end else { stop(); return }
            confirmation = Sample(window: timing.window(target), device: elapsed, arrived: host,
                                  processed: time - start.host, button: observed - start.host)
            // Raw sampling must not force a guess about which action was pressed.
            if sampling { beat = nil }
        } else if let confirmation {
            if last?.down == true { return }
            guard elapsed == confirmation.device + 2 * Clicks.reportMS else { stop(); return }
            if let candidate {
                guard recognized == target, confirmation.fits(candidate) else { stop(); return }
            } else {
                samples.append(confirmation)
                if samples.count == 3 {
                    let delay = max(0, samples.map(\.offset).sorted()[1])
                    guard BeatTiming.allowedDelay.contains(delay), samples.allSatisfy({ $0.fits(delay) }) else {
                        stop()
                        return
                    }
                    candidate = delay
                    verifier.setBluetoothDelay(delay)
                    samples.removeAll()
                }
            }
            round += 1
            wake = nil
            self.confirmation = nil
            quietSince = report
            phase = .resting
        } else if elapsed >= end {
            guard target == nil, !verifier.isPending, recognized == nil else { stop(); return }
            phase = .complete
        } else {
            if host < end - Clicks.reportMS && !visible() { stop(); return }
            if sampling, last?.down == true {
                beat = Beat(start: start.host, timing: timing, armed: true, selection: nil)
            }
            if !sampling && !verifier.isPending { stop() }
        }
    }
}
