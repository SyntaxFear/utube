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

