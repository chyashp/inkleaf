// Draws the Inkleaf icon (a leaf with a pen-nib slit) into an .iconset folder.
import AppKit

let out = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

func color(_ r: Int, _ g: Int, _ b: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: 1)
}

func draw(_ size: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let scale = NSAffineTransform()
    scale.scale(by: CGFloat(size) / 1024)
    scale.concat()

    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
    NSGradient(starting: color(22, 36, 58), ending: color(44, 72, 108))!.draw(in: tile, angle: 90)

    let base = NSPoint(x: 310, y: 270), tip = NSPoint(x: 750, y: 780)
    let leaf = NSBezierPath()
    leaf.move(to: base)
    leaf.curve(to: tip, controlPoint1: NSPoint(x: 210, y: 590), controlPoint2: NSPoint(x: 430, y: 790))
    leaf.curve(to: base, controlPoint1: NSPoint(x: 800, y: 500), controlPoint2: NSPoint(x: 640, y: 250))
    NSGradient(starting: color(72, 196, 140), ending: color(190, 240, 176))!.draw(in: leaf, angle: 50)

    let vein = NSBezierPath()
    vein.move(to: NSPoint(x: 245, y: 195))
    vein.line(to: NSPoint(x: 610, y: 618))
    vein.lineWidth = 30
    vein.lineCapStyle = .round
    color(22, 36, 58).setStroke()
    vein.stroke()
    color(22, 36, 58).setFill()
    NSBezierPath(ovalIn: NSRect(x: 578, y: 586, width: 64, height: 64)).fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for points in [16, 32, 128, 256, 512] {
    try draw(points).write(to: out.appendingPathComponent("icon_\(points)x\(points).png"))
    try draw(points * 2).write(to: out.appendingPathComponent("icon_\(points)x\(points)@2x.png"))
}
