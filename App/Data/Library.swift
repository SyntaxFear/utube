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

