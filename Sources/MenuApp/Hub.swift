import AppKit
import AVFoundation
import MicAudio
import CoreBluetooth
import Observation
import ServiceManagement
import RemoteCore

extension TapAction {
    var name: String {
        switch self {
        case .dictate: localized("听写")
        case .send: localized("发送")
        case .undo: localized("撤销")
        }
    }
    var label: String {
        switch self {
        case .dictate: localized("第一拍")
        case .send: localized("第三拍")
        case .undo: localized("第二拍")
        }
    }

}

@Observable
final class Hub {
    @ObservationIgnored private let bluetooth = Bluetooth()
    @ObservationIgnored private let usb = USB()
    @ObservationIgnored private let routes = AudioRoutes()
    @ObservationIgnored private let input = Interaction()
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var ticker: Timer?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var lockTokens: [NSObjectProtocol] = []
    @ObservationIgnored private var lifecycleActive = false
    @ObservationIgnored private var promptedForAccessibility = false
    private var guide: CodexSetup?
    var showingGuide: Bool { guide != nil }
    var requiresCalibration: Bool { link == .bluetooth && calibratedDelay == nil }
    var showsShortcutAccess: Bool { link != nil && !paused && !suspended && !requiresCalibration }
    let update: SoftwareUpdate
    private(set) var reconnects = 0
    private(set) var audioFailures = 0
    private(set) var interruptedReports = 0
    private enum Suspension { case session, displays, system, lock }
    @ObservationIgnored private var suspensions: Set<Suspension> = []
    private var suspended: Bool { !suspensions.isEmpty }
    @ObservationIgnored private var refreshing = false
    @ObservationIgnored private var lastInventory = 0
    @ObservationIgnored private var closingDevices = false
    @ObservationIgnored private let writer = AudioWriter()
    @ObservationIgnored private let receiver = ReceiverAudio()
    @ObservationIgnored private var retryAudioAt = 0
    @ObservationIgnored private var failedRoute: AudioRoute?
    private(set) var stream: AudioRoute?
    private(set) var microphoneAllowed = false

    var preference: Preference {
        didSet {
            defaults.set(preference.rawValue, forKey: "link")
            reconnect()
        }
    }
    var transmitter: String {
        didSet {
            defaults.set(transmitter, forKey: "transmitter")
            reconnect()
        }
    }
    @ObservationIgnored var selectorVisible: () -> Bool = { true }
    @ObservationIgnored var displayBeat: (Beat?) -> Void = { _ in }
    var beatTint: BeatTint {
        didSet { defaults.set(beatTint.rgb, forKey: "beatTint") }
    }
    var pace: Pace {
        didSet {
            defaults.set(pace.rawValue, forKey: "pace")
            input.reset(pace)
            loadCalibration()
            if lifecycleActive { refreshShortcutAccess() }
        }
    }
    var paused: Bool = false {
        didSet {
            defaults.set(paused, forKey: "paused")
            update.setPaused(paused)
            if paused { stopDevices() } else { refresh() }
        }
    }
    private(set) var bindings: Bindings
    private(set) var radioState: Bluetooth.State = .off
    private(set) var transmitters: [Bluetooth.Transmitter] = []
    private(set) var deviceName = "DJI Mic Mini"
    private(set) var usbState: USB.State = .off
    private(set) var usbInventory: USB.Inventory = .missing
    var usbAttached: Bool { usbInventory.attached }
    private(set) var audio = AudioRoutes.Snapshot()
    private(set) var accessibility = false
    private(set) var bluetoothAccess = false
    private(set) var usbAccess = false
    private(set) var link: Link?
    private(set) var audioError: Int32?
    private(set) var loginEnabled = false
    struct Notice: Identifiable {
        let title: String
        let detail: String
        var id: String { title }
    }
    var notice: Notice?
    @ObservationIgnored weak var menuWindow: NSWindow?
    @ObservationIgnored weak var settingsWindow: NSWindow?
    var menuVisible: Bool { menuWindow?.isVisible == true }
    func menuChanged() {
        cancelCalibration()
        input.cancel()
    }
    private(set) var calibration: Calibration?
    private(set) var calibratedDelay: Int?
    @ObservationIgnored private var profile: CalibrationProfile?
    @ObservationIgnored private var profileDevice: String?
    var canCalibrate: Bool { practicing && link == .bluetooth && !paused && !suspended && !update.installing }

    // A background connection alone must never take focus. The first clean
    // wake can open settings, but cannot also count as a calibration sample.
    @ObservationIgnored var openCalibration: () -> Void = {}

    func guideCalibration(onWake: Bool = false) {
        guard requiresCalibration, let profile, calibration == nil else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.requiresCalibration, self.profile == profile,
                  self.calibration == nil, !self.paused, !self.suspended, !self.update.installing,
                  !self.menuVisible, !self.showingGuide, self.editing == nil, self.notice == nil,
                  self.profileDevice == self.bluetooth.liveTransmitter else { return }
            if onWake {
                guard !self.practicing, self.taps == 1 else { return }
                if self.settingsWindow?.isKeyWindow != true { self.openCalibration() }
            }
            guard self.settingsWindow?.isKeyWindow == true else { return }
            self.startGuidedCalibration()
        }
    }

    func startGuidedCalibration() {
        guard requiresCalibration, calibration == nil, !paused, !suspended, !update.installing,
              profile != nil, !showingGuide, editing == nil else { return }
        section = .practice
        if !practicing { practicing = true }
        beginCalibration()
    }

    private func loadCalibration() {
        cancelCalibration()
        profile = profileDevice.map { CalibrationProfile(transmitter: $0, pace: pace, defaults: defaults) }
        calibratedDelay = profile?.load(defaults)
        input.setBluetoothDelay(calibratedDelay ?? BeatTiming.defaultDelay)
        if requiresCalibration {
            accessibility = false
            guideCalibration()
        }
    }

    func beginCalibration() {
        guard canCalibrate, profile != nil, !lifecycleActive || profileDevice == bluetooth.liveTransmitter else { return }
        cancelCalibration()
        input.reset(pace, changedDevice: true)
        result = nil
        calibration = Calibration(pace: pace) { [weak settingsWindow] in
            guard let window = settingsWindow else { return false }
            return window.isKeyWindow && window.isVisible && !window.isMiniaturized
                && window.occlusionState.contains(.visible)
        }
    }

    func cancelCalibration() {
        guard let calibration else { return }
        calibration.stop()
        self.calibration = nil
        input.reset(pace, changedDevice: true)
    }

    func applyCalibration() {
        guard canCalibrate, let delay = calibration?.approvedDelay,
              profileDevice == bluetooth.liveTransmitter else { return }
        profile?.save(delay, in: defaults)
        loadCalibration()
    }

    func resetCalibration() {
        guard canCalibrate, profileDevice == bluetooth.liveTransmitter else { return }
        profile?.save(nil, in: defaults)
        loadCalibration()
    }

    var practicing = false {
        didSet {
            cancelCalibration()
            input.practicing = practicing
            result = nil
            previewLevel = 0
            writer.showMeter(practicing)
            if oldValue && !practicing { refreshShortcutAccess() }
        }
    }
    var taps = 0
    var result: TapAction?
    var previewLevel: Float = 0
    var resultIndex = 0
    var editing: TapAction? { didSet { input.cancel() } }
    var shortcutIssue: String?
    var section: Section {
        didSet {
            guard section != oldValue else { return }
            cancelSetup()
            defaults.set(section.rawValue, forKey: "lastPane")
            editing = nil
            shortcutIssue = nil
            practicing = section == .practice
        }
    }
    // These raw values are also stored by earlier releases. Only translate the title.
    enum Section: String, CaseIterable {
        case device = "设备", shortcuts = "快捷键", practice = "试按"
        var title: String { localizedKey(rawValue) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        update = SoftwareUpdate(defaults: defaults)
        section = Section(rawValue: defaults.string(forKey: "lastPane") ?? "") ?? .device
        preference = Preference(rawValue: defaults.string(forKey: "link") ?? "") ?? .automatic
        transmitter = defaults.string(forKey: "transmitter") ?? ""
        beatTint = BeatTint(rgb: defaults.object(forKey: "beatTint") as? Int ?? BeatTint.standard.rgb)
        pace = Pace.restored(defaults.integer(forKey: "pace"))
        paused = defaults.bool(forKey: "paused")
        if let data = defaults.data(forKey: "shortcuts"),
            let decoded = try? JSONDecoder().decode([TapAction: Shortcut].self, from: data)
        {
            bindings = Bindings(decoded)
        } else {
            bindings = Bindings()
        }
    }

    var hasAudioPath: Bool {
        guard audioError == nil, audio.inputReady else { return false }
        switch link {
        case .bluetooth: return audio.bluetoothAvailable
        case .usb:
            return microphoneAllowed && audio.receiver != nil && (!audio.virtualRunning || stream != nil)
        case nil: return false
        }
    }

    var ready: Bool { showsShortcutAccess && accessibility && hasAudioPath }

    /// Connection status stays separate from permissions and audio readiness.
    var bluetoothStatus: String {
        if paused { return localized("已暂停") }
        if !bluetoothAccess { return localized("未授权") }
        if audio.hfpRunning { return localized("音频占用中") }
        switch radioState {
        case .needsAccess: return localized("未授权")
        case .poweredOff: return localized("蓝牙已关闭")
        case .ambiguous: return localized("请选择发射器")
        case .connecting: return localized("连接中…")
        case .retrying: return localized("重连中…")
        case .busy: return localized("音频占用中")
        case .unsupported: return localized("不支持此通道")
        case .live: return localized("已连接")
        default: return localized("未连接")
        }
    }

    var status: String {
        if paused { return localized("已暂停") }
        if requiresCalibration { return localized("需要校准") }
        if let link { return link == .usb ? localized("USB 已连接") : localized("蓝牙已连接") }
        if preference != .bluetooth {
            switch usbInventory {
            case .multiple: return localized("多个 USB 接收器")
            case .single(location: nil): return localized("请检查 USB 连接")
            default: break
            }
        }
        if preference == .usb || (usbAttached && preference != .bluetooth) {
            if usbState == .busy { return localized("USB 被占用") }
            if usbState == .needsAccess { return localized("USB 未授权") }
            if usbAttached { return localized("USB 连接中") }
            return localized("USB 未连接")
        }
        if !bluetoothAccess { return localized("蓝牙未授权") }
        return bluetoothStatus
    }

    // The HAL device has one system-wide name, independent of app language.
    var deviceNameHint: String { localized("系统设备名称：\(VM_DEVICE_NAME)") }

    func codexHint(spoken: Bool = false) -> String {
        let shortcut = bindings[.dictate]
        let keys = spoken ? shortcut.spoken : shortcut.keycaps.joined()
        return localized("在「语音」中选择「\(VM_DEVICE_NAME)」，将全局听写的「单击快捷键」设为 \(keys)。")
    }

    var streamLabel: String {
        if !audio.inputReady { return localizedKey(audio.component.rawValue) }
        guard audio.virtualRunning else { return localized("待机") }
        switch stream?.source {
        case .bluetooth: return localized("蓝牙输入中")
        case .usb: return localized("USB 输入中")
        case nil: return localized("静音")
        }
    }

    var usbConnectionIssue: String? {
        switch usbInventory {
        case .multiple: localized("请只接入一个 USB 接收器。")
        case .single(location: nil): localized("请检查接收器与 USB 数据线。")
        default: nil
        }
    }

    var hint: String? {
        if paused { return nil }
        if let audioError { return localized("音频传输暂时中断（\(String(audioError))），将自动重试。") }
        if link == .usb, audio.receiver == nil { return localized("请检查接收器与 USB 数据线。") }
        if requiresCalibration { return localized("完成蓝牙校准后，才能用配对键发送快捷键。") }
        if link != nil {
            if !accessibility { return localized("允许向当前输入框发送快捷键。") }
            return nil
        }
        if preference != .bluetooth, let usbConnectionIssue { return usbConnectionIssue }
        if usbState == .needsAccess { return localized("允许输入监控，以便通过 USB 识别发射器上的配对键。") }
        if usbState == .busy { return localized("接收器按键暂时不可用，稍后自动重试。") }
        if preference == .usb { return localized("用数据线将接收器接入这台 Mac。") }
        if audio.hfpRunning { return localized("其他应用正在使用 DJI 蓝牙通话音频，空闲后自动重连。") }
        if !bluetoothAccess { return localized("允许蓝牙访问，以连接 DJI Mic Mini。") }
        switch radioState {
        case .ambiguous: return localized("选择一枚发射器，或只保留一枚连接后重新启动监听。")
        case .poweredOff: return localized("打开系统蓝牙后会自动重连。")
        case .connecting: return localized("正在确认发射器的配对键数据。")
        case .retrying: return localized("请保持发射器开机，稍后会自动重连。")
        case .unsupported: return localized("只支持一代 DJI Mic Mini 的标准串口。")
        default: return localized("长按配对键约 2 秒，在系统蓝牙设置中连接发射器。")
        }
    }

    var audioHint: String {
        switch audio.component {
        case .missing, .damaged, .mismatch:
            return localized("请按修复说明重新安装与当前版本配套的音频组件。")
        case .unloaded:
            return localized("组件已安装，系统尚未加载。请在方便时重新启动 Mac。")
        case .stale:
            return localized("系统仍在使用旧版组件。请在方便时重新启动 Mac。")
        case .unavailable:
            return localized("当前组件无法接收声音。请先重新检查，若仍不可用，请查看修复说明。")
        case .ready: break
        }
        if paused && audio.inputReady {
            return localized("暂停期间听写麦克风保持静音。启动监听后，在听写应用中选择「\(VM_DEVICE_NAME)」。")
        }
        if preference != .bluetooth, usbAttached, !microphoneAllowed {
            return localized("USB 转接需允许麦克风访问。仅在听写麦克风被使用时读取已识别的 DJI 接收器。")
        }
        if audio.virtualRunning && stream == nil {
            return localized("当前没有可用音源，听写麦克风保持静音。恢复连接后自动继续。")
        }
        return localized("只在听写应用中选择此输入。按需传输声音，不改系统输入和输出。")
    }

    func configureCodex() {
        guard section == .device, audio.inputReady, !suspended, !showingGuide, !update.installing else { return }
        input.cancel()
        let window = CodexSetup(shortcut: bindings[.dictate]) { [weak self] in
            guard let self else { return }
            self.guide = nil
            // Discard any button sequence that started while configuring.
            self.input.reset(self.pace, changedDevice: true)
            self.refreshShortcutAccess()
        }
        guide = window
        window.show()
    }

    func cancelSetup() { guide?.close() }
    func refreshGuideLanguage() { guide?.render() }

    func prepareControls() {
        input.reset(pace)
        input.canSend = { [weak self] in
            guard let self else { return false }
            return self.ready && !self.practicing && !self.menuVisible && self.editing == nil && !self.showingGuide
        }
        input.selectorVisible = { [weak self] in self?.selectorVisible() == true }
        input.onBeat = { [weak self] beat in
            guard let self else { return }
            let enabled = !self.suspended && !self.menuVisible
                && !self.showingGuide && self.editing == nil && (self.practicing || self.ready)
            self.displayBeat(enabled ? beat : nil)
        }
        input.onProgress = { [weak self] count in
            guard let self, self.taps != count else { return }
            self.taps = count
            if count == 1 && !self.practicing { self.guideCalibration(onWake: true) }
            if count > 0 { self.result = nil }
        }
        input.onResult = { [weak self] gesture, focus in
            guard let self else { return }
            if self.practicing {
                self.result = gesture
                self.resultIndex += 1
            } else if self.ready, let focus {
                _ = focus.send(self.bindings[gesture])
            }
        }
    }

    func start() {
        guard !lifecycleActive else { return }
        lifecycleActive = true
        prepareControls()
        update.safeToReplace = { [weak self] in
            guard let self else { return false }
            return !self.suspended && !self.input.isPending && self.calibration == nil && self.editing == nil && self.stream == nil
                && !self.showingGuide
        }
        update.start(paused: paused)
        bluetooth.changed = { [weak self] in
            guard let self, !self.refreshing else { return }
            self.sync()
            // Immediately release or reacquire the HID interface on handover.
            DispatchQueue.main.async { [weak self] in self?.refresh() }
        }
        usb.changed = { [weak self] in
            guard let self, !self.refreshing else { return }
            self.sync()
            if self.usbState == .waiting {
                DispatchQueue.main.async { [weak self] in self?.refresh() }
            }
        }
        routes.onChange = { [weak self] in self?.refresh() }
        routes.onRestart = { [weak self] in self?.reconnect() }
        bluetooth.received = { [weak self] event in
            guard let self, self.link == .bluetooth else { return }
            switch event {
            case .signal(let signal, let arrived):
                if case .discontinuity = signal { self.interruptedReports &+= 1 }
                if let calibration = self.calibration {
                    guard self.canCalibrate, self.profileDevice == self.bluetooth.liveTransmitter else {
                        self.cancelCalibration()
                        return
                    }
                    calibration.receive(signal, arrived: arrived)
                } else {
                    self.input.receive(signal, arrived: arrived)
                }
            case .audioError(let code):
                if self.stream?.source == .bluetooth { self.audioFailed(code) }
            case .stalled:
                self.cancelCalibration()
                self.input.reset(self.pace)
            }
        }
        usb.invalidTime = { [weak self] in
            guard let self, self.link == .usb else { return }
            self.input.reset(self.pace, changedDevice: true)
        }
        usb.edge = { [weak self] down, time in
            if self?.link == .usb { self?.input.usb(down, at: time) }
        }
        let center = NSWorkspace.shared.notificationCenter
        func listen(_ event: NSNotification.Name, _ action: @escaping @MainActor (Hub) -> Void) {
            let token = center.addObserver(forName: event, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { if let self { action(self) } }
            }
            observers.append(token)
        }
        listen(NSWorkspace.didActivateApplicationNotification) { hub in
            if NSWorkspace.shared.frontmostApplication?.processIdentifier != getpid() { hub.cancelCalibration() }
            hub.input.cancel()
            guard hub.showingGuide, let front = NSWorkspace.shared.frontmostApplication,
                front.processIdentifier != getpid(), front.bundleIdentifier != CodexSetup.bundleID
            else { return }
            hub.cancelSetup()
        }
        // Locking the console need not put a display to sleep. These
        // notifications complement the workspace sleep and session events.
        for locked in [true, false] {
            let name = Notification.Name(locked ? "com.apple.screenIsLocked" : "com.apple.screenIsUnlocked")
            let token = DistributedNotificationCenter.default().addObserver(forName: name, object: nil, queue: .main)
            {
                [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if locked {
                        self.suspensions.insert(.lock)
                        self.stopDevices()
                    } else {
                        self.suspensions.remove(.lock)
                        if !self.suspended { self.refresh() }
                    }
                }
            }
            lockTokens.append(token)
        }
        let transitions: [(Suspension, Notification.Name, Notification.Name)] = [
            (.system, NSWorkspace.willSleepNotification, NSWorkspace.didWakeNotification),
            (.displays, NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification),
            (
                .session, NSWorkspace.sessionDidResignActiveNotification,
                NSWorkspace.sessionDidBecomeActiveNotification
            ),
        ]
        for (reason, sleep, wake) in transitions {
            listen(sleep) { hub in
                hub.suspensions.insert(reason)
                hub.stopDevices()
            }
            listen(wake) { hub in
                hub.suspensions.remove(reason)
                if !hub.suspended { hub.refresh() }
            }
        }
        // A background upgrade can relaunch us after the sleep event.
        if CGDisplayIsAsleep(CGMainDisplayID()) != 0 { suspensions.insert(.displays) }
        refresh()
    }

    func stop() {
        lifecycleActive = false
        update.stop()
        ticker?.invalidate()
        ticker = nil
        observers.forEach { NSWorkspace.shared.notificationCenter.removeObserver($0) }
        observers.removeAll()
        lockTokens.forEach { DistributedNotificationCenter.default().removeObserver($0) }
        lockTokens.removeAll()
        stopDevices()
        routes.stop()
    }

    private var monitoring: Bool { lifecycleActive && !suspended && !paused && !closingDevices }

    private func scheduleCheck() {
        ticker?.invalidate()
        ticker = nil
        let btObserved = preference == .usb || !bluetoothAccess || bluetooth.watchingConnections
        guard
            let plan = WakePlan.next(
                enabled: monitoring, lastInventory: lastInventory, clientRunning: audio.virtualRunning,
                observing: routes.observingAll && btObserved,
                heartbeat: bluetooth.heartbeat, radioRetry: bluetooth.checkAt,
                usbRetry: usb.checkAt, audioRetry: failedRoute == nil ? nil : retryAudioAt
            )
        else { return }
        let delay = max(0.05, Double(plan.deadline - uptimeMS()) / 1000)
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.monitoring else { return }
                if plan.work == .heartbeat {
                    self.bluetooth.checkHealth()
                    self.scheduleCheck()
                } else {
                    self.refresh()
                }
            }
        }
        timer.tolerance = min(delay * 0.1, 2)
        RunLoop.main.add(timer, forMode: .common)
        ticker = timer
    }

    private func stopDevices() {
        closingDevices = true
        cancelSetup()
        refreshing = true
        routes.stop()
        input.reset(pace)
        bluetooth.stop()
        usb.stop()
        refreshing = false
        sync()
        closingDevices = false
    }

    func reconnect() {
        guard lifecycleActive else { return }
        audioError = nil
        failedRoute = nil
        stopDevices()
        bluetooth.retry()
        refresh()
    }

    func refresh(force: Bool = false) {
        guard lifecycleActive, !suspended, !refreshing else { return }
        refreshing = true
        lastInventory = uptimeMS()
        routes.update(observeChanges: monitoring, force: force)
        bluetoothAccess = Bluetooth.allowed
        usbAccess = USB.allowed
        let inventory = USB.inventory
        if inventory != usbInventory, link == .usb { input.reset(pace, changedDevice: true) }
        usbInventory = inventory
        microphoneAllowed = ReceiverAudio.allowed
        loginEnabled = SMAppService.mainApp.status == .enabled
        if monitoring {
            if preference != .usb {
                bluetooth.refresh(preferred: transmitter, hfpBusy: routes.state.hfpRunning)
            } else {
                bluetooth.stop()
            }
            if preference != .bluetooth && !(bluetooth.state == .live && routes.state.bluetoothAvailable) {
                usb.refresh(usbInventory)
            } else {
                usb.stop()
            }
        }
        refreshing = false
        sync(refreshAccess: true)
    }

    private func sync(refreshAccess: Bool = false) {
        guard !refreshing else { return }
        if !routes.state.inputReady { cancelSetup() }
        if (radioState != .retrying && bluetooth.state == .retrying)
            || (usbState != .busy && usb.state == .busy)
        {
            reconnects &+= 1
        }
        radioState = bluetooth.state
        usbState = usb.state
        transmitters = bluetooth.devices
        deviceName = bluetooth.name
        if audio != routes.state {
            if audio.virtualID != routes.state.virtualID || audio.receiver != routes.state.receiver
                || audio.hfpRunning != routes.state.hfpRunning
                || audio.component != routes.state.component || audio.virtualWritable != routes.state.virtualWritable
            {
                input.cancel()
            }
            audio = routes.state
        }
        let usbLive = usbState == .live
        let btLive = radioState == .live && !audio.hfpRunning && (!usbLive || audio.inputReady)
        let next = preference.select(bluetooth: btLive, usb: usbLive)
        let changed = setControlLink(next, transmitter: bluetooth.liveTransmitter)
        if changed || refreshAccess || !showsShortcutAccess { refreshShortcutAccess() }
        updateStream()
    }

    @discardableResult
    func setControlLink(_ next: Link?, transmitter: String?) -> Bool {
        let device = next == .bluetooth ? transmitter : nil
        guard link != next || profileDevice != device else { return false }
        input.reset(pace, changedDevice: true)
        link = next
        profileDevice = device
        loadCalibration()
        return true
    }

    // A physical link can become ready during practice or setup. Defer
    // even the non-prompting check until shortcuts can be used again.
    private func refreshShortcutAccess() {
        guard showsShortcutAccess else {
            if accessibility { accessibility = false }
            return
        }
        guard !showingGuide, !practicing, !closingDevices else { return }
        let trusted = Focus.allowed
        if accessibility != trusted { input.cancel(); accessibility = trusted }
    }

    private func updateStream() {
        defer { scheduleCheck() }
        var desired = audio.route(
            preference: preference, bluetoothLive: radioState == .live,
            usbAttached: usbAttached, microphoneAllowed: microphoneAllowed,
            enabled: monitoring)
        if let failedRoute {
            if desired == failedRoute && uptimeMS() < retryAudioAt {
                desired = nil
            } else {
                self.failedRoute = nil
                audioError = nil
            }
        }
        guard stream != desired else { return }
        let old = stream
        stream = desired
        previewLevel = 0
        let feed = writer.open(desired?.device) { [weak self] event in
            guard let self else { return }
            switch event {
            case .level(let value): if self.practicing { self.previewLevel = value }
            case .error(let code): self.audioFailed(code)
            }
        }
        if case .usb = old?.source { receiver.configure(nil, feed: nil) }
        if old?.source == .bluetooth { bluetooth.configureAudio(nil) }
        switch desired?.source {
        case .bluetooth: bluetooth.configureAudio(feed)
        case .usb(let source):
            receiver.configure(source, feed: feed) { [weak self] in self?.audioFailed(-2) }
        case nil: break
        }
    }

    private func audioFailed(_ code: Int32) {
        guard let stream else { return }
        input.cancel()
        audioFailures &+= 1
        failedRoute = stream
        audioError = code
        retryAudioAt = uptimeMS() + 2_000
        updateStream()
    }

    var usesBluetoothTiming: Bool {
        link == .bluetooth || (link == nil && preference != .usb)
    }

    func tap() {
        guard practicing, calibration == nil else { return }
        input.previewTap(bluetooth: usesBluetoothTiming)
    }

    func setLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            if SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        } catch {
            notice = Notice(
                title: localized("无法更新登录项"), detail: localized("请将应用移到“应用程序”文件夹，再到系统设置中允许登录时打开。"))
        }
        loginEnabled = SMAppService.mainApp.status == .enabled
    }

    func save(_ shortcut: Shortcut, for gesture: TapAction) {
        guard shortcut.valid else { shortcutIssue = localized("字母或数字请配合修饰键使用。"); return }
        guard bindings.assign(shortcut, to: gesture) else {
            shortcutIssue = localized("另一个动作已使用此快捷键。"); return
        }
        defaults.set(try? JSONEncoder().encode(bindings.stored), forKey: "shortcuts")
        editing = nil
        shortcutIssue = nil
        input.reset(pace)
    }

    func resetBindings() {
        bindings = Bindings()
        defaults.removeObject(forKey: "shortcuts")
        editing = nil
        shortcutIssue = nil
        input.reset(pace)
    }

    func grantBluetooth() {
        if CBManager.authorization == .notDetermined {
            bluetooth.requestAccess()
        } else {
            settings("com.apple.preference.security?Privacy_Bluetooth")
        }
    }

    func grantAccessibility() {
        guard showsShortcutAccess, !accessibility, !showingGuide, !practicing else { return }
        if promptedForAccessibility {
            settings("com.apple.preference.security?Privacy_Accessibility")
        } else {
            promptedForAccessibility = true
            Focus.request()
        }
    }

    func grantUSB() {
        if USB.needsPrompt {
            USB.request()
        } else {
            settings("com.apple.preference.security?Privacy_ListenEvent")
        }
    }

    func grantMicrophone() {
        if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
            Task {
                _ = await AVCaptureDevice.requestAccess(for: .audio)
                refresh()
            }
        } else {
            settings("com.apple.preference.security?Privacy_Microphone")
        }
    }

    var diagnosticSummary: String {
        let os = ProcessInfo.processInfo.operatingSystemVersion
        let shortcutAccess = showsShortcutAccess ? (accessibility ? "yes" : "no") : "inactive"
        let permissions = [shortcutAccess] + [bluetoothAccess, usbAccess, microphoneAllowed].map { $0 ? "yes" : "no" }
        return [
            "Version \(update.current) · macOS \(os.majorVersion).\(os.minorVersion).\(os.patchVersion)",
            "Link \(paused ? "paused" : (link?.rawValue ?? "offline"))",
            "Input \(streamLabel) · expected \(VM_DRIVER_VERSION)",
            "Accessibility/Bluetooth/HID/USB audio " + permissions.joined(separator: "/"),
            "Retries \(reconnects) · signal gaps \(interruptedReports) · audio errors \(audioFailures)",
        ].joined(separator: "\n")
    }

    func copyDiagnostics() {
        let board = NSPasteboard.general
        board.prepareForNewContents(with: .currentHostOnly)
        board.setString(diagnosticSummary, forType: .string)
    }

    #if DEBUG
        // Documentation only. No device connection, saved profile or shortcuts.
        func previewCalibration() {
            setControlLink(.bluetooth, transmitter: "preview")
            final class Clock { var value = 0 }
            let clock = Clock()
            let session = Calibration(pace: pace, now: { clock.value }, windowVisible: { true })
            let wake = uptimeMS() - 530
            for index in -16...3 {
                clock.value = wake + index * Clicks.reportMS
                session.receive(.button(pressed: index == 0, milliseconds: clock.value), arrived: clock.value)
            }
            calibration = session
        }

        func inspectComponent() {
            routes.update(observeChanges: false, force: true)
            audio = routes.state
        }

    #endif

    func settings(_ pane: String) {
        if let url = URL(string: "x-apple.systempreferences:" + pane) { NSWorkspace.shared.open(url) }
    }
}
