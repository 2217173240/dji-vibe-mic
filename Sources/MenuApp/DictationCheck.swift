import AppKit
import CoreAudio
import MicAudio
import Observation
import RemoteCore
import SwiftUI

/// Sample during an explicit test or at the edges of an opt-in quick start. Window titles and pixels are never requested.
struct DictationSample {
    let bar: CGWindowID?
    let input: CodexInput
    let running: Bool

    var busy: Bool { bar != nil || input != .idle || running }
    // One-shot evidence only. Missing evidence, a client holding the mic,
    // or an on-screen dictation bar always falls back to the selector.
    static func idleClient(_ audio: AudioRoutes.Snapshot) -> pid_t? {
        guard audio.inputReady, audio.runningKnown, !audio.virtualRunning,
              let device = audio.virtualID else { return nil }
        let clients = NSRunningApplication.runningApplications(withBundleIdentifier: CodexSetup.bundleID)
            .filter { !$0.isTerminated }
        guard clients.count == 1, let client = clients.first,
              let sample = read(app: client, device: device), !sample.busy else { return nil }
        return client.processIdentifier
    }

    var matched: Bool { bar != nil && input == .virtual && running }

    static func read(app: NSRunningApplication, device: AudioDeviceID) -> Self? {
        guard !app.isTerminated, let top = NSScreen.screens.first?.frame.maxY,
              let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                  kCGNullWindowID) as? [[String: Any]] else { return nil }
        let bars = info.compactMap { entry -> CGWindowID? in
            guard entry[kCGWindowOwnerPID as String] as? pid_t == app.processIdentifier,
                  entry[kCGWindowLayer as String] as? Int == 3,
                  let bounds = entry[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: bounds),
                  NSScreen.screens.contains(where: {
                      BeatPlacement.capsule(rect, visible: $0.visibleFrame, screen: $0.frame, top: top) != nil
                  }) else { return nil }
            return entry[kCGWindowNumber as String] as? CGWindowID
        }
        guard bars.count <= 1, let running = try? AudioHardwareDevice(id: device).isRunningInAProcess
        else { return nil }
        return Self(bar: bars.first, input: CodexInput.inspect(app, device: device), running: running)
    }
}

/// Evidence must overlap within one session. Activity of the virtual device alone
/// cannot identify its client, and successful silent writes are not a signal.
struct DictationEvidence {
    private(set) var bar: CGWindowID?
    private(set) var reading = false
    private(set) var virtualActive = false
    private(set) var otherInput = false
    private(set) var writes = 0
    private(set) var signal = false
    private var collecting = false
    private var consecutive = 0
    private var last: DictationSample?
    var passed: Bool { reading && signal }

    mutating func observe(_ sample: DictationSample) -> Bool {
        if let bar, sample.bar != bar { return false }
        if let last, last.running && !sample.running { return false }
        if let last, last.input != .idle && sample.input == .idle { return false }
        if reading && !sample.matched { return false }
        bar = sample.bar
        if sample.matched && last?.matched == true { reading = true }
        virtualActive = virtualActive || sample.running
        if sample.bar != nil && sample.input == .other { otherInput = true }
        collecting = reading && sample.matched
        last = sample
        return true
    }

    mutating func wrote(_ level: Float) {
        guard collecting, level.isFinite else { return }
        writes += 1
        consecutive = level > 0 ? consecutive + 1 : 0
        if consecutive >= 2 { signal = true }
    }

    // The same bar and capture session must still be live. Never toggle
    // on a timer alone, on stale UI during transcription, or on manual tests.
    func mayStop(now: DictationSample, automatic: Bool, uninterrupted: Bool) -> Bool {
        guard automatic, uninterrupted, let bar, now.bar == bar, let last,
              last.bar == bar, last.input == now.input, last.running == now.running else { return false }
        return (reading && now.matched) || (otherInput && now.input == .other && !now.running)
    }
}

@Observable final class DictationCheck {
    enum Phase { case idle, closed, unavailable, busy, paused, source, waiting, manual, listening, stopping, finished, interrupted }
    private(set) var phase = Phase.idle
    private(set) var evidence = DictationEvidence()
    private(set) var needsStop = false
    private(set) var automatic = false
    private var keys = ""
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var session = DictationEvidence()
    var active: Bool { [.waiting, .manual, .listening, .stopping].contains(phase) }

    static func canAutomate(_ shortcut: Shortcut) -> Bool {
        // Only Ctrl-Option + a letter. Never inject Return, editing keys,
        // or application/system commands during setup.
        shortcut.flags == [.maskControl, .maskAlternate] &&
            [0,1,2,3,4,5,6,7,8,9,11,12,13,14,15,16,17,31,32,34,35,37,38,40,45,46].contains(shortcut.key)
    }

    func wrote(_ level: Float) {
        if active { session.wrote(level) }
    }

    func dismiss() {
        guard !active else { return }
        phase = .idle
        needsStop = false
        evidence = DictationEvidence()
    }

    func interrupt() {
        guard active else { return }
        task?.cancel()
        complete()
        needsStop = automatic || evidence.bar != nil
        phase = .interrupted
    }

    @ObservationIgnored private var onEnd: (() -> Void)?

    private func complete() {
        task = nil
        onEnd?()
        onEnd = nil
    }

    func start(_ hub: Hub, onEnd: @escaping () -> Void) {
        guard !active else { return }
        dismiss()
        session = DictationEvidence()
        automatic = false
        let shortcut = hub.bindings[.dictate]
        keys = shortcut.keycaps.joined()
        let apps = NSRunningApplication.runningApplications(withBundleIdentifier: CodexSetup.bundleID)
            .filter { !$0.isTerminated }
        guard let app = apps.first else { phase = .closed; return }
        guard apps.count == 1, hub.audio.inputReady, let device = hub.audio.virtualID,
              let baseline = DictationSample.read(app: app, device: device) else { phase = .unavailable; return }
        guard !baseline.busy, !hub.audio.virtualRunning else { phase = .busy; return }
        guard !hub.paused else { phase = .paused; return }
        guard hub.link == .bluetooth || (hub.preference != .bluetooth && hub.usbAttached &&
            hub.audio.receiver != nil && hub.microphoneAllowed) else { phase = .source; return }

        self.onEnd = onEnd
        automatic = Focus.postTest(shortcut, in: hub.settingsWindow)
        phase = automatic ? .waiting : .manual
        let start = uptimeMS()
        task = Task { [weak self, weak hub] in
            var stamp: [UInt32]?
            var previous = start
            var seenAt: Int?
            var stoppingAt: Int?
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(200)) } catch { return }
                guard !Task.isCancelled, let self, let hub, self.active else { return }
                let now = uptimeMS()
                guard now - previous < 1000, hub.settingsWindow?.isKeyWindow == true,
                      hub.audio.virtualID == device, hub.audio.inputReady,
                      let sample = DictationSample.read(app: app, device: device) else {
                    self.interrupt()
                    return
                }
                previous = now
                if let stoppingAt {
                    if !sample.busy || now - stoppingAt >= 2600 { self.finish(sample); return }
                    continue
                }
                if self.automatic && stamp == nil { stamp = Focus.activity() }
                guard self.session.observe(sample) else { self.finish(sample); return }
                if self.evidence.bar != self.session.bar || self.evidence.reading != self.session.reading
                    || self.evidence.signal != self.session.signal {
                    self.evidence = self.session
                }
                if sample.bar != nil {
                    self.phase = .listening
                    if seenAt == nil { seenAt = now }
                }
                let elapsed = now - (seenAt ?? start)
                let deadline = self.automatic ? (seenAt == nil ? 4600 : 4000) : 12000
                guard elapsed >= deadline || (self.automatic && elapsed >= 2200 && self.evidence.passed)
                        || (self.automatic && elapsed >= 800 && self.evidence.otherInput) else { continue }
                if self.session.mayStop(now: sample, automatic: self.automatic,
                    uninterrupted: stamp == Focus.activity()), Focus.postTest(shortcut, in: hub.settingsWindow) {
                    self.phase = .stopping
                    stoppingAt = now
                } else {
                    self.finish(sample)
                    return
                }
            }
        }
    }

    private func finish(_ sample: DictationSample) {
        evidence = session
        needsStop = sample.input != .idle || (sample.bar != nil && (sample.running || !evidence.virtualActive))
            || (automatic && evidence.bar == nil)
        phase = .finished
        complete()
    }

    func message(_ hub: Hub) -> String {
        switch phase {
        case .idle: return ""
        case .closed: return localized("请打开 Codex 桌面端，再试一次。")
        case .unavailable: return hub.audio.inputReady ? localized("无法确认听写状态，请只保留一个 Codex 实例后重试。") : hub.audioHint
        case .busy: return localized("听写条仍在显示或麦克风已被占用。请结束当前录音后重试。")
        case .source:
            if hub.preference != .bluetooth && hub.usbAttached && !hub.microphoneAllowed { return hub.audioHint }
            return localized("请先连接 DJI 发射器或 USB 接收器。")
        case .paused: return localized("请先启动监听，再测试听写。")
        case .waiting: return localized("已发送 \(keys)，正在等待听写条…")
        case .manual: return Focus.authorized && !Self.canAutomate(hub.bindings[.dictate])
            ? localized("此组合键仅手动测试。请按 \(keys) 开始听写。")
            : localized("无法自动发键。请用键盘按 \(keys) 开始听写。")
        case .listening: return automatic ? localized("已唤醒。可轻触麦克风检查电平，请保持窗口在前。")
            : localized("已唤醒。轻触麦克风检查电平，再按 \(keys) 结束。")
        case .stopping: return localized("正在确认听写已结束…")
        case .interrupted: return localized("检测已中断。请保持设备连接和设置窗口在前。")
        case .finished:
            if evidence.bar == nil && !automatic && !evidence.virtualActive {
                return localized("未检测到听写。请重试并按 \(keys)，或查看「诊断」中的发键权限。")
            }
            if evidence.bar == nil {
                return localized("未检测到听写条。请核对「全局听写 → 单击快捷键」是否为 \(keys)。")
            }
            if !evidence.reading {
                if evidence.virtualActive && !evidence.otherInput {
                    return localized("虚拟麦克风有活动，但无法确认来自 Codex。请关闭其他录音后重试。")
                }
                return localized("未确认 Codex 读取虚拟输入。请在「语音 → 麦克风」选择「\(VM_DEVICE_NAME) (Virtual)」。")
            }
            if evidence.passed { return localized("已确认 Codex 读取虚拟麦克风，且有音频信号。") }
            if evidence.writes > 0 { return localized("音频已送达，电平过低。请检查静音，轻触麦克风后重试。") }
            if hub.usbAttached && !hub.microphoneAllowed && hub.link != .bluetooth { return hub.audioHint }
            return localized("没有收到音频帧。请检查 DJI 连接并重新连接。")
        }
    }

    var summary: String {
        guard phase != .idle else { return "" }
        let status = [evidence.bar != nil, evidence.reading, evidence.signal].map { $0 ? "yes" : "-" }
        return " · check \(phase) bar/input/signal " + status.joined(separator: "/")
    }

    var reminder: String { localized("若听写仍在进行，请按 \(keys) 结束。") }
}

struct DictationResult: View {
    let hub: Hub
    private var check: DictationCheck { hub.dictation }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                if check.active || check.phase == .finished || check.phase == .interrupted {
                    stage("听写条", check.evidence.bar != nil, firstMissing: true)
                    stage("虚拟输入", check.evidence.reading, firstMissing: check.evidence.bar != nil)
                    stage("音频信号", check.evidence.signal, firstMissing: check.evidence.reading)
                } else {
                    Text(check.message(hub)).foregroundStyle(.secondary)
                }
                Spacer()
                if check.active {
                    ProgressView().controlSize(.small)
                } else {
                    Button { check.dismiss() } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel("完成")
                }
            }
            if check.active || check.phase == .finished || check.phase == .interrupted {
                Text(check.message(hub)).foregroundStyle(.secondary)
            }
            if check.needsStop { Text(check.reminder).fontWeight(.medium) }
        }
        .font(.callout)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 9)
    }

    private func stage(_ name: LocalizedStringKey, _ passed: Bool, firstMissing: Bool) -> some View {
        let failed = !passed && firstMissing && check.phase == .finished
        return HStack(spacing: 4) {
            Image(systemName: passed ? "checkmark.circle.fill" : failed ? "exclamationmark.circle.fill" : "circle")
                .foregroundStyle(passed ? Color.green : failed ? Color.orange : Color.secondary)
            Text(name)
        }.accessibilityElement(children: .combine)
    }
}
