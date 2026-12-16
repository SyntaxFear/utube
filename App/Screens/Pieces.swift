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

