// Draws the Tally app icon (1024x1024, opaque, full bleed; iOS applies the rounded mask).
// Run from the repo root:  swift Tools/MakeIcon.swift
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let space = CGColorSpace(name: CGColorSpace.sRGB)!
guard let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                          space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { fatalError("context") }

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: space, components: [
        CGFloat((hex >> 16) & 0xFF) / 255, CGFloat((hex >> 8) & 0xFF) / 255, CGFloat(hex & 0xFF) / 255, alpha,
    ])!
}

let teal: UInt32 = 0x14B8A6, indigo: UInt32 = 0x4338CA, ink: UInt32 = 0x1E1B4B

// Background: diagonal gradient, soft highlight top left.
let gradient = CGGradient(colorsSpace: space, colors: [color(0x22D3B6), color(teal), color(indigo)] as CFArray,
                          locations: [0, 0.35, 1])!
ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 1024), end: CGPoint(x: 1024, y: 0), options: [])
let glow = CGGradient(colorsSpace: space, colors: [color(0xFFFFFF, 0.28), color(0xFFFFFF, 0)] as CFArray, locations: [0, 1])!
ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 260, y: 840), startRadius: 0,
                       endCenter: CGPoint(x: 260, y: 840), endRadius: 640, options: [])

// Receipt paper with a zigzag torn bottom edge.
let left: CGFloat = 232, right: CGFloat = 792, top: CGFloat = 836, base: CGFloat = 206, tooth: CGFloat = 36, step: CGFloat = 56
let paper = CGMutablePath()
paper.move(to: CGPoint(x: left, y: base))
var x = left
while x < right - 1 {
    paper.addLine(to: CGPoint(x: x + step / 2, y: base - tooth))
    paper.addLine(to: CGPoint(x: x + step, y: base))
    x += step
}
paper.addLine(to: CGPoint(x: right, y: top - 48))
paper.addArc(tangent1End: CGPoint(x: right, y: top), tangent2End: CGPoint(x: right - 48, y: top), radius: 48)
paper.addLine(to: CGPoint(x: left + 48, y: top))
paper.addArc(tangent1End: CGPoint(x: left, y: top), tangent2End: CGPoint(x: left, y: top - 48), radius: 48)
paper.closeSubpath()

ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -26), blur: 56, color: color(ink, 0.42))
ctx.addPath(paper)
ctx.setFillColor(color(0xFFFFFF))
ctx.fillPath()
ctx.restoreGState()

func bar(_ rect: CGRect, _ fill: CGColor) {
    ctx.addPath(CGPath(roundedRect: rect, cornerWidth: rect.height / 2, cornerHeight: rect.height / 2, transform: nil))
    ctx.setFillColor(fill)
    ctx.fillPath()
}

// Header lines.
bar(CGRect(x: 292, y: 756, width: 300, height: 30), color(0xC7CEE6))
bar(CGRect(x: 292, y: 710, width: 190, height: 22), color(0xE3E7F5))

// Tally marks: four strokes struck through, the classic "five".
ctx.setLineCap(.round)
ctx.setLineWidth(38)
ctx.setStrokeColor(color(indigo))
for xPos: CGFloat in [364, 446, 528, 610] {
    ctx.move(to: CGPoint(x: xPos, y: 452))
    ctx.addLine(to: CGPoint(x: xPos, y: 656))
    ctx.strokePath()
}
ctx.setStrokeColor(color(teal))
ctx.setLineWidth(40)
ctx.move(to: CGPoint(x: 322, y: 470))
ctx.addLine(to: CGPoint(x: 652, y: 640))
ctx.strokePath()

// Tear-off dashed line.
ctx.setLineWidth(7)
ctx.setStrokeColor(color(0xC7CEE6))
ctx.setLineDash(phase: 0, lengths: [16, 14])
ctx.move(to: CGPoint(x: 292, y: 368))
ctx.addLine(to: CGPoint(x: 732, y: 368))
ctx.strokePath()
ctx.setLineDash(phase: 0, lengths: [])

// Total row.
bar(CGRect(x: 292, y: 292, width: 130, height: 26), color(0xC7CEE6))
bar(CGRect(x: 548, y: 280, width: 184, height: 46), color(indigo))

// AI sparkle overlapping the top right corner.
func sparkle(center c: CGPoint, radius r: CGFloat, fill: CGColor) {
    let p = CGMutablePath()
    let k = r * 0.16
    p.move(to: CGPoint(x: c.x, y: c.y + r))
    p.addQuadCurve(to: CGPoint(x: c.x + r, y: c.y), control: CGPoint(x: c.x + k, y: c.y + k))
    p.addQuadCurve(to: CGPoint(x: c.x, y: c.y - r), control: CGPoint(x: c.x + k, y: c.y - k))
    p.addQuadCurve(to: CGPoint(x: c.x - r, y: c.y), control: CGPoint(x: c.x - k, y: c.y - k))
    p.addQuadCurve(to: CGPoint(x: c.x, y: c.y + r), control: CGPoint(x: c.x - k, y: c.y + k))
    p.closeSubpath()
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: color(ink, 0.35))
    ctx.addPath(p)
    ctx.setFillColor(fill)
    ctx.fillPath()
    ctx.restoreGState()
}
sparkle(center: CGPoint(x: 772, y: 790), radius: 118, fill: color(0xFFD54A))
sparkle(center: CGPoint(x: 868, y: 668), radius: 46, fill: color(0xFFE88A))

guard let image = ctx.makeImage() else { fatalError("image") }
let url = URL(fileURLWithPath: "App/Assets.xcassets/AppIcon.appiconset/AppIcon.png")
guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { fatalError("dest") }
CGImageDestinationAddImage(dest, image, nil)
guard CGImageDestinationFinalize(dest) else { fatalError("write") }
print("wrote \(url.path)")
