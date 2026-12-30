import Foundation
import Testing
@testable import MenuApp

private let tx = "DJI Mic Mini-ABC123"
private func accessory(_ name: String = tx, _ value: Any = 80, present: Bool = true) throws -> Data {
    try PropertyListSerialization.data(fromPropertyList: [
        "Name": name, "Transport Type": "Bluetooth LE", "Type": "Accessory Source",
        "Current Capacity": value, "Max Capacity": 100, "Is Present": present,
    ], format: .xml, options: 0)
}

@Test func batteryMatchesOnePresentTransmitterOnly() throws {
    let other = try accessory("DJI Mic Mini-ABC124", 55)
    let first = try accessory()
    let mini2 = "DJI Mic Mini 2-ABC123"
    let both = try first + accessory(mini2, 40)
    #expect(TransmitterBattery.parse(both, matching: mini2) == 40)
    #expect(TransmitterBattery.parse(both, matching: tx) == 80)
    #expect(TransmitterBattery.parse(other + first, matching: tx) == 80)
    #expect(TransmitterBattery.parse(first + first, matching: tx) == nil)
    #expect(TransmitterBattery.parse(other, matching: tx) == nil)
    #expect(try TransmitterBattery.parse(accessory(present: false), matching: tx) == nil)
    for value: Any in [-1, 101, "52", true, 0.5] as [Any] {
        #expect(try TransmitterBattery.parse(accessory(tx, value), matching: tx) == nil)
    }
    for value in [0, 100] {
        #expect(try TransmitterBattery.parse(accessory(tx, value), matching: tx) == value)
    }
    #expect(TransmitterBattery.parse(Data("invalid".utf8), matching: tx) == nil)
}

@MainActor @Test func switchingBatterySourceDiscardsLateReadings() async throws {
    let monitor = TransmitterBattery { name in
        if name == tx {
            try? await Task.sleep(for: .seconds(1))
            return 80
        }
        return 55
    }
    monitor.observe(.init(id: "a", name: tx, connected: true))
    await Task.yield()
    monitor.observe(.init(id: "b", name: "DJI Mic Mini-ABC124", connected: true))
    try await Task.sleep(for: .milliseconds(50))
    #expect(monitor.percent == 55)
    monitor.observe(nil)
    #expect(monitor.percent == nil)
}

@Test func batteryDoesNotCrossModelBoundaries() throws {
    let names = ["DJI-MIC2-ABC123", "DJI Mic 3-ABC123", "DJI Mic Mini 2S-ABC123", "DJI-MICX-AB12"]
    var data = Data()
    for (index, name) in names.enumerated() {
        data.append(try accessory(name, 50 + index))
    }
    for (index, name) in names.enumerated() {
        #expect(TransmitterBattery.parse(data, matching: name) == 50 + index)
    }
    #expect(TransmitterBattery.parse(data, matching: tx) == nil)
}
