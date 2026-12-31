import Foundation
import MicAudio

/// Incremental SPP demultiplexer for Mini-compatible streams. The two framing
/// layers are independent of the boundaries of RFCOMM callbacks.
public struct Radio: Sendable {
    // Observed on Mini and Mini 2. An unreadable entry must still
    // count towards ambiguity, so the caller preserves nil channel IDs.
    public enum SerialService: Equatable, Sendable {
        case refresh, unsupported, open(UInt8)

        public static func select(_ ports: [UInt8?], canRefresh: Bool) -> Self {
            if ports.isEmpty && canRefresh { return .refresh }
            guard ports.count == 1, let port = ports[0], port == 12 else { return .unsupported }
            return .open(port)
        }
    }

    public enum Signal: Equatable, Sendable {
        case button(pressed: Bool, milliseconds: Int)
        case discontinuity(milliseconds: Int)
    }

    private var input: [UInt8] = []
    // Only a trailing incomplete packet needs per-byte arrival times.
    // Its maximum size is 3 + 8 * 125 + 1023 bytes (missing the terminator).
    private typealias Arrival = (buttonMS: Int, hostTime: UInt64)
    private var tailTimes: [Arrival] = []
    private typealias Control = (byte: UInt8, arrived: Int)
    private var status: [Control] = []
    private var priorBytes = 0
    private var previous: UInt8?
    private var lastControl: UInt8?
    private var synchronized = false
    private var elapsed = 0
    public private(set) var validReports = 0
    public private(set) var interruptions = 0
    public var bufferedBytes: Int { input.count + status.count }

    public init() {}

    /// A consumer may start halfway through an RFCOMM packet. Finish
    /// validating its button report, but keep all pre-roll out of the codec.
    public mutating func markAudioBoundary() {
        priorBytes = input.count
    }

    /// A slice is valid only for the duration of the audio callback.
    public mutating func ingest(
        _ data: Data,
        audio: (_ sequence: UInt8, _ bytes: ArraySlice<UInt8>) -> Void = { _, _ in },
        signal: (Signal) -> Void
    ) {
        ingest(data, arrived: 0, audio: audio) { event, _ in signal(event) }
    }

    /// Report the callback that supplied the button byte, even across splits
    /// in the outer packet. Never publish it before validation. Gaps have no byte.
    public mutating func ingest(
        _ data: Data, arrived: Int,
        audio: (_ sequence: UInt8, _ bytes: ArraySlice<UInt8>) -> Void = { _, _ in },
        signal: (Signal, _ buttonAt: Int?) -> Void
    ) {
        ingest(data, arrived: arrived, hostTime: 0, audio: { n, bytes, _ in audio(n, bytes) }, signal: signal)
    }

    /// Retain the first compressed byte's host timestamp independently of
    /// the button byte, even when an envelope spans several reads.
    public mutating func ingest(
        _ data: Data, arrived: Int, hostTime: UInt64,
        audio: (_ sequence: UInt8, _ bytes: ArraySlice<UInt8>, _ stamp: UInt64) -> Void,
        signal: (Signal, _ buttonAt: Int?) -> Void
    ) {
        let arrival: Arrival = (arrived, hostTime)
        input.append(contentsOf: data)
        var cursor = 0
        defer {
            input.removeFirst(cursor)
            if !tailTimes.isEmpty { tailTimes.removeFirst(min(cursor, tailTimes.count)) }
            if input.count > tailTimes.count {
                tailTimes.append(contentsOf: repeatElement(arrival, count: input.count - tailTimes.count))
            }
            priorBytes = max(0, priorBytes - cursor)
        }
        while cursor < input.count {
            guard input[cursor] == 0xaa else {
                invalidate(signal)
                cursor += 1
                continue
            }
            guard input.count - cursor >= 3 else { return }
            let word = Int(input[cursor + 1]) * 256 + Int(input[cursor + 2])
            let frames = word >> 10
            guard frames <= 8 else {
                invalidate(signal)
                cursor += 1
                continue
            }
            let terminator = cursor + 3 + 125 * frames + (word & 0x3ff)
            guard terminator < input.count else { return }
            guard input[terminator] == 0xa5 else {
                invalidate(signal)
                cursor += 1
                continue
            }
            for i in 0..<frames {
                let base = cursor + 3 + 125 * i
                let number = input[base + 12]
                if let previous {
                    let step = number &- previous
                    if step == 0 {
                        // An exact repeat is harmless. Conflicting button
                        // data on a repeated sequence makes it ambiguous.
                        if input[base + 6] != 0x55 || input[base + 10] != 0x10 || lastControl != input[base + 11] {
                            invalidate(signal)
                        }
                        continue
                    }
                    if step != 1 { invalidate(signal) }
                }
                previous = number
                lastControl = input[base + 11]
                elapsed += Int(VM_FRAME_US) / 1000
                guard input[base + 6] == 0x55, input[base + 10] == 0x10 else {
                    invalidate(signal)
                    continue
                }
                if cursor >= priorBytes {
                    let start = base + 13
                    let stamp = start < tailTimes.count ? tailTimes[start].hostTime : hostTime
                    audio(number, input[start..<(start + Int(VM_BYTES))], stamp)
                }
                let offset = base + 11
                let time = offset < tailTimes.count ? tailTimes[offset].buttonMS : arrived
                collect((input[offset], time), signal)
            }
            cursor = terminator + 1
        }
    }

    private mutating func invalidate(_ signal: (Signal, Int?) -> Void) {
        status.removeAll(keepingCapacity: true)
        guard synchronized else { return }
        synchronized = false
        interruptions += 1
        signal(.discontinuity(milliseconds: elapsed), nil)
    }

    private mutating func collect(_ control: Control, _ signal: (Signal, Int?) -> Void) {
        if status.isEmpty, control.byte != 0x55 {
            // Checked reports are contiguous. A missed header invalidates
            // the in-flight gesture even if the next report has a good CRC.
            invalidate(signal)
            return
        }
        status.append(control)
        guard status.count == Int(VM_REPORT_FRAMES) else { return }
        let button = status[12]
        if status[1].byte & 0x7f == UInt8(VM_REPORT_FRAMES), status[7].byte == 1, status[8].byte == 0x77,
            button.byte <= 1, status[9].byte == Self.checksum(status[10...])
        {
            status.removeAll(keepingCapacity: true)
            synchronized = true
            validReports += 1
            signal(.button(pressed: button.byte == 1, milliseconds: elapsed), button.arrived)
        } else {
            // A candidate sync byte may itself have been in a payload.
            let suffix = Array(status.dropFirst().drop(while: { $0.byte != 0x55 }))
            invalidate(signal)
            status = suffix
        }
    }

    private static func checksum(_ payload: ArraySlice<Control>) -> UInt8 {
        var result: UInt8 = 0x77
        for octet in payload {
            result ^= octet.byte
            for _ in 0..<8 {
                result = (result >> 1) ^ (result & 1 == 1 ? 0x8c : 0)
            }
        }
        return result
    }
}
