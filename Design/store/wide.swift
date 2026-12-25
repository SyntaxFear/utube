// The first set (Dec 24 2026). Since Dec 25 2026 the pictures and the header come from shots/ (node render.cjs, node wide.cjs).
import AppKit
// wide.swift OUT W H TITLE SUB files…: phones in a row on a dark red background, or no phones for a plain back.
let a = CommandLine.arguments, W = Double(a[2])!, H = Double(a[3])!
let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W), pixelsHigh: Int(H), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r)
func c(_ h: Int) -> NSColor { NSColor(srgbRed: Double(h>>16)/255, green: Double(h>>8&255)/255, blue: Double(h&255)/255, alpha: 1) }
NSGradient(starting: c(0xFF4A42), ending: c(0x8E0018))!.draw(in: NSRect(x: 0, y: 0, width: W, height: H), angle: -60)
NSGradient(starting: NSColor.white.withAlphaComponent(0.22), ending: NSColor.white.withAlphaComponent(0))!.draw(fromCenter: NSPoint(x: W*0.72, y: H*0.6), radius: 0, toCenter: NSPoint(x: W*0.72, y: H*0.6), radius: H*0.95, options: [])
let f = Array(a.dropFirst(6)), n = Double(max(1, f.count)), ph = W / H < 1.6 ? H * 0.72 : H * 0.80, pw = ph * 1320 / 2868, gap = pw * 0.12
let u = H / 1646, LEFT = f.count > 1 ? 0.06 : 0.13, BIG = f.count > 1 && W / H < 1.6 ? 118.0 : f.count > 1 && W / H < 2 ? 138.0 : 172.0
func text(_ s: String, _ size: Double, _ w: NSFont.Weight, _ al: Double, _ y: Double) -> Double {
  let t = NSAttributedString(string: s.replacingOccurrences(of: "|", with: "\n"), attributes: [.font: NSFont.systemFont(ofSize: size, weight: w), .foregroundColor: NSColor.white.withAlphaComponent(al), .kern: -size * 0.02])
  let b = t.boundingRect(with: NSSize(width: W * 0.46, height: H), options: .usesLineFragmentOrigin); t.draw(with: NSRect(x: W * LEFT, y: y - b.height, width: W * 0.46, height: b.height), options: .usesLineFragmentOrigin); return b.height }
let ic = 210 * u; let top = H * 0.80
let icon = NSRect(x: W * LEFT, y: top - ic, width: ic, height: ic)
NSGraphicsContext.saveGraphicsState(); NSBezierPath(roundedRect: icon, xRadius: ic * 0.225, yRadius: ic * 0.225).addClip(); NSImage(contentsOfFile: "/Volumes/Personal/Projects/UTube/Design/icon/chosen.png")!.draw(in: icon); NSGraphicsContext.restoreGraphicsState()
NSColor.white.withAlphaComponent(0.35).setStroke(); let ib = NSBezierPath(roundedRect: icon, xRadius: ic * 0.225, yRadius: ic * 0.225); ib.lineWidth = 3 * u; ib.stroke()
let h1 = text(a[4], BIG * u, .bold, 1, top - ic - 60 * u)
_ = text(a[5], 72 * u, .medium, 0.88, top - ic - 60 * u - h1 - 40 * u)
let total = n * pw + (n - 1) * gap; var x = W * (1 - LEFT) - total
for file in f {
  let q = NSRect(x: x, y: (H - ph) / 2, width: pw, height: ph)
  NSGraphicsContext.saveGraphicsState(); let sh = NSShadow(); sh.shadowBlurRadius = 60 * u; sh.shadowOffset = NSSize(width: 0, height: -20 * u); sh.shadowColor = .black.withAlphaComponent(0.45); sh.set(); NSColor.black.setFill()
  NSBezierPath(roundedRect: q.insetBy(dx: -9 * u, dy: -9 * u), xRadius: pw * 0.135, yRadius: pw * 0.135).fill(); NSGraphicsContext.restoreGraphicsState()
  if file != "-" { NSGraphicsContext.saveGraphicsState(); NSBezierPath(roundedRect: q, xRadius: pw * 0.122, yRadius: pw * 0.122).addClip(); NSImage(contentsOfFile: file)!.draw(in: q); NSGraphicsContext.restoreGraphicsState() }
  print(Int(q.minX), Int(H - q.maxY), Int(pw), Int(ph)); x += pw + gap }
let full = CGContext(data: nil, width: Int(W), height: Int(H), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
full.draw(r.cgImage!, in: CGRect(x: 0, y: 0, width: W, height: H))
let out = NSBitmapImageRep(cgImage: full.makeImage()!)
try! out.representation(using: a[1].hasSuffix("png") ? .png : .jpeg, properties: [.compressionFactor: 0.9])!.write(to: URL(fileURLWithPath: a[1]))
