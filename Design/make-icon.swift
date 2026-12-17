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
            let sx = Int((Double(x) - 512) / zoom + 512), sy = Int((Double(y) - 500) / zoom + 500)
            let a = (0..<size).contains(sx) && (0..<size).contains(sy) ? symbol[sy * size + sx] : 0
            for i in 0..<3 {
                let b = top[i] + (bottom[i] - top[i]) * t, f = f0[i] + (f1[i] - f0[i]) * t
                bytes[(y * size + x) * 4 + i] = UInt8((b + (f - b) * a) * 255)
            }
        }
    }
    save(bytes, file, width)
}

