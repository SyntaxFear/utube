// Draws the app icon and launch logo: a red play button wearing headphones.
// Run: swift Design/make-icon.swift
import AppKit

let assets = "QuietTube/Assets.xcassets"

func draw(_ file: String, top: NSColor, bottom: NSColor, ink: NSColor, redTop: NSColor, redBottom: NSColor, play: NSColor, size: Int = 1024) {
    // No alpha channel: iOS icons must be fully opaque.
    let canvas = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                           space: CGColorSpace(name: CGColorSpace.sRGB)!,
                           bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    NSGraphicsContext.current = NSGraphicsContext(cgContext: canvas, flipped: false)
    canvas.scaleBy(x: Double(size) / 1024, y: Double(size) / 1024)
    NSGradient(starting: top, ending: bottom)!.draw(in: NSRect(x: 0, y: 0, width: 1024, height: 1024), angle: -90)
    let gap = top.blended(withFraction: 0.5, of: bottom)!

    // Red button
    let button = NSBezierPath(roundedRect: NSRect(x: 196, y: 178, width: 632, height: 456), xRadius: 124, yRadius: 124)
    NSGradient(starting: redTop, ending: redBottom)!.draw(in: button, angle: -90)

    // Play triangle, optically centred
    let t = NSBezierPath()
    t.move(to: NSPoint(x: 446, y: 302)); t.line(to: NSPoint(x: 446, y: 510)); t.line(to: NSPoint(x: 622, y: 406)); t.close()
    t.lineJoinStyle = .round; t.lineWidth = 40
    play.setFill(); play.setStroke(); t.fill(); t.stroke()

    // Ear cups and headband on top, with a thin gap cut out of the red button around the cups
    let cups = [132.0, 772.0].map { NSRect(x: $0, y: 262, width: 120, height: 288) }
    NSGraphicsContext.saveGraphicsState()
    button.addClip()
    gap.setFill()
    for cup in cups { NSBezierPath(roundedRect: cup.insetBy(dx: -20, dy: -20), xRadius: 80, yRadius: 80).fill() }
    NSGraphicsContext.restoreGraphicsState()
    let band = NSBezierPath()
    band.move(to: NSPoint(x: 196, y: 420))
    band.line(to: NSPoint(x: 196, y: 540))
    band.curve(to: NSPoint(x: 512, y: 846), controlPoint1: NSPoint(x: 196, y: 716), controlPoint2: NSPoint(x: 336, y: 846))
    band.curve(to: NSPoint(x: 828, y: 540), controlPoint1: NSPoint(x: 688, y: 846), controlPoint2: NSPoint(x: 828, y: 716))
    band.line(to: NSPoint(x: 828, y: 420))
    band.lineWidth = 60
    ink.setStroke(); band.stroke()
    ink.setFill()
    for cup in cups { NSBezierPath(roundedRect: cup, xRadius: 60, yRadius: 60).fill() }
    let png = NSBitmapImageRep(cgImage: canvas.makeImage()!).representation(using: .png, properties: [:])!
    try! png.write(to: URL(fileURLWithPath: "\(assets)/\(file).png"))
}

func rgb(_ hex: Int) -> NSColor {
    NSColor(deviceRed: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, alpha: 1)
}
draw("AppIcon.appiconset/icon", top: rgb(0xFFFFFF), bottom: rgb(0xF1F1F3), ink: rgb(0x17171A), redTop: rgb(0xFF2A2A), redBottom: rgb(0xE60012), play: .white)
draw("AppIcon.appiconset/icon-dark", top: rgb(0x232326), bottom: rgb(0x0E0E10), ink: rgb(0xF2F2F4), redTop: rgb(0xFF3030), redBottom: rgb(0xE00012), play: .white)
draw("AppIcon.appiconset/icon-tinted", top: rgb(0x000000), bottom: rgb(0x000000), ink: rgb(0xFFFFFF), redTop: rgb(0x9A9A9A), redBottom: rgb(0x808080), play: .white)
// Launch logo: 128 points, on the plain launch background
draw("LaunchLogo.imageset/logo", top: .white, bottom: .white, ink: rgb(0x17171A), redTop: rgb(0xFF2A2A), redBottom: rgb(0xE60012), play: .white, size: 384)
draw("LaunchLogo.imageset/logo-dark", top: rgb(0x0F0F0F), bottom: rgb(0x0F0F0F), ink: rgb(0xF2F2F4), redTop: rgb(0xFF3030), redBottom: rgb(0xE00012), play: .white, size: 384)
