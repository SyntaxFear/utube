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

