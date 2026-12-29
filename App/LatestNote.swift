import UIKit
import WidgetKit

/// Tells the widget what plays now.
@MainActor enum LatestNote {
    private static var last: Task<Void, Never>?
    /// What changes while the same thing plays.
    struct Facts {
        var isPlaying = false
        /// Of what is loaded. Nil: nothing is.
        var title: String?
        var sleeps = false
        /// Nil: nothing is loaded, and what the widget showed last stays.
        var next: [String]?
        var position = 0.0, length = 0.0, speed = 1.0
        var isLive = false
        /// Nothing is loaded: where Play would go on.
        var goesOnAt: Double?
        var at = Date()

        /// The bar moves on by itself, so only a jump counts.
        func isLike(_ old: Facts) -> Bool {
            let expected = old.position + (old.isPlaying ? at.timeIntervalSince(old.at) * old.speed : 0)
            return isPlaying == old.isPlaying && title == old.title && isLive == old.isLive && sleeps == old.sleeps && next == old.next && speed == old.speed
                && abs(length - old.length) < 1 && abs(position - expected) < 3
        }
        func put(in note: inout Latest) {
            (note.isPlaying, note.sleeps) = (isPlaying, sleeps)
            guard let next else {
                if let goesOnAt { note.position = goesOnAt }
                return
            }
            // The note can still be about the one before. Then this one's place says nothing.
            let isSame = title == nil || title == note.title
            (note.next, note.position, note.length, note.speed, note.noted) = (next, isSame ? position : 0, isSame ? length : 0, speed, at)
            note.isLive = isLive
        }
    }
    private static var facts: Facts?
    /// The facts as they are now, for what has this title.
    static var current: (String) -> Facts = { _ in Facts() }

    static func set(_ new: Facts) {
        if let facts, new.isLike(facts) { return }
        facts = nil // Only what was really saved counts as said.
        guard var note = Latest.load() else { return }
        new.put(in: &note)
        guard note.save() else { return Timings.note("the widget's note could not be saved") }
        facts = new
        WidgetCenter.shared.reloadAllTimelines()
    }
    /// The Home Screen can keep the look from before a press until something else happens. A second drawing
    /// shortly after the button has answered shows the new one.
    static func drawAgain() {
        let awake = UIApplication.shared.beginBackgroundTask()
        Task {
            for wait in [350, 900] {
                try? await Task.sleep(for: .milliseconds(wait))
                WidgetCenter.shared.reloadAllTimelines()
            }
            try? await Task.sleep(for: .milliseconds(300))
            UIApplication.shared.endBackgroundTask(awake)
        }
    }

    /// The history was cleared, and with it what Play would go on with.
    static func forget() {
        last?.cancel()
        facts = nil
        Latest.forget()
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// The title and picture of what was just started are saved too.
    static func finished() async { await last?.value }

    static func write(_ video: Video) {
        write(Latest(kind: .video, title: video.title, subtitle: video.channel)) { (try? await URLSession.shared.data(for: URLRequest(url: video.thumbnail, timeoutInterval: 5)))?.0 }
    }
    static func write(_ song: Song, picture: URL) {
        UserDefaults.standard.set(song.id, forKey: "lastSong")
        write(Latest(kind: .song, title: song.title, subtitle: song.artist)) { try? Data(contentsOf: picture) }
    }

    /// Fills the shape and cuts off the rest: YouTube's pictures come with black bars above and below.
    nonisolated private static func small(_ data: Data, isWide: Bool) -> Data? {
        guard let image = UIImage(data: data), image.size.width > 0, image.size.height > 0 else { return nil }
        let size = isWide ? CGSize(width: 640, height: 360) : CGSize(width: 420, height: 420)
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
            let now = current(note.title)
            facts = now
            now.put(in: &note)
            if !note.save() { facts = nil; Timings.note("the widget's note could not be saved") }
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
