import UIKit
import WidgetKit

/// Tells the widget what plays now.
@MainActor enum LatestNote {
    private static var last: Task<Void, Never>?

    static func write(_ video: Video) {
        write(Latest(kind: .video, title: video.title, subtitle: video.channel)) { (try? await URLSession.shared.data(from: video.thumbnail))?.0 }
    }
    static func write(_ song: Song, picture: URL) {
        UserDefaults.standard.set(song.id, forKey: "lastSong")
        write(Latest(kind: .song, title: song.title, subtitle: song.artist)) { try? Data(contentsOf: picture) }
    }

    /// Fills the shape and cuts off the rest: YouTube's pictures come with black bars above and below.
    nonisolated private static func small(_ data: Data, isWide: Bool) -> Data? {
        guard let image = UIImage(data: data), image.size.width > 0, image.size.height > 0 else { return nil }
        let size = isWide ? CGSize(width: 480, height: 270) : CGSize(width: 360, height: 360)
        let scale = max(size.width / image.size.width, size.height / image.size.height)
        let (width, height) = (image.size.width * scale, image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.7) { _ in
            image.draw(in: CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2, width: width, height: height))
        }
    }

    private static func write(_ note: Latest, picture: @escaping @Sendable () async -> Data?) {
        guard !note.title.isEmpty else { return }
        last?.cancel()
        last = Task {
            var note = note
            if let data = await picture() { note.picture = await Task.detached { small(data, isWide: note.kind == .video) }.value }
            guard !Task.isCancelled else { return }
            if !note.save() { Timings.note("the widget's note could not be saved") }
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
