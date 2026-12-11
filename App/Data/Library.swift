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

