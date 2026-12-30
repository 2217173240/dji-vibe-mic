import Foundation
import RadioFixtures
import RemoteCore
import Testing
@testable import MenuApp

#if DEBUG
// Synthetic Mini reports verify that all candidate models reach the same
// recognizer. They cannot tell us which protocols a physical model supports.
@Test(arguments: MicModel.allCases)
@MainActor func eachModelCanTryTheMiniProtocol(_ model: MicModel) throws {
    let name = model.title + "-AB0123"
    #expect(MicModel.named(name) == model)
    #expect(MicModel.bluetoothCandidate(name))
    #expect(MicModel.receiverHint(model.title + " RX") == model)
    #expect(Radio.SerialService.select([12], canRefresh: false) == .open(12))
    #expect(Radio.SerialService.select([10, 12], canRefresh: false) == .unsupported)

    final class Clock { var time = 1000 }
    let clock = Clock()
    let interaction = Interaction(now: { clock.time })
    let domain = "test.models." + UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let hub = Hub(defaults: defaults, input: interaction)
    hub.prepareControls()
    hub.previewConnectedDevice(name: name)
    hub.section = .practice
    #expect(hub.detectedModel == model && hub.practiceModel == model)
    #expect(hub.link == .bluetooth && !hub.requiresCalibration)
    var radio = Radio()
    let frames = (0...40).flatMap { report($0 == 15 || $0 == 29) }
    radio.ingest(packets(frames)) { signal in
        clock.time += 110
        interaction.receive(signal, arrived: clock.time)
    }
    #expect(hub.physicalPracticePress == .bluetooth)
    #expect(hub.result == .dictate && hub.practiceListening)
    #expect(hub.resultIndex == 1 && hub.lastDelivery == .none)
    #expect(hub.withheld == 0)
}

#endif

@Test @MainActor func shareOnlyStaticModelLinksAndDoNotGuessAmbiguousGenerations() {
    #expect(MicModel.allCases.count == 6)
    let anchors = ["mic-mini", "mic-mini-2", "mic-mini-2s", "mic", "mic-2", "mic-3"]
    for (model, anchor) in zip(MicModel.allCases, anchors) {
        #expect(model.supportURL.absoluteString ==
            "https://github.com/Misakago/dji-vibe-mic/issues/5#user-content-" + anchor)
    }
    for name in ["DJI-MICX-AB12", "dji-micx-A12Bc3"] {
        #expect(MicModel.bluetoothCandidate(name))
        #expect(MicModel.named(name) == nil)
    }
    #expect(MicModel.named("DJI-MIC2-A1B2C3") == .mic2)
    #expect(MicModel.named("DJI-MIC2-A1B2") == .mic2)
    #expect(MicModel.named("DJI-MIC3-A1B2C3") == .mic3)
    #expect(MicModel.named("DJI Mic Mini 2S_A12b3c") == .mini2S)
    for name in ["DJI Mic Receiver", "DJI-MICX-??!!", "DJI-MICX-12345", "DJI-MIC2-", "DJI-MICX",
                 "DJI Mic Monitor", "DJI Mic 2 RX", "Virtual DJI Mic 3", "DJI Mic 2-123456\n"] {
        #expect(!MicModel.bluetoothCandidate(name))
    }
    #expect(MicModel.receiverHint("Wireless Microphone RX") == nil)
    #expect(MicModel.receiverCandidate("Wireless Microphone RX"))
    #expect(!MicModel.receiverCandidate("DJI Mic 3 TX"))
}

#if DEBUG
@Test @MainActor func browsingIsSessionOnlyAndDoesNotRetargetHardware() throws {
    let domain = "test.browse." + UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let input = Interaction()
    let hub = Hub(defaults: defaults, input: input)
    hub.prepareControls()
    hub.previewConnectedDevice(name: "DJI Mic 2-123ABC")
    #expect(hub.detectedModel == .mic2)
    hub.preview(.mic)
    #expect(hub.previewModel == nil)
    hub.section = .practice
    let initial = (hub.link, hub.transmitter, hub.calibratedDelay, hub.preference)
    hub.tap()
    #expect(input.isPending)
    for model in MicModel.allCases {
        hub.preview(model)
        #expect(hub.practiceModel == model)
        #expect(!input.isPending && hub.physicalPracticePress == nil)
        #expect(hub.link == initial.0 && hub.transmitter == initial.1)
        #expect(hub.calibratedDelay == initial.2 && hub.preference == initial.3)
    }
    hub.section = .device
    #expect(hub.previewModel == nil && hub.practiceModel == .mic2)
    hub.section = .practice
    hub.preview(.mini2S)
    hub.setControlLink(nil, transmitter: nil)
    #expect(hub.previewModel == nil && hub.detectedModel == nil)
    hub.previewConnectedDevice(name: "DJI-MICX-ABCDE0")
    #expect(hub.detectedModel == nil && hub.link == .bluetooth)
    #expect(hub.lastDelivery == .none)
    #expect(!hub.diagnosticSummary.contains("ABCDE0"))
}

#endif

@Test @MainActor func receiverDiscoveryRequiresAPhysicalDJIAndACompatibleEndpoint() throws {
    typealias Inventory = USB.Inventory
    for product in [0x4011, 0x4015, 0x4115] {
        let match = try #require(Inventory.identify(vendor: 0x2ca3, product: product,
                                                   name: "Wireless Mic Rx", location: 17))
        #expect(match == .single(location: 17, product: product))
        #expect(match.model == nil && match.experimental == (product != Shutter.product))
        #expect(Inventory.identify(vendor: 0x1234, product: product, name: "DJI Mic 3", location: 17) == nil)
    }
    for name in ["USB Camera", "DJI Action 5", "Keyboard", "DJI Mic 2 TX", ""] {
        #expect(Inventory.identify(vendor: Shutter.vendor, product: 0x7788, name: name, location: 1) == nil)
    }
    let candidate = try #require(Inventory.identify(vendor: Shutter.vendor, product: 0x7788,
                                                    name: "DJI Mic 2 RX", location: 1))
    #expect(candidate.model == .mic2 && candidate.experimental)
    #expect(Receiver.belongsToDJI(manufacturer: "DJI Technology", modelUID: ""))
    #expect(Receiver.belongsToDJI(manufacturer: "", modelUID: "AppleUSBAudioEngine:DJI:Wireless Mic Rx"))
    #expect(!Receiver.belongsToDJI(manufacturer: "NotDJI", modelUID: "Other:Audio"))
    #expect(candidate.acceptsAudio(named: "Wireless Microphone RX") { true })
    #expect(!candidate.acceptsAudio(named: "Wireless Mic Rx") { false })
    #expect(!candidate.acceptsAudio(named: "DJI Mic 3") { true })
    #expect(!candidate.acceptsAudio(named: "MacBook Air Microphone") { true })
    #expect(!Inventory.multiple.acceptsAudio(named: "Wireless Mic Rx") { true })
    #expect(!Inventory.missing.acceptsAudio(named: "Wireless Mic Rx") { true })
}

#if DEBUG
@Test @MainActor func experimentalReceiverNeedsARealShortPressInPractice() throws {
    final class Clock { var time = 1000 }
    let clock = Clock()
    let domain = "test.rx." + UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let input = Interaction(now: { clock.time })
    let hub = Hub(defaults: defaults, input: input)
    hub.prepareControls()
    let adapter = USB.Inventory.single(location: 1, product: 0x4015, instance: 44)
    hub.previewReceiver(adapter)
    #expect(hub.requiresReceiverCheck && !hub.controlsEnabled && hub.detectedModel == nil)
    clock.time += 1500
    input.usb(true, at: clock.time)
    input.usb(false, at: clock.time)
    #expect(!hub.controlsEnabled)
    hub.section = .practice
    hub.tap()
    #expect(hub.physicalPracticePress == nil && !hub.controlsEnabled)
    hub.preview(.mic3)
    hub.preview(nil)
    clock.time += 1500
    input.usb(true, at: clock.time)
    clock.time += 800  // Long holds do not prove a valid short press.
    input.usb(false, at: clock.time)
    #expect(hub.physicalPracticePress == nil && hub.requiresReceiverCheck)
    clock.time += 1500
    input.usb(true, at: clock.time)
    #expect(!hub.controlsEnabled)
    clock.time += 90
    input.usb(false, at: clock.time)
    #expect(hub.physicalPracticePress == .usb && hub.controlsEnabled)
    hub.section = .device
    #expect(hub.controlsEnabled && !input.isPending && hub.lastDelivery == .none)
    hub.previewReceiver(.single(location: 1, product: 0x4015, instance: 45))
    #expect(hub.requiresReceiverCheck && !hub.controlsEnabled)
    hub.previewReceiver(.single(location: 1))
    #expect(hub.controlsEnabled)
}
#endif
