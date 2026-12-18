import AppKit

// Finder draws the real app and Applications icons over this background.
let size = NSSize(width: 660, height: 394)
let ink = NSColor(srgbRed: 0.1, green: 0.08, blue: 0.06, alpha: 1)
let red = NSColor(srgbRed: 0.91, green: 0.15, blue: 0.03, alpha: 1)
let output = URL(filePath: CommandLine.arguments[1])

func line(_ text: String, y: CGFloat, points: CGFloat, weight: NSFont.Weight) {
    let attributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: points, weight: weight),
        .foregroundColor: ink,
        .kern: -points * 0.025
    ]
    let label = NSAttributedString(string: text, attributes: attributes)
    let bounds = label.size()
    label.draw(at: NSPoint(x: (size.width - bounds.width) / 2, y: size.height - y - bounds.height / 2))
}

for scale in 1...2 {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width) * scale,
                                  pixelsHigh: Int(size.height) * scale, bitsPerSample: 8, samplesPerPixel: 4,
                                  hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                  bytesPerRow: 0, bitsPerPixel: 0)!
    bitmap.size = size
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    NSColor(srgbRed: 1, green: 0.9, blue: 0.45, alpha: 1).setFill()
    NSRect(origin: .zero, size: size).fill()
    line("Install Comilla", y: 58, points: 36, weight: .bold)
    line("Drag Comilla to Applications.", y: 97, points: 18, weight: .medium)
    let arrow = NSBezierPath()
    arrow.move(to: NSPoint(x: 259, y: 192))
    arrow.curve(to: NSPoint(x: 400, y: 192), controlPoint1: NSPoint(x: 298, y: 149),
                controlPoint2: NSPoint(x: 358, y: 149))
    arrow.move(to: NSPoint(x: 366, y: 193))
    arrow.line(to: NSPoint(x: 400, y: 192))
    arrow.line(to: NSPoint(x: 395, y: 159))
    red.setStroke()
    arrow.lineWidth = 9
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    arrow.stroke()
    line("Open Comilla from Applications to set up English.", y: 351, points: 15, weight: .medium)
    NSGraphicsContext.restoreGraphicsState()
    let path = output.appending(path: scale == 1 ? "install.png" : "install@2x.png")
    try bitmap.representation(using: .png, properties: [:])!.write(to: path)
}
