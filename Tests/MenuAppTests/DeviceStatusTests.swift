import Foundation
import RemoteCore
import Testing
@testable import MenuApp

@MainActor @Test func aButtonWithoutAnAudioPathUsesTheSlashedBadge() throws {
    let domain = "menu.badge." + UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let hub = Hub(defaults: defaults)
    #expect(hub.menuIconName == "TransmitterIdleTemplate")
    hub.setControlLink(.bluetooth, transmitter: "unit")
    #expect(hub.menuIconName == "TransmitterIdleTemplate")
    hub.setControlLink(.usb, transmitter: nil)
    #expect(hub.menuIconName == "TransmitterIdleTemplate")
    hub.paused = true
    #expect(hub.menuIconName == "TransmitterIdleTemplate")
}

@Test func activeMicrophoneRequiresAReaderAndACurrentRoute() {
    let bt = AudioRoute(device: 77, source: .bluetooth)
    let usb = AudioRoute(device: 77, source: .usb(Receiver(uid: "unit", name: "test")))
    var audio = AudioRoutes.Snapshot(virtualID: 77, virtualWritable: true, component: .ready)
    #expect(audio.activeSource(route: bt, paused: false) == nil)
    audio.virtualRunning = true
    #expect(audio.activeSource(route: bt, paused: false) == .bluetooth)
    #expect(audio.activeSource(route: usb, paused: false) == usb.source)
    #expect(audio.activeSource(route: usb, paused: true) == nil)
    #expect(audio.activeSource(route: nil, paused: false) == nil)
    audio.runningKnown = false
    #expect(audio.activeSource(route: bt, paused: false) == nil)
    audio.runningKnown = true
    audio.virtualID = 78
    #expect(audio.activeSource(route: bt, paused: false) == nil)
    audio.virtualID = 77
    audio.component = .stale
    #expect(audio.activeSource(route: bt, paused: false) == nil)
}

@MainActor @Test func calibratedPhysicalWakeRemainsVisibleAfterLeavingPracticeOrClosingSettings() throws {
    final class Clock { var time = 5000 }
    for section in [Hub.Section.device, .shortcuts, .practice] {
        let domain = "selector." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        CalibrationProfile(transmitter: "unit", pace: .normal, defaults: defaults).save(550, in: defaults)
        let clock = Clock()
        let input = Interaction(now: { clock.time })
        let hub = Hub(defaults: defaults, input: input)
        hub.prepareControls()
        hub.setControlLink(.bluetooth, transmitter: "unit")
        hub.section = .practice
        hub.section = section
        if section == .practice { hub.practicing = false } // windowWillClose
        var shown: Beat?
        var blocked = 0
        hub.displayBeat = { shown = $0 }
        hub.selectorVisible = { shown != nil }
        hub.displayBlocked = { blocked += 1 }
        #expect(hub.controlsEnabled && hub.canPresentSelector && !hub.ready)
        for tick in 0...46 {
            clock.time = 5000 + tick * 110
            input.receive(.button(pressed: tick == 15 || tick == 29, milliseconds: tick * 110),
                          arrived: clock.time)
            if tick == 16 { #expect(shown?.armed == true) }
            if tick == 29 { #expect(shown?.selection == .dictate) }
        }
        #expect(blocked == 1 && hub.lastDelivery == .audio)
        #expect(shown == nil && !input.isPending)
        hub.setControlLink(nil, transmitter: nil)
        #expect(!hub.canPresentSelector)
    }
}

@MainActor @Test func openingTheMenuCancelsAnArmedSelectorBeforeThePanelAppears() throws {
    final class Clock { var time = 5000 }
    let domain = "menu.handoff." + UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    CalibrationProfile(transmitter: "unit", pace: .normal, defaults: defaults).save(550, in: defaults)
    let clock = Clock()
    let input = Interaction(now: { clock.time })
    let hub = Hub(defaults: defaults, input: input)
    hub.prepareControls()
    hub.setControlLink(.bluetooth, transmitter: "unit")
    var shown: Beat?
    hub.displayBeat = { shown = $0 }
    hub.selectorVisible = { shown != nil }
    input.onResult = { _, _ in Issue.record("A menu handoff must discard the pending action") }
    for tick in 0...46 {
        clock.time = 5000 + tick * 110
        input.receive(.button(pressed: tick == 15 || tick == 29, milliseconds: tick * 110), arrived: clock.time)
        if tick == 16 {
            #expect(shown?.armed == true && input.isPending)
            hub.setMenuVisible(true)
            #expect(!hub.canPresentSelector && shown == nil && !input.isPending)
        }
        if tick == 30 {
            hub.setMenuVisible(false)
            #expect(hub.canPresentSelector)
        }
    }
    #expect(shown == nil && !input.isPending)
}

@MainActor @Test func missingInitialFocusDoesNotHideTheSelectorOrCaptureALaterTarget() {
    final class Clock { var time = 1000 }
    let clock = Clock()
    let input = Interaction(now: { clock.time })
    var snapshots = 0
    var visible: Beat?
    var results = [TapAction]()
    input.captureFocus = { _, _ in snapshots += 1; return nil }
    input.canSend = { true }
    input.onBeat = { visible = $0 }
    input.selectorVisible = { visible != nil }
    input.onResult = { action, focus in
        #expect(focus == nil)
        results.append(action)
    }
    for tick in 0...45 {
        clock.time = 1000 + tick * 110
        input.receive(.button(pressed: tick == 1 || tick == 24, milliseconds: tick * 110),
                      arrived: clock.time)
        if tick == 2 { #expect(visible?.armed == true) }
    }
    #expect(snapshots == 1 && results == [.send])
    #expect(!input.isPending)
}

@MainActor @Test func microphoneActivityIsIndependentOfConnectionAndClientIdentity() {
    var audio = AudioRoutes.Snapshot(virtualID: 77, virtualWritable: true, component: .ready)
    let route = AudioRoute(device: 77, source: .bluetooth)
    func label(_ source: AudioRoute?, _ reading: Bool, paused: Bool = false) -> String {
        audio.inputLabel(route: source, paused: paused, receiving: reading)
    }
    #expect(label(nil, false) == localized("当前未使用"))
    audio.runningKnown = false
    #expect(label(nil, false) == localized("读取状态未知"))
    audio.runningKnown = true
    audio.virtualRunning = true
    #expect(label(nil, false) == localized("读取中 · 静音"))
    #expect(label(route, false) == localized("读取中 · 等待音频"))
    #expect(label(route, true) == localized("蓝牙输入中"))
    #expect(label(route, true, paused: true) == localized("读取中 · 静音"))
    audio.component = .stale
    #expect(label(route, true) == localizedKey(InputComponent.stale.rawValue))
}

@MainActor @Test func signalMeterForgetsStaleSamplesWithoutOpeningAudio() async throws {
    let meter = SignalMeter()
    #expect(meter.level == nil)
    meter.update(0.5)
    #expect(meter.decibels == "-30 dBFS")
    meter.update(0)
    #expect(meter.level == 0)
    try await Task.sleep(for: .milliseconds(550))
    #expect(meter.level == nil)
    meter.update(.nan)
    #expect(meter.level == nil)
}

#if DEBUG
@MainActor @Test func aConnectedBluetoothMicIsReadyBeforeAndAfterDictation() throws {
    let domain = "menu.ready." + UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let hub = Hub(defaults: defaults)
    hub.previewDevice()
    #expect(hub.menuIconName == "TransmitterIdleTemplate")
    for _ in 0..<3 {
        hub.setControlLink(.bluetooth, transmitter: "unit")
        #expect(hub.requiresCalibration)
        #expect(hub.menuIconName == "TransmitterTemplate")
        #expect(hub.menuAccessibilityLabel.contains(localized("音频已就绪")))
        #expect(!hub.audio.virtualRunning && hub.stream == nil)
        #expect(hub.streamLabel == localized("当前未使用"))
        hub.previewDevice(virtualRunning: true)
        #expect(hub.menuIconName == "TransmitterTemplate")
        hub.previewDevice()
        #expect(hub.menuIconName == "TransmitterTemplate")
        #expect(hub.stream == nil && !hub.audio.virtualRunning)
        hub.previewDevice(hfpRunning: true)
        #expect(hub.menuIconName == "TransmitterIdleTemplate")
        hub.previewDevice()
        #expect(hub.menuIconName == "TransmitterTemplate")
        hub.setControlLink(nil, transmitter: nil)
        #expect(hub.menuIconName == "TransmitterIdleTemplate")
    }
    hub.setControlLink(.bluetooth, transmitter: "unit")
    hub.paused = true
    #expect(hub.menuIconName == "TransmitterIdleTemplate")
    #expect(hub.menuAccessibilityLabel.contains(localized("音频未就绪")))
    hub.paused = false
    #expect(hub.menuIconName == "TransmitterIdleTemplate")
    hub.previewDevice()
    #expect(hub.menuIconName == "TransmitterIdleTemplate")
    hub.setControlLink(.bluetooth, transmitter: "unit")
    #expect(hub.menuIconName == "TransmitterTemplate")
}

@MainActor @Test func aLoadedIdleMicShowsTheDeviceNameAndKeepsClientDetailsInDiagnostics() throws {
    let domain = "test.dji-vibe-mic." + UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let hub = Hub(defaults: defaults)
    hub.previewDevice()
    #expect(hub.microphoneLabel == "dji-vibe-mic")
    #expect(hub.streamLabel == localized("当前未使用"))
    #expect(!hub.canReloadAudio)
    #expect(!hub.dictation.active && !hub.showingGuide)
}
#endif

@MainActor @Test func firstClickOpensAccessibilityAndGrantRefreshesWithoutReactivation() async throws {
    let domain = "permission." + UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let hub = Hub(defaults: defaults)
    var reads = 0
    hub.readAccess = {
        reads += 1
        return reads == 1 ? .denied : reads == 2 ? .waitingForPost : .allowed
    }
    var opened = [URL]()
    hub.grantShortcutAccess { url in opened.append(url); return true }
    #expect(opened.map(\.absoluteString) == ["x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"])
    #expect(hub.shortcutAccess == .denied)
    for _ in 0..<30 where hub.shortcutAccess != .allowed {
        try await Task.sleep(for: .milliseconds(60))
    }
    #expect(hub.shortcutAccess == .allowed)
    try await Task.sleep(for: .milliseconds(500))
    #expect(reads == 3)
    hub.grantShortcutAccess { _ in Issue.record("already granted"); return false }
    hub.readAccess = { .denied }
    hub.checkShortcutAccess()
    #expect(hub.shortcutAccess == .denied)
}

@MainActor @Test func closingPermissionsFlowCancelsChecks() async throws {
    let domain = "permission." + UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let hub = Hub(defaults: defaults)
    var reads = 0
    hub.readAccess = { reads += 1; return .denied }
    hub.section = .device
    hub.grantShortcutAccess { _ in true }
    hub.section = .shortcuts
    try await Task.sleep(for: .milliseconds(500))
    #expect(reads == 1)
}
