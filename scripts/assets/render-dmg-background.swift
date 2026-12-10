import AppKit
import ImageIO
import UniformTypeIdentifiers

let arguments = CommandLine.arguments
guard arguments.count == 3 else {
    FileHandle.standardError.write(Data("usage: render-dmg-background.swift <night-sky-1320x800.png> <output.png>\n".utf8))
    exit(2)
}

let scale: CGFloat = 2
let pointSize = CGSize(width: 660, height: 400)
let pixelWidth = Int(pointSize.width * scale)
let pixelHeight = Int(pointSize.height * scale)

guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: arguments[1]) as CFURL, nil),
      let art = CGImageSourceCreateImageAtIndex(source, 0, nil),
      art.width == pixelWidth, art.height == pixelHeight
else {
    FileHandle.standardError.write(Data("FATAL: the Night sky art must be a \(pixelWidth)x\(pixelHeight) image.\n".utf8))
    exit(1)
}

guard let context = CGContext(
    data: nil,
    width: pixelWidth,
    height: pixelHeight,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: CGColorSpace(name: CGColorSpace.sRGB)!,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else { exit(1) }

context.draw(art, in: CGRect(x: 0, y: 0, width: pixelWidth, height: pixelHeight))
context.scaleBy(x: scale, y: scale)
context.translateBy(x: 0, y: pointSize.height)
context.scaleBy(x: 1, y: -1)

let ink = NSColor(srgbRed: 0xF3 / 255, green: 0xF1 / 255, blue: 0xFF / 255, alpha: 1)
let mute = NSColor(srgbRed: 0xC4 / 255, green: 0xC8 / 255, blue: 0xEC / 255, alpha: 1)

let iconRowY: CGFloat = 180
context.setStrokeColor(ink.cgColor)
context.setLineWidth(4)
context.setLineCap(.round)
context.setLineJoin(.round)
context.move(to: CGPoint(x: 266, y: iconRowY))
context.addLine(to: CGPoint(x: 394, y: iconRowY))
context.strokePath()
context.move(to: CGPoint(x: 381, y: iconRowY - 12))
context.addLine(to: CGPoint(x: 395, y: iconRowY))
context.addLine(to: CGPoint(x: 381, y: iconRowY + 12))
context.strokePath()

let labelCenterY: CGFloat = 254
for (centerX, width) in [(CGFloat(165), CGFloat(76)), (CGFloat(495), CGFloat(104))] {
    let pill = CGRect(x: centerX - width / 2, y: labelCenterY - 10, width: width, height: 20)
    context.addPath(CGPath(roundedRect: pill, cornerWidth: 10, cornerHeight: 10, transform: nil))
    context.setFillColor(ink.withAlphaComponent(0.92).cgColor)
    context.fillPath()
}

func drawCentered(_ text: String, font: NSFont, color: NSColor, baseline: CGFloat) {
    let line = CTLineCreateWithAttributedString(NSAttributedString(
        string: text,
        attributes: [.font: font, .foregroundColor: color]
    ))
    let width = CTLineGetTypographicBounds(line, nil, nil, nil)
    context.saveGState()
    context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
    context.textPosition = CGPoint(x: (pointSize.width - width) / 2, y: baseline)
    CTLineDraw(line, context)
    context.restoreGState()
}

drawCentered(
    "Drag Snoozy to Applications",
    font: .systemFont(ofSize: 19, weight: .bold),
    color: ink,
    baseline: 312
)
drawCentered(
    "Then open it from Applications to get started.",
    font: .systemFont(ofSize: 14, weight: .regular),
    color: mute,
    baseline: 336
)

guard let image = context.makeImage(),
      let destination = CGImageDestinationCreateWithURL(
          URL(fileURLWithPath: arguments[2]) as CFURL,
          UTType.png.identifier as CFString,
          1,
          nil
      )
else { exit(1) }
CGImageDestinationAddImage(destination, image, [
    kCGImagePropertyDPIWidth: 72 * scale,
    kCGImagePropertyDPIHeight: 72 * scale,
] as CFDictionary)
guard CGImageDestinationFinalize(destination) else { exit(1) }
