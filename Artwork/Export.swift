// Export pixel data only, in sRGB. The Blender project path, render timing
// and any other scene metadata stay in the maintainer's working directory.
import CoreGraphics
import Foundation
import ImageIO

private func export(_ suffix: String, side: Int) throws {
    let src = URL(fileURLWithPath: "build/Art/Transmitter" + suffix + ".png")
    let dst = URL(fileURLWithPath: "Resources/Transmitter" + suffix + ".png")
    guard let source = CGImageSourceCreateWithURL(src as CFURL, nil),
        let pixels = CGImageSourceCreateImageAtIndex(source, 0, nil),
        pixels.width == pixels.height, pixels.width >= side,
        let ctx = CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { throw CocoaError(.fileReadCorruptFile) }
    ctx.interpolationQuality = .high
    ctx.draw(pixels, in: CGRect(x: 0, y: 0, width: side, height: side))
    guard let image = ctx.makeImage(),
        let destination = CGImageDestinationCreateWithURL(dst as CFURL, "public.png" as CFString, 1, nil)
    else { throw CocoaError(.fileWriteUnknown) }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
}

try export("", side: 1536)
try export("-small", side: 256)
