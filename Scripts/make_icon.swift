// Draws the Mirror app icon: a framed oval hand mirror on a soft gradient tile.
// Usage: swift Scripts/make_icon.swift <output.iconset dir>
import AppKit

let out = URL(fileURLWithPath: CommandLine.arguments[1])
try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

func draw(_ px: Int) -> Data {
    let s = CGFloat(px)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    // Tile (macOS icon grid: ~80% of the canvas, rounded)
    let inset = s * 0.1
    let tile = NSRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let tilePath = NSBezierPath(roundedRect: tile, xRadius: tile.width * 0.225, yRadius: tile.width * 0.225)
    NSGradient(starting: NSColor(calibratedRed: 0.99, green: 0.80, blue: 0.70, alpha: 1),
               ending: NSColor(calibratedRed: 0.93, green: 0.55, blue: 0.62, alpha: 1))!
        .draw(in: tilePath, angle: -90)

    // Frame
    let w = tile.width * 0.56, h = tile.height * 0.70
    let frame = NSRect(x: s / 2 - w / 2, y: s / 2 - h / 2, width: w, height: h)
    NSColor(calibratedRed: 0.98, green: 0.93, blue: 0.86, alpha: 1).setFill()
    NSBezierPath(ovalIn: frame).fill()

    // Glass
    let glass = frame.insetBy(dx: w * 0.09, dy: w * 0.09)
    let glassPath = NSBezierPath(ovalIn: glass)
    NSGradient(starting: NSColor(calibratedRed: 0.70, green: 0.86, blue: 0.97, alpha: 1),
               ending: NSColor(calibratedRed: 0.36, green: 0.58, blue: 0.86, alpha: 1))!
        .draw(in: glassPath, angle: -60)

    // Shine
    NSGraphicsContext.current?.saveGraphicsState()
    glassPath.addClip()
    let shine = NSBezierPath()
    let g = glass
    shine.move(to: NSPoint(x: g.minX + g.width * 0.18, y: g.minY + g.height * 0.50))
    shine.line(to: NSPoint(x: g.minX + g.width * 0.48, y: g.maxY))
    shine.line(to: NSPoint(x: g.minX + g.width * 0.70, y: g.maxY))
    shine.line(to: NSPoint(x: g.minX + g.width * 0.18, y: g.minY + g.height * 0.24))
    shine.close()
    NSColor(white: 1, alpha: 0.45).setFill()
    shine.fill()
    NSGraphicsContext.current?.restoreGraphicsState()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        try! draw(base * scale).write(to: out.appendingPathComponent(name))
    }
}
