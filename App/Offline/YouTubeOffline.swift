import Foundation
import Observation
import UIKit

/// YouTube videos saved on this phone for listening without internet.
/// The sound is kept exactly as YouTube sent it: Opus 48 kHz stereo, put into an Ogg file without re-encoding.
/// It plays through the app's own music player, so it gets the lock screen, Next and the equalizer.
@MainActor @Observable
final class YouTubeOffline: SongSource {
    struct Saved: Codable, Identifiable {
        /// The video's id.
        var id: String
        var title: String
        var channel: String
        /// The file's name inside the app's folder.
        var file: String
        var seconds: Double
        var added = Date()
    }

