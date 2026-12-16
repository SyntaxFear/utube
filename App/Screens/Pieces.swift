import ImageIO
import SwiftUI

/// A picture from the internet, prepared off the main thread so scrolling stays smooth.
struct RemoteImage: View {
    let url: URL?
    var fallback: URL?
    var width: CGFloat = 440
    @State private var image: UIImage?
    @State private var tries = 0

    var body: some View {
        // The empty colour decides the size; the picture only fills it.
        Color(.secondarySystemFill)
            .overlay { if let image { Image(uiImage: image).resizable().scaledToFill() } }
            .clipped()
            .onReceive(NotificationCenter.default.publisher(for: .internetIsBack)) { _ in if image == nil { tries += 1 } }
            .task(id: "\(tries) \(url?.absoluteString ?? "")") {
                if let url, let ready = Pictures.ready(url, width) { image = ready; return }
                image = nil
                var found: UIImage?
                if let url { found = await Pictures.load(url, width) }
                if found == nil, let fallback, !Task.isCancelled { found = await Pictures.load(fallback, width) }
                if !Task.isCancelled { withAnimation(.easeOut(duration: 0.15)) { image = found } }
            }
    }
}

enum Pictures {
    private static let memory: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 120_000_000
        return cache
    }()
    private static func key(_ url: URL, _ width: CGFloat) -> NSString { "\(Int(width)) \(url.absoluteString)" as NSString }

    static func ready(_ url: URL, _ width: CGFloat) -> UIImage? { memory.object(forKey: key(url, width)) }

    static func load(_ url: URL, _ width: CGFloat) async -> UIImage? {
        guard let (data, answer) = try? await URLSession.shared.data(from: url),
              (answer as? HTTPURLResponse)?.statusCode ?? 200 == 200 else { return nil }
        let settings: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceShouldCacheImmediately: true,
                                         kCGImageSourceThumbnailMaxPixelSize: width * 3]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let picture = CGImageSourceCreateThumbnailAtIndex(source, 0, settings as CFDictionary) else { return nil }
        let image = UIImage(cgImage: picture)
        memory.setObject(image, forKey: key(url, width), cost: picture.bytesPerRow * picture.height)
        return image
    }
}

