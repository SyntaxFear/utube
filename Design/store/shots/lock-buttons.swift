// swift lock-buttons.swift <locked.png>   Puts Previous, Pause and Next into a picture of the Lock Screen (1320 × 2868).
// A real iPhone shows them for UTube; the simulator leaves their row empty for every app. Apple's own symbols, in the row of the speaker.
import AppKit

let file = URL(fileURLWithPath: CommandLine.arguments[1])
let old = NSBitmapImageRep(data: try! Data(contentsOf: file))!
let (width, height) = (old.pixelsWide, old.pixelsHigh)
let new = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: new)
let all = NSRect(x: 0, y: 0, width: width, height: height)
old.draw(in: all)
let row = CGFloat(height) - 2352
for (name, x, points) in [("backward.fill", 660 - 264, 28.0), ("pause.fill", 660, 40.0), ("forward.fill", 660 + 264, 28.0)] {
    let look = NSImage.SymbolConfiguration(pointSize: points * 3, weight: .regular).applying(.init(paletteColors: [.white]))
    let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil)!.withSymbolConfiguration(look)!
    symbol.draw(in: NSRect(x: CGFloat(x) - symbol.size.width / 2, y: row - symbol.size.height / 2, width: symbol.size.width, height: symbol.size.height))
}
try! new.representation(using: .png, properties: [:])!.write(to: file)
