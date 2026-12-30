// The menu bar tints the alpha mask. Checking dimensions or PNG hashes alone
// cannot distinguish a real microphone slash from a tint or a missing symbol.
import CoreGraphics
import Foundation
import ImageIO

func fail(_ reason: String) -> Never {
    FileHandle.standardError.write(Data("FAIL: \(reason)\n".utf8))
    exit(1)
}

let resources = URL(fileURLWithPath: CommandLine.arguments[1])
let names = ["TransmitterTemplate", "TransmitterIdleTemplate"]
let expected = Set(names.flatMap { [$0 + ".png", $0 + "@2x.png"] })
let files = try FileManager.default.contentsOfDirectory(atPath: resources.path)
guard Set(files.filter { $0.hasPrefix("Transmitter") && $0.contains("Template") }) == expected else {
    fail("Expected only the microphone and slashed microphone templates at 1x and 2x")
}
for scale in [1, 2] {
    let width = 21 * scale
    let height = 19 * scale
    var shell: [UInt8]?
    for template in names {
        let name = template + (scale == 1 ? ".png" : "@2x.png")
        guard let source = CGImageSourceCreateWithURL(resources.appendingPathComponent(name) as CFURL, nil),
            let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
            image.width == width, image.height == height,
            let mask = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)
        else { fail("Invalid menu icon: \(name)") }
        mask.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let data = mask.data else { fail("Could not read menu icon: \(name)") }
        let pixels = Data(bytes: data, count: width * height)
        // Sample the upper left pixel of each point, in drawing coordinates.
        func alpha(_ x: Int, _ y: Int) -> UInt8 {
            pixels[(height - (y + 1) * scale) * width + x * scale]
        }
        let body = Array(pixels.prefix(11 * scale * width))
        guard body.contains(255), shell == nil || shell == body else { fail("Shell changed: \(name)") }
        shell = body
        guard alpha(16, 6) > 140, alpha(16, 1) > 100, alpha(16, 0) == 0,
            alpha(13, 2) < 16, alpha(19, 8) == 0, alpha(20, 4) == 0
        else { fail("Expected a solid microphone with no frame or stand: \(name)") }
        // Both endpoints of the diagonal fall outside the plain microphone.
        let slashed = template == "TransmitterIdleTemplate"
        guard (alpha(14, 6) > 160) == slashed, (alpha(19, 1) > 80) == slashed else {
            fail("Incorrect microphone slash: \(name)")
        }
    }
}
print("PASS: microphone and slashed microphone at 1x and 2x")
