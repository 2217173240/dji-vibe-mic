import Foundation
import MicAudio

// The adapter creates envelopes with the repository fixture builder. Counters
// are deterministic callback ordinals, not physical or CoreAudio measurements.
@main struct Wire {
    static func main() throws {
        let tracks = CommandLine.arguments.dropFirst()
        print("signal,mode,encoder,group,split,callbacks,frames,concealed,reports,down,emissions,queued_tail,pcm_compared,peak")
        for track in tracks {
            let bytes = [UInt8](try Data(contentsOf: URL(fileURLWithPath: track)))
            let count = bytes.count / 111
            precondition(bytes.count == 111 * count && count == 400)
            let forward = VoiceDecoder()!
            var want: [Float] = []
            for i in 0..<count {
                forward.decode(sequence: UInt8(truncatingIfNeeded: i), payload: bytes[111*i..<(111*i+111)], into: &want)
            }
            precondition(want.count == 240 * count && want.allSatisfy { $0.isFinite && abs($0) <= 1 })
            if track.contains(",normal,") { precondition(forward.concealed == 0) }
            let peak = want.reduce(Float.zero) { max($0,abs($1)) }
            let controls = (0..<19).flatMap { report($0 == 2 || $0 == 15) }
            for group in [1, 3, 5, 8] {
                let buffer = packets(Array(controls.prefix(count)), group: group) { i in
                    Array(bytes[111*i..<(111*i+111)])
                }
                let width = 7 + 125 * group
                for chunk in [1, 127, 631, width, width + 17, 65536] {
                    var radio = Radio(), queue = VoiceBatch()
                    let decoder = VoiceDecoder()!
                    var received = 0, emitted = 0, blocks = 0, reports = 0, down = 0, callbacks = 0
                    // Absolute byte offset in the serialized stream, independent of Radio.
                    func ordinal(_ i: Int, _ location: Int) -> Int {
                        (width * (i / group) + 3 + (i % group)*125 + location)/chunk + 1
                    }
                    func accept(_ pcm: [Float], _ tag: UInt64) {
                        precondition(tag == UInt64(ordinal(emitted / 240,13)))
                        precondition(pcm.count <= 3840 && pcm.count.isMultiple(of: 240))
                        precondition(want[emitted..<(emitted+pcm.count)].elementsEqual(pcm))
                        emitted += pcm.count
                        blocks += 1
                    }
                    for off in stride(from: 0, to: buffer.count, by: chunk) {
                        callbacks += 1
                        let data = buffer[off..<min(buffer.count,off + chunk)]
                        radio.ingest(data, arrived: callbacks, hostTime: UInt64(callbacks), audio: { seq,payload,tag in
                            precondition(UInt8(truncatingIfNeeded: received) == seq)
                            precondition(tag == UInt64(ordinal(received,13)))
                            received += 1
                            queue.decode(decoder, sequence: seq, payload: payload, stamp: tag, emit: accept)
                        }, signal: { signal,buttonAt in
                            guard case .button(let high,let ms) = signal else { preconditionFailure("discontinuity") }
                            precondition(high == (reports == 2 || reports == 15))
                            precondition(buttonAt == ordinal(22*reports+12,11))
                            precondition(ms == (reports+1)*110)
                            reports += 1
                            if high { down += 1 }
                        })
                        queue.finishRead(emit: accept)
                        precondition(queue.buffered < 4*240)
                    }
                    precondition(received == count && radio.interruptions == 0)
                    precondition(reports == 18 && down == 2 && radio.validReports == 18)
                    precondition(emitted + queue.buffered == want.count && decoder.concealed == forward.concealed)
                    print("\(track),\(group),\(chunk),\(callbacks),\(count),\(decoder.concealed),\(reports),\(down),\(blocks),\(queue.buffered),\(emitted),\(peak)")
                }
            }
        }
    }
}
