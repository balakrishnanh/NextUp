import AppKit
import Foundation

guard CommandLine.arguments.count > 1 else {
    fputs("Usage: generate_icon.swift <output.iconset>\n", stderr)
    exit(1)
}

let outputDir = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

let sizes: [(name: String, px: Int)] = [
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

for item in sizes {
    let px = item.px
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: px,
        pixelsHigh: px,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: px, height: px)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    let s = CGFloat(px)
    let inset = s * 0.08
    let cardRect = NSRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let radius = s * 0.20

    // Background card
    let cardPath = NSBezierPath(roundedRect: cardRect, xRadius: radius, yRadius: radius)
    NSColor(srgbRed: 0.12, green: 0.13, blue: 0.16, alpha: 1.0).setFill()
    cardPath.fill()

    // Subtle border
    NSColor(white: 1.0, alpha: 0.14).setStroke()
    cardPath.lineWidth = max(1.0, s * 0.015)
    cardPath.stroke()

    // Left vertical accent pill (signature NextUp/Notion-style color bar)
    let barWidth = s * 0.11
    let barHeight = s * 0.48
    let barX = cardRect.minX + s * 0.17
    let barY = cardRect.midY - barHeight / 2
    let barRect = NSRect(x: barX, y: barY, width: barWidth, height: barHeight)
    let barPath = NSBezierPath(roundedRect: barRect, xRadius: barWidth / 2, yRadius: barWidth / 2)
    NSColor(srgbRed: 0.25, green: 0.56, blue: 0.98, alpha: 1.0).setFill()
    barPath.fill()

    // Two clean event lines to the right of the accent pill
    let lineX = barRect.maxX + s * 0.10
    let line1Rect = NSRect(
        x: lineX,
        y: cardRect.midY + s * 0.06,
        width: s * 0.36,
        height: s * 0.095
    )
    let line2Rect = NSRect(
        x: lineX,
        y: cardRect.midY - s * 0.14,
        width: s * 0.24,
        height: s * 0.085
    )

    NSColor(white: 0.96, alpha: 0.95).setFill()
    NSBezierPath(roundedRect: line1Rect, xRadius: line1Rect.height / 2, yRadius: line1Rect.height / 2).fill()

    NSColor(white: 0.72, alpha: 0.75).setFill()
    NSBezierPath(roundedRect: line2Rect, xRadius: line2Rect.height / 2, yRadius: line2Rect.height / 2).fill()

    NSGraphicsContext.restoreGraphicsState()

    let pngData = rep.representation(using: .png, properties: [:])!
    try pngData.write(to: outputDir.appendingPathComponent(item.name))
}
