import Foundation

/// Discovery only. A paired transmitter must also advertise a single
/// compatible serial service and produce valid status reports.
public enum MiniName {
    public enum Model: Sendable { case mini, mini2 }

    public static func matches(_ name: String) -> Bool { model(name) != nil }

    public static func model(_ name: String) -> Model? {
        let label = name.lowercased().trimmingCharacters(in: .whitespaces)
        for (prefix, model): (String, Model) in [
            ("dji mic mini 2", .mini2), ("dji mic mini2", .mini2), ("djimicmini2", .mini2),
            ("dji mic mini", .mini), ("djimicmini", .mini),
        ] where label.hasPrefix(prefix) {
            let rest = label.dropFirst(prefix.count).trimmingCharacters(in: .whitespaces)
            if rest.isEmpty { return model }
            let id: Substring
            if rest.first == "(", rest.last == ")" {
                id = rest.dropFirst().dropLast()
            } else if rest.first == "-" || rest.first == "_" {
                id = rest.dropFirst()
            } else {
                return nil
            }
            let code = id.trimmingCharacters(in: .whitespaces).utf8
            guard code.count == 6, code.allSatisfy({ (48...57).contains($0) || (97...122).contains($0) })
            else { return nil }
            return model
        }
        return nil
    }
}
