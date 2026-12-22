// Draws a made-up food-delivery order summary used to test the scanner.
// Run from the repo root:  swift Tools/MakeSampleOrder.swift
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

let width = 1170, height = 1700
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                    space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))

func line(_ text: String, size: CGFloat, y: CGFloat, x: CGFloat? = nil, rightEdge: CGFloat? = nil, bold: Bool = false) {
    let font = CTFontCreateWithName((bold ? "HelveticaNeue-Bold" : "HelveticaNeue") as CFString, size, nil)
    let attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(red: 0.1, green: 0.1, blue: 0.12, alpha: 1),
    ]
    let ctLine = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
    let textWidth = CTLineGetTypographicBounds(ctLine, nil, nil, nil)
    ctx.textPosition = CGPoint(x: rightEdge.map { $0 - CGFloat(textWidth) } ?? x ?? 60, y: CGFloat(height) - y)
    CTLineDraw(ctLine, ctx)
}

line("9:41", size: 40, y: 80, x: 80, bold: true)
line("Order Summary", size: 58, y: 220, bold: true)
line("Swiggy", size: 52, y: 330, bold: true)
line("Order #123456789", size: 38, y: 400)
line("Ordered on 20 Dec 2026, 8:45 PM", size: 38, y: 460)

let rows: [(String, String)] = [
    ("1 x Paneer Tikka", "₹250"),
    ("2 x Garlic Naan", "₹100"),
    ("Item Total", "₹350"),
    ("Delivery Partner Fee", "₹30"),
    ("Platform Fee", "₹5"),
    ("GST and Restaurant Charges", "₹22"),
    ("Coupon: SAVE50", "-₹50"),
    ("Grand Total", "₹357"),
]
var y: CGFloat = 620
for (label, amount) in rows {
    let isTotal = label == "Grand Total"
    line(label, size: 44, y: y, bold: isTotal)
    line(amount, size: 44, y: y, rightEdge: 1110, bold: isTotal)
    y += 96
}
line("You saved ₹50 on this order", size: 38, y: y + 40)

let url = URL(fileURLWithPath: "Docs/samples/sample-order.png")
let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
CGImageDestinationFinalize(dest)
print("wrote \(url.path)")
