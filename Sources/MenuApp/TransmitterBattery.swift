import Foundation
import Observation
import RemoteCore

/// Only read the existing macOS accessory snapshot while Device is visible.
/// Never open a headset connection or persist accessory identifiers.
@Observable final class TransmitterBattery {
    private(set) var percent: Int?
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var target: Bluetooth.Transmitter?
    @ObservationIgnored private let read: @Sendable (String) async -> Int?

    init(read: @escaping @Sendable (String) async -> Int? = snapshot) {
        self.read = read
    }

    #if DEBUG
        func previewCharge() { percent = 80 }
    #endif

    func observe(_ device: Bluetooth.Transmitter?) {
        guard target != device else { return }
        target = device
        task?.cancel()
        task = nil
        percent = nil
        guard let device else { return }
        task = Task { [weak self, read] in
            while !Task.isCancelled {
                let level = await read(device.name)
                guard !Task.isCancelled, self?.target == device else { return }
                self?.percent = level
                do { try await Task.sleep(for: .seconds(60), tolerance: .seconds(10)) }
                catch { return }
            }
        }
    }

    // The public IOPS list can omit accessories. pmset emits separate XML
    // plists. Its accessory UUID need not be the RFCOMM address.
    nonisolated static func snapshot(_ name: String) async -> Int? {
        await Task.detached(priority: .utility) {
            let process = Process()
            process.executableURL = URL(filePath: "/usr/bin/pmset")
            process.arguments = ["-g", "accps", "-xml"]
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
            do { try process.run() } catch { return nil }
            let timeout = DispatchWorkItem { if process.isRunning { process.terminate() } }
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 3, execute: timeout)
            defer { timeout.cancel() }
            var bytes = Data()
            while let chunk = try? pipe.fileHandleForReading.read(upToCount: 16384), !chunk.isEmpty {
                guard bytes.count + chunk.count <= 524288 else {
                    if process.isRunning { process.terminate() }
                    return nil
                }
                bytes.append(chunk)
            }
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return nil }
            return parse(bytes, matching: name)
        }.value
    }

    nonisolated static func parse(_ data: Data, matching name: String) -> Int? {
        guard MicModel.bluetoothCandidate(name), let xml = String(data: data, encoding: .utf8) else { return nil }
        var result: Int?
        for part in xml.components(separatedBy: "</plist>") where !part.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let bytes = Data((part.trimmingCharacters(in: .whitespacesAndNewlines) + "</plist>").utf8)
            guard let item = try? PropertyListSerialization.propertyList(from: bytes, format: nil)
                as? [String: Any] else { return nil }
            guard item["Name"] as? String == name, item["Type"] as? String == "Accessory Source",
                  item["Is Present"] as? Bool == true,
                  ["Bluetooth", "Bluetooth LE"].contains(item["Transport Type"] as? String ?? "") else { continue }
            guard result == nil, item["Max Capacity"] as? Int == 100,
                  let value = item["Current Capacity"] as? NSNumber, CFGetTypeID(value) != CFBooleanGetTypeID(),
                  let level = value as? Int, (0...100).contains(level) else { return nil }
            result = level
        }
        return result
    }
}
