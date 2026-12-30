import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let args = CommandLine.arguments
guard args.count >= 2 else {
    fputs("Usage: generate_icon.swift <output.iconset>\n", stderr)
    exit(1)
}

let iconsetURL = URL(fileURLWithPath: args[1], isDirectory: true)
try FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)

let specs: [(name: String, pixels: Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

let colorSpace = CGColorSpaceCreateDeviceRGB()

for spec in specs {
    let size = spec.pixels
    let s = CGFloat(size)
    guard let ctx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { continue }

    ctx.clear(CGRect(x: 0, y: 0, width: s, height: s))

    // macOS squircle-like rounded rect inset
    let inset = s * 0.08
    let cardRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let corner = s * 0.21
    let path = CGPath(roundedRect: cardRect, cornerWidth: corner, cornerHeight: corner, transform: nil)

    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()

    // Subtle monochrome obsidian gradient
    let gradColors = [
        CGColor(red: 0.14, green: 0.145, blue: 0.16, alpha: 1.0),
        CGColor(red: 0.05, green: 0.055, blue: 0.065, alpha: 1.0)
    ] as CFArray
    if let grad = CGGradient(colorsSpace: colorSpace, colors: gradColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            grad,
            start: CGPoint(x: s * 0.5, y: s - inset),
            end: CGPoint(x: s * 0.5, y: inset),
            options: []
        )
    }

    // Minimal horizon ridge at bottom
    ctx.setFillColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.045))
    ctx.beginPath()
    ctx.move(to: CGPoint(x: inset, y: inset))
    ctx.addLine(to: CGPoint(x: inset, y: s * 0.34))
    ctx.addQuadCurve(
        to: CGPoint(x: s - inset, y: s * 0.28),
        control: CGPoint(x: s * 0.52, y: s * 0.43)
    )
    ctx.addLine(to: CGPoint(x: s - inset, y: inset))
    ctx.closePath()
    ctx.fillPath()
    ctx.restoreGState()

    // Crisp 1pt-scaled inner border
    ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.18))
    ctx.setLineWidth(max(1.0, s * 0.014))
    ctx.addPath(path)
    ctx.strokePath()

    // Minimal Focus Ring + Center Dot
    let center = CGPoint(x: s * 0.5, y: s * 0.52)
    let ringRadius = s * 0.20
    ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.22))
    ctx.setLineWidth(max(1.5, s * 0.042))
    ctx.addArc(center: center, radius: ringRadius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.strokePath()

    // Active 270-degree focus arc
    ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.94))
    ctx.setLineCap(.round)
    ctx.setLineWidth(max(1.5, s * 0.042))
    ctx.addArc(center: center, radius: ringRadius, startAngle: .pi * 0.5, endAngle: -.pi, clockwise: true)
    ctx.strokePath()

    // Center focus dot
    let dotRadius = max(1.2, s * 0.045)
    ctx.setFillColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.95))
    ctx.fillEllipse(in: CGRect(
        x: center.x - dotRadius,
        y: center.y - dotRadius,
        width: dotRadius * 2,
        height: dotRadius * 2
    ))

    if let image = ctx.makeImage() {
        let outURL = iconsetURL.appendingPathComponent(spec.name)
        if let dest = CGImageDestinationCreateWithURL(outURL as CFURL, UTType.png.identifier as CFString, 1, nil) {
            CGImageDestinationAddImage(dest, image, nil)
            CGImageDestinationFinalize(dest)
        }
    }
}
