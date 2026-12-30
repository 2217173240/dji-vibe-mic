// Draw the background and composite the transparent Cycles renders. No
// Blender installation or network access is needed at application build time.
import CoreGraphics
import Foundation
import ImageIO

private let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
private func color(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        colorSpace: rgb,
        components: [
            CGFloat((hex >> 16) & 255) / 255,
            CGFloat((hex >> 8) & 255) / 255, CGFloat(hex & 255) / 255, alpha,
        ])!
}
// Curvature eases into the flat part of each edge. The hardware has a
// squarer profile than the outer macOS tile.
private func contour(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ corner: CGFloat) -> CGPath {
    let p = CGMutablePath()
    let r = min(corner, min(w, h) / 2)
    p.move(to: .init(x: x + r, y: y))
    for (cx, cy, dx, dy) in [
        (x + w, y, 1.0, 0.0), (x + w, y + h, 0.0, 1.0), (x, y + h, -1.0, 0.0), (x, y, 0.0, -1.0),
    ] {
        func at(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
            .init(x: cx - r * (dx * u + dy * v), y: cy + r * (dx * v - dy * u))
        }
        p.addLine(to: at(1, 0))
        p.addCurve(to: at(0.18, 0.18), control1: at(0.58, 0), control2: at(0.333, 0.027))
        p.addCurve(to: at(0, 1), control1: at(0.027, 0.333), control2: at(0, 0.58))
    }
    p.closeSubpath()
    return p
}

private struct Artwork {
    let ctx: CGContext
    let side: Int
    let device: CGImage
    var small: Bool { side <= 64 }
    func fill(_ path: CGPath, _ hex: Int, _ opacity: CGFloat = 1) {
        ctx.setFillColor(color(hex, opacity))
        ctx.addPath(path); ctx.fillPath()
    }
    func line(_ path: CGPath, _ width: CGFloat, _ hex: Int, _ opacity: CGFloat = 1) {
        ctx.setStrokeColor(color(hex, opacity)); ctx.setLineWidth(width)
        ctx.addPath(path); ctx.strokePath()
    }
    func gradient(_ path: CGPath, _ from: CGPoint, _ to: CGPoint, _ colors: [(CGFloat, Int)]) {
        ctx.saveGState(); defer { ctx.restoreGState() }
        ctx.addPath(path); ctx.clip()
        let g = CGGradient(
            colorsSpace: rgb, colors: colors.map { color($0.1) } as CFArray,
            locations: colors.map { $0.0 })!
        ctx.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
    func sheen(_ path: CGPath, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ hue: Int, _ a: CGFloat) {
        ctx.saveGState(); defer { ctx.restoreGState() }
        ctx.addPath(path); ctx.clip()
        let g = CGGradient(colorsSpace: rgb, colors: [color(hue, a), color(hue, 0)] as CFArray, locations: [0, 1])!
        ctx.drawRadialGradient(
            g, startCenter: .init(x: x, y: y), startRadius: 0, endCenter: .init(x: x, y: y), endRadius: r, options: []
        )
    }
    func shade(_ path: CGPath, _ y: CGFloat, _ blur: CGFloat, _ alpha: CGFloat) {
        ctx.saveGState(); defer { ctx.restoreGState() }
        let scale = CGFloat(side) / 1024
        ctx.setShadow(offset: CGSize(width: 0, height: -y * scale), blur: blur * scale, color: color(0x091827, alpha))
        fill(path, 0x1d2739)
    }

    func render() {
        ctx.translateBy(x: 0, y: CGFloat(side))
        ctx.scaleBy(x: CGFloat(side) / 1024, y: -CGFloat(side) / 1024)
        ctx.setLineCap(.round)
        let tile = contour(100, 100, 824, 824, 287)
        shade(tile, 11, 16, 0.22)
        gradient(
            tile, .init(x: 415, y: 101), .init(x: 580, y: 926),
            [(0, 0xf7fcff), (0.38, 0xe2ecf6), (0.78, 0xc6d5e5), (1, 0xb2c1d4)])
        sheen(tile, 170, 148, 650, 0xffffff, 0.97)
        if !small {
            line(contour(102, 102, 820, 820, 286), 3, 0xffffff, 0.77)
            line(contour(100, 100, 824, 824, 287), 1.7, 0x435675, 0.22)
        }
        ctx.translateBy(x: 0, y: 1024)
        ctx.scaleBy(x: 1, y: -1)
        ctx.interpolationQuality = .high
        let frame = CGRect(x: 0, y: 0, width: 1024, height: 1024)
        let unit = CGFloat(side) / 1024
        for (distance, blur, alpha) in [(39.0, 53.0, 0.32), (9.0, 16.0, 0.18)] {
            ctx.setShadow(
                offset: CGSize(width: 0, height: -distance * unit), blur: blur * unit,
                color: color(0x0b1e34, alpha))
            ctx.draw(device, in: frame)
        }
    }
}

private func render(size: Int, url: URL) throws {
    guard
        let context = CGContext(
            data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
            space: rgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { throw CocoaError(.fileWriteUnknown) }
    let tiny = size <= 32
    let file = URL(fileURLWithPath: CommandLine.arguments[tiny ? 3 : 2])
    guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
        let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
        image.width == image.height, image.width >= (tiny ? 128 : 512)
    else { throw CocoaError(.fileReadCorruptFile) }
    Artwork(ctx: context, side: size, device: image).render()
    try writePNG(context, to: url)
}

private func writePNG(_ context: CGContext, to url: URL) throws {
    guard let icon = context.makeImage(),
        let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)
    else { throw CocoaError(.fileWriteUnknown) }
    CGImageDestinationAddImage(destination, icon, nil)
    guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
}

private enum Badge: String, CaseIterable {
    case ready = "TransmitterTemplate"
    case unavailable = "TransmitterIdleTemplate"
}

// Inset the microphone into the shell, with a transparent gap around it.
private func drawBadge(_ badge: Badge, in context: CGContext, scale: Int) {
    context.setBlendMode(.clear)
    context.fillEllipse(in: CGRect(x: 12.25, y: -1, width: 8.5, height: 10.5))
    context.setBlendMode(.normal)
    // Keep the slash's clear edge from cutting into the transmitter.
    context.beginTransparencyLayer(auxiliaryInfo: nil)
    defer { context.endTransparencyLayer() }

    // Snap both edges of the capsule to whole pixels at either scale.
    let half: CGFloat = scale == 1 ? 1.5 : 1
    let capsule = CGRect(x: 16.5 - half, y: 3.5, width: 2 * half, height: 4.5)
    context.addPath(CGPath(roundedRect: capsule, cornerWidth: half, cornerHeight: half, transform: nil))
    context.fillPath()
    let radius = half + 1.5
    let center = CGPoint(x: capsule.midX, y: radius + 2)
    context.setLineWidth(1)
    context.setLineCap(.round)
    context.move(to: CGPoint(x: center.x - radius, y: center.y + 0.75))
    context.addArc(center: center, radius: radius, startAngle: .pi, endAngle: 2 * .pi, clockwise: false)
    context.addLine(to: CGPoint(x: center.x + radius, y: center.y + 0.75))
    context.strokePath()

    guard badge == .unavailable else { return }
    // Place the diagonal through pixel centers at both resolutions.
    let offset: CGFloat = scale == 1 ? 0 : 0.25
    let slash = CGMutablePath()
    slash.move(to: CGPoint(x: 14 + offset, y: 7 + offset))
    slash.addLine(to: CGPoint(x: 19.5, y: 1.5 + 2 * offset))
    context.setBlendMode(.clear)
    context.setLineWidth(2)
    context.addPath(slash)
    context.strokePath()
    context.setBlendMode(.normal)
    context.setLineWidth(1)
    context.addPath(slash)
    context.strokePath()
}

// The same face plate as the Blender model, cut into a 15 pt square.
// All states share one 21 × 19 pt canvas so the menu anchor never shifts.
private func menuIcons(in directory: URL) throws {
    let data = try Data(contentsOf: URL(fileURLWithPath: "Artwork/Inlay.json"))
    let plate = CGMutablePath()
    for ring in try JSONDecoder().decode([[CGPoint]].self, from: data) {
        plate.addLines(between: ring)
        plate.closeSubpath()
    }
    let bounds = plate.boundingBox
    guard !bounds.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
    let factor = 11.4 / bounds.width
    // Leave a clear strip of shell between the last letter and the cutout.
    let placement = CGAffineTransform(translationX: 9.25, y: 10.85)
        .scaledBy(x: factor, y: factor)
        .translatedBy(x: -bounds.midX, y: -bounds.midY)
    for scale in [1, 2] {
        for badge in Badge.allCases {
            guard
                let context = CGContext(
                    data: nil, width: 21 * scale, height: 19 * scale, bitsPerComponent: 8, bytesPerRow: 0,
                    space: rgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { throw CocoaError(.fileWriteUnknown) }
            context.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
            context.setFillColor(gray: 0, alpha: 1)
            context.addPath(contour(2, 3, 15, 15, 5))
            context.fillPath()
            context.saveGState()
            context.concatenate(placement)
            context.setBlendMode(.clear)
            context.addPath(plate)
            context.fillPath()
            context.restoreGState()
            drawBadge(badge, in: context, scale: scale)
            let filename = badge.rawValue + (scale == 1 ? ".png" : "@2x.png")
            try writePNG(context, to: directory.appendingPathComponent(filename))
        }
    }
}

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
try menuIcons(in: folder.deletingLastPathComponent())
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let filename = "icon_\(size)x\(size)" + (scale == 1 ? "" : "@2x") + ".png"
        try render(size: size * scale, url: folder.appendingPathComponent(filename))
    }
}
