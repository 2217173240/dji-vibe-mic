import Foundation

/// Product names select a candidate and an illustration, never a shortcut.
/// Every candidate still has to pass the same transport and report checks.
public enum MicModel: String, CaseIterable, Sendable {
    case mini = "Mini", mini2 = "Mini2", mini2S = "Mini2S"
    case mic = "Mic", mic2 = "Mic2", mic3 = "Mic3"

    public var title: String {
        switch self {
        case .mini: "DJI Mic Mini"
        case .mini2: "DJI Mic Mini 2"
        case .mini2S: "DJI Mic Mini 2S"
        case .mic: "DJI Mic"
        case .mic2: "DJI Mic 2"
        case .mic3: "DJI Mic 3"
        }
    }

    private static let names: [String: Self] = [
        "dji-mic-mini": .mini, "dji-mic-mini2": .mini2, "dji-mic-mini2s": .mini2S,
        "dji-mic": .mic, "dji-mic2": .mic2, "dji-mic3": .mic3,
        "dji mic mini": .mini, "djimicmini": .mini,
        "dji mic mini 2": .mini2, "dji mic mini2": .mini2, "djimicmini2": .mini2,
        "dji mic mini 2s": .mini2S, "dji mic mini2s": .mini2S, "djimicmini2s": .mini2S,
        "dji mic": .mic, "djimic": .mic,
        "dji mic 2": .mic2, "dji mic2": .mic2, "djimic2": .mic2,
        "dji mic 3": .mic3, "dji mic3": .mic3, "djimic3": .mic3,
    ]

    public static func named(_ name: String) -> Self? {
        parse(name, allowTransmitterLabel: true)
    }

    private static func isCodeByte(_ byte: UInt8) -> Bool {
        (48...57).contains(byte) || (97...122).contains(byte)
    }

    private static func parse(_ name: String, allowTransmitterLabel: Bool) -> Self? {
        guard name.utf8.count <= 80 else { return nil }
        let label = name.lowercased().trimmingCharacters(in: .whitespaces)
        // A Mic 3 TX can advertise this Bluetooth-only label. Keep it
        // out of the shared names used to identify USB audio and HID.
        let tx = "dji mic 3 tx-"
        if allowTransmitterLabel, label.hasPrefix(tx) {
            let code = label.utf8.dropFirst(tx.utf8.count)
            guard code.count == 6, code.allSatisfy(isCodeByte), name.utf8.allSatisfy({ $0 < 128 }) else { return nil }
            return .mic3
        }
        if let match = names[label] { return match }
        guard let split = label.lastIndex(where: { "(-_".contains($0) }) else { return nil }
        let prefix = label[..<split].trimmingCharacters(in: .whitespaces)
        guard let match = names[prefix] else { return nil }
        var id = label[label.index(after: split)...]
        if label[split] == "(" {
            guard id.last == ")" else { return nil }
            id = id.dropLast()
        }
        let code = id.trimmingCharacters(in: .whitespaces).utf8
        guard code.count == 6 || (prefix == "dji-mic2" && code.count == 4),
              code.allSatisfy(isCodeByte)
        else { return nil }
        return match
    }

    /// Some models share this discovery name. Only try a standard serial
    /// service already exposed by a paired device. Do not infer a generation.
    public static func bluetoothCandidate(_ name: String) -> Bool {
        guard name.utf8.count <= 80 else { return false }
        if named(name) != nil { return true }
        let id = name.lowercased().trimmingCharacters(in: .whitespaces)
        guard id.hasPrefix("dji-micx-"), [13, 15].contains(id.utf8.count) else { return false }
        return id.utf8.dropFirst(9).allSatisfy(isCodeByte)
    }

    /// A receiver can be paired with transmitters of several generations.
    /// Its name is a hint for Practice, not proof of the connected TX.
    public static func receiverHint(_ name: String) -> Self? {
        let label = name.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        for suffix in [" receiver", " rx", "_rx", "-rx"] where label.hasSuffix(suffix) {
            return parse(String(label.dropLast(suffix.count)), allowTransmitterLabel: false)
        }
        return parse(label, allowTransmitterLabel: false)
    }

    public static func receiverCandidate(_ name: String) -> Bool {
        let label = name.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        return label == "wireless mic rx" || label == "wireless microphone rx"
            || label == "dji mic series mobile receiver"
            || receiverHint(label) != nil
    }
}
