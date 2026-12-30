// Maintainer-only. Keep PNG colour profiles, compressed pixels and CRCs intact.
// Blender's text chunks can contain the absolute path of its .blend scene.
import Foundation

private func withoutSceneMetadata(_ data: Data) throws -> Data {
    let header = Data([137, 80, 78, 71, 13, 10, 26, 10])
    guard data.starts(with: header) else { throw CocoaError(.fileReadCorruptFile) }
    var output = header
    var offset = header.count
    while offset + 12 <= data.count {
        let length = data.withUnsafeBytes {
            Int(UInt32(bigEndian: $0.loadUnaligned(fromByteOffset: offset, as: UInt32.self)))
        }
        let end = offset + 12 + length
        guard end <= data.count else { throw CocoaError(.fileReadCorruptFile) }
        let kind = String(decoding: data[(offset + 4)..<(offset + 8)], as: UTF8.self)
        if !["tEXt", "zTXt", "iTXt"].contains(kind) { output.append(data[offset..<end]) }
        if kind == "IEND", end == data.count { return output }
        offset = end
    }
    throw CocoaError(.fileReadCorruptFile)
}

let root = URL(filePath: "Resources/Practice", directoryHint: .isDirectory)
let input = CommandLine.arguments.dropFirst().first
let check = input == "--check"
guard CommandLine.arguments.count == 2, let input else {
    print("Usage: swift Artwork/PracticeAssets.swift <bake directory> | --check")
    exit(2)
}
for model in ["Mini2", "Mini2S", "Mic", "Mic2", "Mic3"] + (check ? ["."] : []) {
    let target = root.appendingPathComponent(model)
    let source = check ? target : URL(filePath: input).appendingPathComponent(model)
    if !check { try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true) }
    for name in ["Transmitter.mesh", "Rest.png", "Down.png"] + [0, 8, 12, 15, 18, 21, 24, 27].map({ "Turn\($0).png" }) {
        let data = try Data(contentsOf: source.appendingPathComponent(name))
        let clean = name.hasSuffix(".png") ? try withoutSceneMetadata(data) : data
        if check {
            guard data == clean else {
                print("Remove Blender metadata from \(model)/\(name) before publishing.")
                exit(1)
            }
        } else {
            try clean.write(to: target.appendingPathComponent(name), options: .atomic)
        }
    }
}
