// The first set (Dec 24 2026). Since Dec 25 2026 the pictures and the header come from shots/ (node render.cjs, node wide.cjs).
import AppKit
let W = 1320.0, H = 2868.0
let all: [(String, String, String, Int, Int)] = [("player","Your music,\nbeautifully simple","1",0xFF4A42,0xC4001F),("classic","The classic player\nis back","2",0x3A3A3C,0x111113),("widget","Full control from\nyour Home Screen","3",0xFF7A3D,0xE0102C),("equalizer","Shape the sound\nyour way","4",0x5B2A86,0x141E5A),("offline","Plays anywhere,\neven offline","5",0x0B8793,0x0A3D4A)]
func c(_ h: Int) -> NSColor { NSColor(srgbRed: Double(h>>16)/255, green: Double(h>>8&255)/255, blue: Double(h&255)/255, alpha: 1) }
for (file, text, n, a, b) in all {
  let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W), pixelsHigh: Int(H), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r)
  NSGradient(starting: c(a), ending: c(b))!.draw(in: NSRect(x: 0, y: 0, width: W, height: H), angle: -90)
  let p = NSMutableParagraphStyle(); p.alignment = .center; p.lineSpacing = 4
  let s = NSAttributedString(string: text, attributes: [.font: NSFont.systemFont(ofSize: 118, weight: .bold), .foregroundColor: NSColor.white, .paragraphStyle: p, .kern: -2])
  let box = s.boundingRect(with: NSSize(width: W - 100, height: 600), options: .usesLineFragmentOrigin)
  s.draw(with: NSRect(x: 50, y: H - 190 - box.height, width: W - 100, height: box.height), options: .usesLineFragmentOrigin)
  let w = 1060.0, h = w * 2868 / 1320, x = (W - w) / 2, y = H - 620 - h
  let rect = NSRect(x: x, y: y, width: w, height: h), path = NSBezierPath(roundedRect: rect, xRadius: 130, yRadius: 130)
  NSGraphicsContext.saveGraphicsState()
  let sh = NSShadow(); sh.shadowBlurRadius = 70; sh.shadowOffset = NSSize(width: 0, height: -20); sh.shadowColor = .black.withAlphaComponent(0.4); sh.set(); NSColor.black.setFill()
  NSBezierPath(roundedRect: rect.insetBy(dx: -16, dy: -16), xRadius: 146, yRadius: 146).fill(); NSGraphicsContext.restoreGraphicsState()
  NSGraphicsContext.saveGraphicsState(); path.addClip(); NSImage(contentsOfFile: "screens/" + file + ".png")!.draw(in: rect); NSGraphicsContext.restoreGraphicsState()
  let full = CGContext(data: nil, width: Int(W), height: Int(H), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
  full.draw(r.cgImage!, in: CGRect(x: 0, y: 0, width: W, height: H))
  try! NSBitmapImageRep(cgImage: full.makeImage()!).representation(using: .jpeg, properties: [.compressionFactor: 0.9])!.write(to: URL(fileURLWithPath: "store-\(n).jpg"))
}
