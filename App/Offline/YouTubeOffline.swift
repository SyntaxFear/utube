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

    private(set) var videos: [Saved] = []
    /// Videos being saved now, by id, so a row can show a spinner and its title.
    private(set) var saving: [String: Video] = [:]
    var problem: String?

    @ObservationIgnored let folder: URL
    @ObservationIgnored private let pictures: URL
    @ObservationIgnored private let index: URL
    @ObservationIgnored private let askAudio: (String) async throws -> YouTube.OfflineAudio
    @ObservationIgnored private let fetch: (YouTube.OfflineAudio) async throws -> Data
    @ObservationIgnored private var tasks: [String: Task<Void, Never>] = [:]

    /// No cookies, and nothing is kept between downloads. The audio comes straight from Google's video servers.
    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 3600
        return URLSession(configuration: config)
    }()

    init(folder: URL = .applicationSupportDirectory.appending(path: "YouTubeOffline"),
         askAudio: @escaping (String) async throws -> YouTube.OfflineAudio = YouTube.offlineAudio,
         fetch: @escaping (YouTube.OfflineAudio) async throws -> Data = YouTubeOffline.download) {
        self.folder = folder
        self.askAudio = askAudio
        self.fetch = fetch
        pictures = folder.appending(path: "pictures")
        index = folder.appending(path: "videos.json")
        try? FileManager.default.createDirectory(at: pictures, withIntermediateDirectories: true)
        let saved = (try? JSONDecoder().decode([Saved].self, from: Data(contentsOf: index))) ?? []
        videos = saved.filter { FileManager.default.fileExists(atPath: folder.appending(path: $0.file).path(percentEncoded: false)) }
    }

    func isSaved(_ id: String) -> Bool { videos.contains { $0.id == id } }
