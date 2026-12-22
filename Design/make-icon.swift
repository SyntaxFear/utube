// Makes the app icon versions and the launch logo from Design/icon/chosen.png (made with OpenAI's
// image model; its exact request is in the .json file beside it).
// Run in the project folder: swift Design/make-icon.swift
import AppKit

let assets = "App/Assets.xcassets"
let source = NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: "Design/icon/chosen.png")))!
let size = 1024
func rgb(_ hex: Int) -> [Double] { [Double(hex >> 16) / 255, Double(hex >> 8 & 255) / 255, Double(hex & 255) / 255] }

// The symbol is white on red, so green and blue together say how much of it is in each point.
var symbol = [Double](repeating: 0, count: size * size)
for y in 0..<size {
    for x in 0..<size {
        let c = source.colorAt(x: x, y: y)!.usingColorSpace(.sRGB)!
        let (g, b) = (Double(c.greenComponent), Double(c.blueComponent))
        symbol[y * size + x] = max(0, min(1, (min(g, b) - 0.35) / 0.5))
    }
}

/// Each point: background colours from top to bottom, with the symbol in its own colours on top.
func write(_ file: String, back: (Int, Int), front: (Int, Int), zoom: Double = 1, width: Int = 1024) {
    var bytes = [UInt8](repeating: 255, count: size * size * 4)
    for y in 0..<size {
        let t = Double(y) / Double(size - 1)
        let bottom = rgb(back.1), top = rgb(back.0), f0 = rgb(front.0), f1 = rgb(front.1)
        for x in 0..<size {
            // Zooms into the middle, for the launch logo.
            let sx = Int((Double(x) - 512) / zoom + 512), sy = Int((Double(y) - 512) / zoom + (zoom == 1 ? 512 : 545))
            let a = (0..<size).contains(sx) && (0..<size).contains(sy) ? symbol[sy * size + sx] : 0
            for i in 0..<3 {
                let b = top[i] + (bottom[i] - top[i]) * t, f = f0[i] + (f1[i] - f0[i]) * t
                bytes[(y * size + x) * 4 + i] = UInt8((b + (f - b) * a) * 255)
            }
        }
    }
    save(bytes, file, width)
}

func save(_ bytes: [UInt8], _ file: String, _ width: Int) {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!, info = CGImageAlphaInfo.noneSkipLast.rawValue // No transparency: iOS icons must be opaque.
    var bytes = bytes
    let full = CGContext(data: &bytes, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4, space: space, bitmapInfo: info)!.makeImage()!
    let small = CGContext(data: nil, width: width, height: width, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: info)!
    small.interpolationQuality = .high
    small.draw(full, in: CGRect(x: 0, y: 0, width: width, height: width))
    let png = NSBitmapImageRep(cgImage: small.makeImage()!).representation(using: .png, properties: [:])!
    try! png.write(to: URL(fileURLWithPath: "\(assets)/\(file).png"))
}

// The main icon is the picture itself.
let icon = URL(fileURLWithPath: "\(assets)/AppIcon.appiconset/icon.png")
try! Data(contentsOf: URL(fileURLWithPath: "Design/icon/chosen.png")).write(to: icon)
write("AppIcon.appiconset/icon-dark", back: (0x2A1418, 0x0D0507), front: (0xFF5A50, 0xE0102C))
write("AppIcon.appiconset/icon-tinted", back: (0x000000, 0x000000), front: (0xFFFFFF, 0xD8D8D8))
write("LaunchLogo.imageset/logo", back: (0xFFFFFF, 0xFFFFFF), front: (0xFF4A42, 0xC4001F), zoom: 1.25, width: 384)
write("LaunchLogo.imageset/logo-dark", back: (0x0F0F0F, 0x0F0F0F), front: (0xFF5A50, 0xE0102C), zoom: 1.25, width: 384)
