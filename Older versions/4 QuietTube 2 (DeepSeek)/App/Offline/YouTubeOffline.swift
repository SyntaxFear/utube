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
    func isSaving(_ id: String) -> Bool { saving[id] != nil }

    /// The saved videos as songs for the music player.
    var songs: [Song] {
        videos.map { Song(id: $0.file, title: $0.title, artist: $0.channel, length: $0.seconds, added: $0.added) }
    }
    func file(of song: Song) -> URL { folder.appending(path: song.id) }
    func picture(of song: Song) -> URL { pictures.appending(path: Self.pictureName(for: song.id)) }
    private static func pictureName(for file: String) -> String { file.appending(".jpg") }

    /// Asks YouTube for the best sound, downloads it, and keeps it unchanged.
    /// Google's video servers sometimes refuse a link: then a fresh one is asked for and tried again.
    func save(_ video: Video) {
        guard !isSaved(video.id), !isSaving(video.id) else { return }
        saving[video.id] = video
        tasks[video.id] = Task {
            do {
                var info = try await askAudio(video.id)
                try Task.checkCancellation()
                var raw = Data()
                var lastError: Error?
                for attempt in 1...5 {
                    do { raw = try await fetch(info); lastError = nil; break }
                    catch {
                        lastError = error
                        guard !Task.isCancelled else { throw CancellationError() }
                        try? await Task.sleep(for: .seconds(1))
                        info = try await askAudio(video.id)
                    }
                }
                if let lastError { throw lastError }
                try Task.checkCancellation()
                // A long video takes a moment to unpack; this happens off the main thread.
                let (data, seconds) = try await Task.detached(priority: .userInitiated) {
                    try info.isOpus ? WebmToOgg.convert(raw, title: info.title, artist: info.channel) : (raw, info.seconds)
                }.value
                try Task.checkCancellation()
                let file = "yt-\(video.id).\(info.isOpus ? "ogg" : "m4a")"
                try data.write(to: folder.appending(path: file), options: .atomic)
                let saved = Saved(id: video.id, title: info.title.isEmpty ? video.title : info.title,
                                  channel: info.channel.isEmpty ? video.channel : info.channel,
                                  file: file, seconds: seconds > 0 ? seconds : info.seconds)
                videos.insert(saved, at: 0)
                persist()
                // Its picture, for the list and the lock screen. Without it, a music note is shown.
                if let pictureURL = URL(string: "https://i.ytimg.com/vi/\(video.id)/hqdefault.jpg"),
                   let (image, _) = try? await YouTubeOffline.session.data(from: pictureURL) {
                    try? image.write(to: pictures.appending(path: Self.pictureName(for: file)), options: .atomic)
                }
            } catch is CancellationError {
                // The user stopped it: say nothing.
            } catch {
                problem = Self.words(error)
            }
            saving[video.id] = nil
            tasks[video.id] = nil
        }
    }

    struct Refused: Error {}

    /// The whole sound in one request. Google's servers want the byte range written out in full, and a
    /// browser-like name; without those, they answer 403 with an empty body.
    nonisolated static func download(_ audio: YouTube.OfflineAudio) async throws -> Data {
        guard audio.size > 0 else { throw Refused() }
        var request = URLRequest(url: audio.url)
        request.timeoutInterval = 60
        request.setValue("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/146.0.0.0 Safari/537.36", forHTTPHeaderField: "User-Agent")
        request.setValue("bytes=0-\(audio.size - 1)", forHTTPHeaderField: "Range")
        let (data, answer) = try await session.data(for: request)
        let code = (answer as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 206 || code == 200, data.count == audio.size else { throw Refused() }
        return data
    }

    func cancel(_ id: String) {
        tasks[id]?.cancel()
        tasks[id] = nil
        saving[id] = nil
    }

    func remove(_ id: String) {
        guard let saved = videos.first(where: { $0.id == id }) else { return }
        try? FileManager.default.removeItem(at: folder.appending(path: saved.file))
        try? FileManager.default.removeItem(at: pictures.appending(path: Self.pictureName(for: saved.file)))
        videos.removeAll { $0.id == id }
        persist()
    }

    private func persist() { try? JSONEncoder().encode(videos).write(to: index, options: .atomic) }

    private static func words(_ error: Error) -> String {
        if let failure = error as? WebmToOgg.Failure { return failure.message }
        if let problem = error as? YouTube.Problem { return problem.errorDescription ?? "This video can't be saved offline." }
        if error is URLError { return plainWords(error) }
        if error is Refused { return "YouTube wouldn't send this video just now. Try again in a moment." }
        return "This video couldn't be saved. Check the internet connection and try again."
    }
}

/// Anything that can hand the music player the file and picture of a song.
@MainActor protocol SongSource: AnyObject {
    func file(of song: Song) -> URL
    func picture(of song: Song) -> URL
}

extension SongStore: SongSource {}
