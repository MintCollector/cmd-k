// Draws CmdK's app icon: one sculpted ultramarine keycap (K centred, ⌘ as a top-left sublegend) on a graphite tile.
// Run: swift scripts/make-icon.swift <out.png>   (1024×1024). `make icon` turns it into AppIcon.icns.
import AppKit

let size: CGFloat = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png"

func color(_ hex: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

// macOS icon grid: an 824pt rounded square, centred, with room for the system shadow.
let tile = NSRect(x: 100, y: 100, width: 824, height: 824)
let tilePath = NSBezierPath(roundedRect: tile, xRadius: 186, yRadius: 186)
ctx.saveGState()
let tileShadow = NSShadow()
tileShadow.shadowColor = color(0x000000, 0.35)
tileShadow.shadowBlurRadius = 24
tileShadow.shadowOffset = NSSize(width: 0, height: -10)
tileShadow.set()
color(0x1F2125).setFill()
tilePath.fill()
ctx.restoreGState()
NSGradient(starting: color(0x3A3D44), ending: color(0x1C1E22))!.draw(in: tilePath, angle: -90)
// Hairline highlight along the top edge of the tile.
color(0xFFFFFF, 0.08).setStroke()
let rim = NSBezierPath(roundedRect: tile.insetBy(dx: 1.5, dy: 1.5), xRadius: 185, yRadius: 185)
rim.lineWidth = 3
rim.stroke()

// The keycap: a skirt (side walls) and a smaller top face, seen from slightly above.
let cap = NSRect(x: 262, y: 236, width: 500, height: 520)
ctx.saveGState()
let capShadow = NSShadow()
capShadow.shadowColor = color(0x000000, 0.55)
capShadow.shadowBlurRadius = 40
capShadow.shadowOffset = NSSize(width: 0, height: -22)
capShadow.set()
color(0x2A34A8).setFill()
NSBezierPath(roundedRect: cap, xRadius: 92, yRadius: 92).fill()
ctx.restoreGState()
let skirt = NSBezierPath(roundedRect: cap, xRadius: 92, yRadius: 92)
NSGradient(starting: color(0x3D49CF), ending: color(0x232C92))!.draw(in: skirt, angle: -90)

let top = NSRect(x: cap.minX + 44, y: cap.minY + 96, width: cap.width - 88, height: cap.height - 128)
let topPath = NSBezierPath(roundedRect: top, xRadius: 70, yRadius: 70)
NSGradient(colors: [color(0x7B87FF), color(0x5A67F6), color(0x4F5BF2)], atLocations: [0, 0.55, 1],
           colorSpace: .sRGB)!.draw(in: topPath, angle: -90)
// The dish: the top face is lit from above and dips slightly toward the middle.
NSGraphicsContext.saveGraphicsState()
topPath.addClip()
NSGradient(starting: color(0x1B238A, 0.18), ending: color(0x1B238A, 0.0))!
    .draw(in: topPath, relativeCenterPosition: NSPoint(x: 0, y: -0.1))
NSGraphicsContext.restoreGraphicsState()
color(0xFFFFFF, 0.28).setStroke()
let gleam = NSBezierPath(roundedRect: top.insetBy(dx: 2, dy: 2), xRadius: 68, yRadius: 68)
gleam.lineWidth = 3
gleam.stroke()

// Legends: a big K, and ⌘ as a sublegend in the top-left, like a real keycap.
func draw(_ s: String, size: CGFloat, weight: NSFont.Weight, at point: NSPoint, centred: Bool) {
    var font = NSFont.systemFont(ofSize: size, weight: weight)
    if let rounded = font.fontDescriptor.withDesign(.rounded) { font = NSFont(descriptor: rounded, size: size) ?? font }
    let shadow = NSShadow()
    shadow.shadowColor = color(0x141A6B, 0.45)
    shadow.shadowBlurRadius = 6
    shadow.shadowOffset = NSSize(width: 0, height: -4)
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color(0xF5F6FF), .shadow: shadow]
    let text = NSAttributedString(string: s, attributes: attrs)
    let b = text.size()
    text.draw(at: centred ? NSPoint(x: point.x - b.width / 2, y: point.y - b.height / 2) : point)
}
// K centred on its ink (not its line box), so it sits in the true middle of the face.
var kFont = NSFont.systemFont(ofSize: 240, weight: .bold)
if let rounded = kFont.fontDescriptor.withDesign(.rounded) { kFont = NSFont(descriptor: rounded, size: 240) ?? kFont }
let kShadow = NSShadow()
kShadow.shadowColor = color(0x141A6B, 0.45)
kShadow.shadowBlurRadius = 6
kShadow.shadowOffset = NSSize(width: 0, height: -4)
let k = NSAttributedString(string: "K", attributes: [.font: kFont, .foregroundColor: color(0xF5F6FF), .shadow: kShadow])
let kLine = CTLineCreateWithAttributedString(k)
let cg = NSGraphicsContext.current!.cgContext
let ink = CTLineGetImageBounds(kLine, cg)
cg.textPosition = CGPoint(x: top.midX - ink.midX, y: top.midY - ink.midY)
CTLineDraw(kLine, cg)
draw("⌘", size: 72, weight: .semibold, at: NSPoint(x: top.minX + 34, y: top.maxY - 104), centred: false)

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
