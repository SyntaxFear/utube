import Foundation
import Observation

/// What the app remembers, kept only on this phone: followed channels, watched videos, past searches.
@MainActor @Observable
final class Library {
    struct Watched: Codable, Identifiable {
        var video: Video
        var seconds: Double = 0
        var length: Double = 0
        /// Missing for videos watched before this was added.
        var day: Date?
        var id: String { video.id }
        /// Views, age and LIVE were true back then, so history leaves them out.
        var plain: Video {
            var plain = video
            plain.views = ""
            plain.published = ""
            plain.isLive = false
            return plain
        }
        /// 0…1, for the red line under a thumbnail.
        var progress: Double { length > 0 ? min(1, seconds / length) : 0 }
    }
    private struct Saved: Codable {
        var following: [Channel] = []
        var watched: [Watched] = []
        var searches: [String] = []

        init() {}
        // A part that is missing, because an older version saved the file, is simply empty.
        init(from decoder: Decoder) throws {
            let parts = try decoder.container(keyedBy: CodingKeys.self)
            following = try parts.decodeIfPresent([Channel].self, forKey: .following) ?? []
            watched = try parts.decodeIfPresent([Watched].self, forKey: .watched) ?? []
            searches = try parts.decodeIfPresent([String].self, forKey: .searches) ?? []
        }
    }

    private var saved: Saved
    private let file: URL
    private var canSave = true

    init(folder: URL = .applicationSupportDirectory) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        file = folder.appending(path: "library.json")
        if let data = try? Data(contentsOf: file) {
            if let old = try? JSONDecoder().decode(Saved.self, from: data) {
                saved = old
                return
            }
            // Never overwrite a file that can't be read; keep it aside.
            try? FileManager.default.moveItem(at: file, to: folder.appending(path: "library-unreadable-\(Int(Date().timeIntervalSince1970)).json"))
        }
        // There, but not readable right now (a phone just restarted and still locked): leave it alone.
        canSave = !FileManager.default.fileExists(atPath: file.path())
        saved = Saved()
    }

    var following: [Channel] { saved.following }
    var watched: [Watched] { saved.watched }
    var searches: [String] { saved.searches }

    func follows(_ channel: Channel) -> Bool { saved.following.contains(channel) }

    func toggleFollow(_ channel: Channel) {
        if follows(channel) {
            saved.following.removeAll { $0 == channel }
        } else {
            saved.following.insert(channel, at: 0)
        }
        save()
    }

    func progress(of id: String) -> Double { saved.watched.first { $0.id == id }?.progress ?? 0 }

    /// Where to continue. Songs and other short videos, and ones nearly finished or barely started, begin again.
    func resumePoint(for id: String) -> Double {
        guard let old = saved.watched.first(where: { $0.id == id }), old.length > 420, old.seconds > 15, old.progress < 0.95 else { return 0 }
        return old.seconds
    }

    func remember(_ video: Video) {
        let old = saved.watched.first { $0.id == video.id }
        saved.watched.removeAll { $0.id == video.id }
        saved.watched.insert(Watched(video: video, seconds: old?.seconds ?? 0, length: old?.length ?? 0, day: Date()), at: 0)
        saved.watched = Array(saved.watched.prefix(500))
        save()
    }

    func note(_ id: String, seconds: Double, length: Double) {
        guard let index = saved.watched.firstIndex(where: { $0.id == id }), length > 0 else { return }
        saved.watched[index].seconds = seconds
        saved.watched[index].length = length
        save()
    }

    /// Takes a video out that never played. One that did keeps its place in history.
    func forgetUnplayed(_ id: String) { if progress(of: id) == 0 { forget(id) } }
    func forget(_ id: String) { saved.watched.removeAll { $0.id == id }; save() }
    func forgetAllWatched() { saved.watched = []; save() }

    func rememberSearch(_ words: String) {
        saved.searches.removeAll { $0.caseInsensitiveCompare(words) == .orderedSame }
        saved.searches.insert(words, at: 0)
        saved.searches = Array(saved.searches.prefix(20))
        save()
    }

    func forgetSearch(_ words: String) { saved.searches.removeAll { $0 == words }; save() }

    private func save() {
        guard canSave else { return }
        do { try JSONEncoder().encode(saved).write(to: file, options: .atomic) } catch {
            NSLog("QuietTube: could not save: \(error)")
        }
    }
}
