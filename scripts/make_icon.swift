// Renders the Awesome Shot app icon. Usage: swift scripts/make_icon.swift out.png
import AppKit

let size: CGFloat = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png"
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

// macOS icon grid: 824pt rounded square centred in 1024.
let inset: CGFloat = 100
let body = NSRect(x: inset, y: inset, width: size - 2 * inset, height: size - 2 * inset)
let radius: CGFloat = 185
let shape = NSBezierPath(roundedRect: body, xRadius: radius, yRadius: radius)

let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
shadow.shadowBlurRadius = 28
shadow.shadowOffset = NSSize(width: 0, height: -12)
NSGraphicsContext.saveGraphicsState()
shadow.set()
NSColor.black.setFill()
shape.fill()
NSGraphicsContext.restoreGraphicsState()

NSGradient(colors: [NSColor(red: 0.42, green: 0.27, blue: 1.0, alpha: 1),
                    NSColor(red: 0.10, green: 0.62, blue: 1.0, alpha: 1)])!
    .draw(in: shape, angle: -55)

// Notch pill at the top.
let notch = NSRect(x: size / 2 - 150, y: body.maxY - 92, width: 300, height: 92)
let notchPath = NSBezierPath()
notchPath.move(to: NSPoint(x: notch.minX - 20, y: notch.maxY))
notchPath.line(to: NSPoint(x: notch.maxX + 20, y: notch.maxY))
notchPath.curve(to: NSPoint(x: notch.maxX, y: notch.maxY - 20), controlPoint1: NSPoint(x: notch.maxX, y: notch.maxY), controlPoint2: NSPoint(x: notch.maxX, y: notch.maxY))
notchPath.line(to: NSPoint(x: notch.maxX, y: notch.minY + 40))
notchPath.curve(to: NSPoint(x: notch.maxX - 40, y: notch.minY), controlPoint1: NSPoint(x: notch.maxX, y: notch.minY), controlPoint2: NSPoint(x: notch.maxX, y: notch.minY))
notchPath.line(to: NSPoint(x: notch.minX + 40, y: notch.minY))
notchPath.curve(to: NSPoint(x: notch.minX, y: notch.minY + 40), controlPoint1: NSPoint(x: notch.minX, y: notch.minY), controlPoint2: NSPoint(x: notch.minX, y: notch.minY))
notchPath.line(to: NSPoint(x: notch.minX, y: notch.maxY - 20))
notchPath.curve(to: NSPoint(x: notch.minX - 20, y: notch.maxY), controlPoint1: NSPoint(x: notch.minX, y: notch.maxY), controlPoint2: NSPoint(x: notch.minX, y: notch.maxY))
notchPath.close()
NSGraphicsContext.saveGraphicsState()
shape.addClip()
NSColor(white: 0.05, alpha: 1).setFill()
notchPath.fill()
NSGraphicsContext.restoreGraphicsState()

// Viewfinder corners.
NSColor.white.setStroke()
let vf = NSRect(x: 262, y: 230, width: 500, height: 420)
let arm: CGFloat = 120
let corners = NSBezierPath()
corners.lineWidth = 46
corners.lineCapStyle = .round
corners.lineJoinStyle = .round
for (p, dx, dy) in [(NSPoint(x: vf.minX, y: vf.maxY), 1.0, -1.0), (NSPoint(x: vf.maxX, y: vf.maxY), -1.0, -1.0),
                    (NSPoint(x: vf.minX, y: vf.minY), 1.0, 1.0), (NSPoint(x: vf.maxX, y: vf.minY), -1.0, 1.0)] {
    corners.move(to: NSPoint(x: p.x, y: p.y + dy * arm))
    corners.line(to: p)
    corners.line(to: NSPoint(x: p.x + dx * arm, y: p.y))
}
corners.stroke()

// Sparkle in the middle.
func sparkle(center c: NSPoint, r: CGFloat) -> NSBezierPath {
    let p = NSBezierPath()
    let k = r * 0.22
    p.move(to: NSPoint(x: c.x, y: c.y + r))
    p.curve(to: NSPoint(x: c.x + r, y: c.y), controlPoint1: NSPoint(x: c.x + k, y: c.y + k), controlPoint2: NSPoint(x: c.x + k, y: c.y + k))
    p.curve(to: NSPoint(x: c.x, y: c.y - r), controlPoint1: NSPoint(x: c.x + k, y: c.y - k), controlPoint2: NSPoint(x: c.x + k, y: c.y - k))
    p.curve(to: NSPoint(x: c.x - r, y: c.y), controlPoint1: NSPoint(x: c.x - k, y: c.y - k), controlPoint2: NSPoint(x: c.x - k, y: c.y - k))
    p.curve(to: NSPoint(x: c.x, y: c.y + r), controlPoint1: NSPoint(x: c.x - k, y: c.y + k), controlPoint2: NSPoint(x: c.x - k, y: c.y + k))
    p.close()
    return p
}
NSColor.white.setFill()
sparkle(center: NSPoint(x: 500, y: 430), r: 125).fill()
NSColor.white.withAlphaComponent(0.85).setFill()
sparkle(center: NSPoint(x: 640, y: 545), r: 52).fill()

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
