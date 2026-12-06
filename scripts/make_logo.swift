// Renders the Awesome Shot logo concepts (A = the shipped "Notch Tag" icon).
// Usage: swift scripts/make_logo.swift <output-folder>   then copy A.png to the AppIcon set.
import AppKit

let N: CGFloat = 1024
func canvas(_ draw: (CGContext) -> Void) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(N), pixelsHigh: Int(N), bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext
    cg.translateBy(x: 0, y: N); cg.scaleBy(x: 1, y: -1) // top-left origin
    draw(cg)
    NSGraphicsContext.restoreGraphicsState()
    return rep
}
func save(_ rep: NSBitmapImageRep, _ path: String) { try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path)) }
func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor { CGColor(red: r/255, green: g/255, blue: b/255, alpha: a) }
let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
let tileRadius: CGFloat = 186
func tilePath() -> CGPath { CGPath(roundedRect: tile, cornerWidth: tileRadius, cornerHeight: tileRadius, transform: nil) }
func drawTile(_ c: CGContext, _ top: CGColor, _ bottom: CGColor) {
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: 14), blur: 30, color: rgb(0,0,0,0.35))
    c.addPath(tilePath()); c.setFillColor(bottom); c.fillPath()
    c.restoreGState()
    c.saveGState(); c.addPath(tilePath()); c.clip()
    let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [top, bottom] as CFArray, locations: [0, 1])!
    c.drawLinearGradient(g, start: CGPoint(x: 0, y: tile.minY), end: CGPoint(x: 0, y: tile.maxY), options: [])
    // soft top highlight
    let h = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [rgb(255,255,255,0.18), rgb(255,255,255,0)] as CFArray, locations: [0, 1])!
    c.drawLinearGradient(h, start: CGPoint(x: 0, y: tile.minY), end: CGPoint(x: 0, y: tile.minY + 300), options: [])
    c.restoreGState()
}
/// Notch with little ears: top edge at y, centred at cx.
func notchPath(cx: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, ear: CGFloat, r: CGFloat) -> CGPath {
    let p = CGMutablePath(); let l = cx - w/2, rr = cx + w/2
    p.move(to: CGPoint(x: l - ear, y: y))
    p.addQuadCurve(to: CGPoint(x: l, y: y + ear), control: CGPoint(x: l, y: y))
    p.addLine(to: CGPoint(x: l, y: y + h - r))
    p.addQuadCurve(to: CGPoint(x: l + r, y: y + h), control: CGPoint(x: l, y: y + h))
    p.addLine(to: CGPoint(x: rr - r, y: y + h))
    p.addQuadCurve(to: CGPoint(x: rr, y: y + h - r), control: CGPoint(x: rr, y: y + h))
    p.addLine(to: CGPoint(x: rr, y: y + ear))
    p.addQuadCurve(to: CGPoint(x: rr + ear, y: y), control: CGPoint(x: rr, y: y))
    p.closeSubpath(); return p
}
func rr(_ r: CGRect, _ rad: CGFloat) -> CGPath { CGPath(roundedRect: r, cornerWidth: rad, cornerHeight: rad, transform: nil) }

// ---------- A: Notch Tag ----------
save(canvas { c in
    drawTile(c, rgb(58,60,70), rgb(22,23,28))
    c.saveGState(); c.addPath(tilePath()); c.clip()
    // island grows from the top edge of the tile
    c.addPath(notchPath(cx: 512, y: tile.minY, w: 300, h: 92, ear: 26, r: 40)); c.setFillColor(rgb(0,0,0)); c.fillPath()
    c.restoreGState()
    // string from island
    c.setStrokeColor(rgb(255,255,255,0.55)); c.setLineWidth(8); c.setLineCap(.round)
    c.move(to: CGPoint(x: 512, y: 192)); c.addLine(to: CGPoint(x: 512, y: 330)); c.strokePath()
    // the tag (tilted)
    c.saveGState()
    c.translateBy(x: 512, y: 330); c.rotate(by: -0.10)
    let card = CGRect(x: -250, y: 0, width: 500, height: 420)
    c.setShadow(offset: CGSize(width: 0, height: 24), blur: 40, color: rgb(0,0,0,0.5))
    c.addPath(rr(card, 64)); c.setFillColor(rgb(250,250,252)); c.fillPath()
    c.setShadow(offset: .zero, blur: 0, color: nil)
    // hole
    c.addEllipse(in: CGRect(x: -18, y: 22, width: 36, height: 36)); c.setFillColor(rgb(22,23,28)); c.fillPath()
    // photo
    let photo = CGRect(x: -200, y: 84, width: 400, height: 190)
    c.saveGState(); c.addPath(rr(photo, 30)); c.clip()
    let pg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [rgb(255,138,76), rgb(255,64,129), rgb(124,77,255)] as CFArray, locations: [0, 0.55, 1])!
    c.drawLinearGradient(pg, start: CGPoint(x: photo.minX, y: photo.minY), end: CGPoint(x: photo.maxX, y: photo.maxY), options: [])
    // little sun + hills
    c.addEllipse(in: CGRect(x: 80, y: 112, width: 60, height: 60)); c.setFillColor(rgb(255,255,255,0.85)); c.fillPath()
    let hill = CGMutablePath(); hill.move(to: CGPoint(x: -200, y: 274)); hill.addLine(to: CGPoint(x: -90, y: 180)); hill.addLine(to: CGPoint(x: 0, y: 250)); hill.addLine(to: CGPoint(x: 60, y: 205)); hill.addLine(to: CGPoint(x: 200, y: 274)); hill.closeSubpath()
    c.addPath(hill); c.setFillColor(rgb(255,255,255,0.35)); c.fillPath()
    c.restoreGState()
    // name line + cursor
    c.addPath(rr(CGRect(x: -200, y: 312, width: 250, height: 34), 17)); c.setFillColor(rgb(28,28,32)); c.fillPath()
    c.addPath(rr(CGRect(x: 66, y: 300, width: 12, height: 58), 6)); c.setFillColor(rgb(124,77,255)); c.fillPath()
    c.restoreGState()
}, "\(CommandLine.arguments[1])/A.png")

// ---------- B: Island Drop ----------
save(canvas { c in
    drawTile(c, rgb(246,247,250), rgb(214,218,228))
    c.saveGState(); c.addPath(tilePath()); c.clip()
    // expanded island (dynamic island style)
    c.setShadow(offset: CGSize(width: 0, height: 20), blur: 36, color: rgb(0,0,0,0.35))
    c.addPath(notchPath(cx: 512, y: tile.minY, w: 640, h: 470, ear: 34, r: 120)); c.setFillColor(rgb(8,8,10)); c.fillPath()
    c.restoreGState()
    // inside island: photo thumbnail + name lines
    let thumb = CGRect(x: 262, y: 230, width: 210, height: 210)
    c.saveGState(); c.addPath(rr(thumb, 44)); c.clip()
    let pg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [rgb(64,200,255), rgb(80,110,255), rgb(170,80,255)] as CFArray, locations: [0, 0.5, 1])!
    c.drawLinearGradient(pg, start: CGPoint(x: thumb.minX, y: thumb.minY), end: CGPoint(x: thumb.maxX, y: thumb.maxY), options: [])
    c.addEllipse(in: CGRect(x: 395, y: 255, width: 44, height: 44)); c.setFillColor(rgb(255,255,255,0.9)); c.fillPath()
    c.restoreGState()
    c.addPath(rr(CGRect(x: 512, y: 262, width: 250, height: 40), 20)); c.setFillColor(rgb(255,255,255)); c.fillPath()
    c.addPath(rr(CGRect(x: 512, y: 330, width: 170, height: 30), 15)); c.setFillColor(rgb(255,255,255,0.35)); c.fillPath()
    c.addPath(rr(CGRect(x: 640, y: 392, width: 122, height: 48), 24)); c.setFillColor(rgb(255,255,255)); c.fillPath()
    // big checkmark badge bottom
    c.setShadow(offset: CGSize(width: 0, height: 14), blur: 24, color: rgb(0,0,0,0.25))
    c.addEllipse(in: CGRect(x: 412, y: 612, width: 200, height: 200)); c.setFillColor(rgb(52,199,89)); c.fillPath()
    c.setShadow(offset: .zero, blur: 0, color: nil)
    c.setStrokeColor(rgb(255,255,255)); c.setLineWidth(30); c.setLineCap(.round); c.setLineJoin(.round)
    c.move(to: CGPoint(x: 462, y: 712)); c.addLine(to: CGPoint(x: 498, y: 748)); c.addLine(to: CGPoint(x: 566, y: 676)); c.strokePath()
}, "\(CommandLine.arguments[1])/B.png")

// ---------- C: Viewfinder Cursor ----------
save(canvas { c in
    drawTile(c, rgb(255,94,98), rgb(160,60,255))
    c.saveGState(); c.addPath(tilePath()); c.clip()
    c.addPath(notchPath(cx: 512, y: tile.minY, w: 260, h: 70, ear: 22, r: 32)); c.setFillColor(rgb(0,0,0)); c.fillPath()
    c.restoreGState()
    // viewfinder corners
    c.setStrokeColor(rgb(255,255,255)); c.setLineWidth(44); c.setLineCap(.round); c.setLineJoin(.round)
    let f = CGRect(x: 250, y: 300, width: 524, height: 420); let a: CGFloat = 110
    for (p, dx, dy) in [(CGPoint(x: f.minX, y: f.minY), 1.0, 1.0), (CGPoint(x: f.maxX, y: f.minY), -1.0, 1.0), (CGPoint(x: f.minX, y: f.maxY), 1.0, -1.0), (CGPoint(x: f.maxX, y: f.maxY), -1.0, -1.0)] {
        c.move(to: CGPoint(x: p.x, y: p.y + dy * a)); c.addLine(to: p); c.addLine(to: CGPoint(x: p.x + dx * a, y: p.y))
    }
    c.strokePath()
    // "Aa|" text cursor
    let font = NSFont.systemFont(ofSize: 230, weight: .heavy)
    let s = NSAttributedString(string: "Aa", attributes: [.font: font, .foregroundColor: NSColor.white])
    NSGraphicsContext.saveGraphicsState()
    c.saveGState(); c.translateBy(x: 0, y: N); c.scaleBy(x: 1, y: -1)
    s.draw(at: NSPoint(x: 318, y: N - 660))
    c.restoreGState()
    NSGraphicsContext.restoreGraphicsState()
    c.addPath(rr(CGRect(x: 650, y: 410, width: 26, height: 210), 13)); c.setFillColor(rgb(255,255,255)); c.fillPath()
}, "\(CommandLine.arguments[1])/C.png")

// comparison sheet
let sheet = NSImage(size: NSSize(width: 1500, height: 560))
sheet.lockFocus()
NSColor(white: 0.95, alpha: 1).setFill(); NSRect(x: 0, y: 0, width: 1500, height: 560).fill()
for (i, n) in ["A", "B", "C"].enumerated() {
    let img = NSImage(contentsOfFile: "\(CommandLine.arguments[1])/\(n).png")!
    img.draw(in: NSRect(x: 40 + i * 490, y: 90, width: 440, height: 440))
    let label = ["A  Notch Tag", "B  Island Drop", "C  Viewfinder Cursor"][i]
    NSAttributedString(string: label, attributes: [.font: NSFont.systemFont(ofSize: 30, weight: .semibold)]).draw(at: NSPoint(x: 150 + i * 490, y: 30))
}
sheet.unlockFocus()
let rep = NSBitmapImageRep(data: sheet.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(CommandLine.arguments[1])/sheet.png"))
print("ok")
