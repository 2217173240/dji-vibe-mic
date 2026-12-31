import Foundation
import LC3
import MicAudio
import RadioFixtures
import RemoteCore
import Testing

/// Use the checked-in evidence snapshot. Tests never contact a device or DJI.
private struct Constraints: Decodable {
    struct Target: Decodable {
        let transmitter, receiver, manual, firmwareNotes: String
        let activeTransmitters: Int
    }
    struct Specification: Decodable {
        let sampleRateHz, receiverTransmitterLimit: Int
        let frequencyRangeHz, lowCutRangeHz: [Int]
    }
    struct Transport: Decodable {
        let sppChannel: UInt8
        let usbVendorID, usbProductID: String
        let consumerPage: UInt32
        let buttonUsages: [UInt32]
        let frameDurationUs, frameBytes, audioByteIndex, framePayloadBytes, framesPerStatus, buttonByteIndex: Int
    }
    struct Policy: Decodable {
        let channels, floatBits, maxInsertedFramesPerGap, maxWriteSamples, maxCaptureSamples, streamGapMs: Int
    }
    struct Derived: Decodable {
        let samplesPerFrame, payloadBitsPerSecond, statusIntervalMs, nominalStatusTailUs: Int
        let maxPacketBytesIncludingTimestamp: Int
    }
    let schemaVersion: Int
    let target: Target
    let manufacturer: Specification
    let observedTransport: Transport
    let application: Policy
    let derived: Derived
}

private let docs = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("Docs", isDirectory: true)

private func constraints() throws -> Constraints {
    let file = docs.appendingPathComponent("MicMiniConstraints.json")
    return try JSONDecoder().decode(Constraints.self, from: Data(contentsOf: file))
}

@Test func targetAndControlEndpointsMatchEvidence() throws {
    let c = try constraints()
    #expect(c.schemaVersion == 1)
    #expect(c.target.transmitter == "DMMT01" && c.target.receiver == "DMMR01")
    #expect(c.target.activeTransmitters == 1)
    #expect(c.target.activeTransmitters <= c.manufacturer.receiverTransmitterLimit)
    let index = try String(contentsOf: docs.appendingPathComponent("DJIReferences.csv"), encoding: .utf8)
    for file in [c.target.manual, c.target.firmwareNotes] {
        let rows = index.split(separator: "\n").filter { $0.hasPrefix(file + ",") }
        try #require(rows.count == 1)
        let fields = rows[0].split(separator: ",")
        try #require(fields.count == 4)
        #expect(fields[2].count == 64 && fields[2].allSatisfy(\.isHexDigit))
        #expect(fields[3].hasPrefix("https://dl.djicdn.com/"))
    }
    let wire = c.observedTransport
    #expect(Int(wire.usbVendorID, radix: 16) == Shutter.vendor)
    #expect(Int(wire.usbProductID, radix: 16) == Shutter.product)
    var shutter = Shutter()
    #expect(wire.buttonUsages == [0xe9, 0xea])
    for usage in wire.buttonUsages {
        #expect(shutter.edge(page: wire.consumerPage, usage: usage, pressed: true) == true)
        #expect(shutter.edge(page: wire.consumerPage, usage: usage, pressed: false) == false)
    }
    #expect(Radio.SerialService.select([wire.sppChannel], canRefresh: false) == .open(12))
}

@Test func missingAndAmbiguousServicesCannotOpenPrivateChannels() {
    typealias Service = Radio.SerialService
    #expect(Service.select([], canRefresh: true) == .refresh)
    #expect(Service.select([], canRefresh: false) == .unsupported)
    let invalid: [[UInt8?]] = [[nil], [10], [11], [13], [12, 12], [12, nil], [11, 12]]
    for ports in invalid {
        #expect(Service.select(ports, canRefresh: true) == .unsupported)
    }
}

@Test func physicalAndTransportUnitsAgreeWithCompiledCodec() throws {
    let c = try constraints()
    let rate = c.manufacturer.sampleRateHz
    let wire = c.observedTransport
    let policy = c.application
    let derived = c.derived
    #expect(rate == Int(VM_RATE))
    for band in [c.manufacturer.frequencyRangeHz, c.manufacturer.lowCutRangeHz] {
        try #require(band.count == 2)
        #expect(band[0] > 0 && band[0] < band[1] && 2 * band[1] < rate)
    }
    #expect(wire.frameDurationUs == Int(VM_FRAME_US))
    #expect(wire.framePayloadBytes == Int(VM_BYTES))
    #expect(wire.framesPerStatus == Int(VM_REPORT_FRAMES))
    #expect(rate * wire.frameDurationUs == derived.samplesPerFrame * 1_000_000)
    #expect(wire.framePayloadBytes * 8 * 1_000_000 == derived.payloadBitsPerSecond * wire.frameDurationUs)
    #expect(wire.framesPerStatus * wire.frameDurationUs == derived.statusIntervalMs * 1000)
    for version in 0...2 {
        let up = report(false, version: version)
        let down = report(true, version: version)
        try #require(up.count == wire.framesPerStatus && down.count == up.count)
        try #require(up.indices.contains(wire.buttonByteIndex))
        #expect(up[wire.buttonByteIndex] == 0 && down[wire.buttonByteIndex] == 1)
    }
    let remaining = wire.framesPerStatus - wire.buttonByteIndex - 1
    #expect(remaining * wire.frameDurationUs == derived.nominalStatusTailUs)
    #expect(derived.samplesPerFrame == Int(VM_SAMPLES))
    #expect(derived.statusIntervalMs == Clicks.reportMS)
    #expect(lc3_frame_samples(Int32(VM_FRAME_US), Int32(VM_RATE)) == derived.samplesPerFrame)
    #expect(lc3_resolve_bitrate(Int32(VM_FRAME_US), Int32(VM_BYTES)) == derived.payloadBitsPerSecond)
    #expect(policy.channels == 1 && policy.floatBits == MemoryLayout<Float>.size * 8)
    #expect(policy.maxInsertedFramesPerGap == Int(VM_MAX_PLC_FRAMES))
    #expect(policy.maxCaptureSamples == Int(VM_MAX_CAPTURE))
    #expect(policy.maxWriteSamples == Int(VM_MAX_SAMPLES))
    #expect(policy.streamGapMs == Int(VM_STREAM_GAP_MS))
    #expect(policy.streamGapMs * rate > policy.maxCaptureSamples * 1000)
    let bytes = policy.maxWriteSamples * MemoryLayout<Float>.size + MemoryLayout<UInt64>.size
    #expect(bytes == derived.maxPacketBytesIncludingTimestamp)
}

@Test func audioTimeFollowsEachPayloadAcrossPartialReads() throws {
    let wire = try constraints().observedTransport
    let frameBytes = wire.frameBytes
    // This fixture adds a 3-byte header, 3 extra bytes and a terminator.
    try #require(frameBytes == wire.audioByteIndex + wire.framePayloadBytes + 1)
    for group in 1...8 {
        let data = packets(report(false) + report(true), group: group)
        for width in [1, 73, 132, 997, data.count] {
            var radio = Radio()
            var stamps: [UInt64] = []
            for start in stride(from: 0, to: data.count, by: width) {
                let part = data[start..<min(start + width, data.count)]
                let stamp = UInt64(start)
                radio.ingest(
                    part, arrived: 0, hostTime: stamp,
                    audio: { _, _, first in
                        stamps.append(first)
                    }
                ) { _, _ in }
            }
            let expected = (0..<44).map { frame -> UInt64 in
                let packet = (frame / group) * (frameBytes * group + 7)
                let firstByte = packet + 3 + (frame % group) * frameBytes + wire.audioByteIndex
                return UInt64(firstByte / width * width)
            }
            #expect(stamps == expected)
            #expect(radio.validReports == 2)
        }
    }
}
