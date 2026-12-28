import Foundation
import Network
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
        /// Saved by Auto-download, which may remove it again. Missing for videos you saved yourself.
        var isAuto: Bool?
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
    /// Each download's ticket. One that wakes up after being stopped leaves the place to a newer one.
    @ObservationIgnored private var current: [String: UUID] = [:]
    /// Each download that was started. Waiting ones look at this, so they never wait twice for the same one.
    @ObservationIgnored private var downloads: [String: UUID] = [:]
    /// How long to wait before asking again after a refused link. Shorter in tests.
    @ObservationIgnored var retryDelay = 1.0
    /// Where the Auto-download choices are remembered. Tests use a place of their own.
    @ObservationIgnored var settings = UserDefaults.standard

    // MARK: Auto-download

    /// How many watched videos are kept for offline. 0 is off.
    static let limits = [25, 50, 100, 200]
    /// What is kept before you choose: on, the newest 200 watched videos.
    static let defaultLimit = 200
    /// Chosen under Auto-download. Remembered between launches.
    var autoLimit: Int {
        didSet {
            guard autoLimit != oldValue else { return }
            settings.set(autoLimit, forKey: "offlineAuto")
            // A change of mind gets a fresh try at the videos that couldn't be saved.
            // A video you removed stays away until you watch it again.
            failed.removeAll()
            autoChanged()
        }
    }
    /// Save only on Wi‑Fi, not on mobile data. On at first.
    var wifiOnly: Bool {
        didSet {
            guard wifiOnly != oldValue else { return }
            settings.set(wifiOnly, forKey: "offlineWifiOnly")
            autoChanged()
        }
    }
    /// The watch history, newest watched first. Given by the library when the app starts.
    @ObservationIgnored var history: () -> [Library.Watched] = { [] }
    /// False while the history can't be read. Then it seems empty, and nothing may be removed because of that.
    @ObservationIgnored var knowsHistory: () -> Bool = { true }
    /// Whether the music player has this file open, and what it does when one is removed.
    @ObservationIgnored var isPlaying: (String) -> Bool = { _ in false }
    @ObservationIgnored var removed: (Song) -> Void = { _ in }
    /// The list of saved videos was read. Until then it must not be written.
    @ObservationIgnored private var isRead = false
    /// No room on the phone. Auto-download waits until something is removed or the app starts again.
    @ObservationIgnored private var isFull = false
    /// Auto-download leaves out what is larger: unpacking it needs several times its size in memory.
    static let largestAuto = 150_000_000
    /// Videos watched while Auto-download was on, newest first. Only these are kept; older history is not touched.
    @ObservationIgnored private var candidates: [String] = []
    /// Whether the phone is on Wi‑Fi now. Exchanged in tests.
    @ObservationIgnored var onWiFi: () -> Bool = { false }
    /// Videos Auto-download tried and couldn't save, until they are tried again by themselves.
    @ObservationIgnored private var failed: [String: Date] = [:]
    /// Videos you removed or stopped. They stay away until you watch them again, also after a restart.
    @ObservationIgnored private var declined: [String: Date] = [:]
    /// Auto-download's own downloads that are running now.
    @ObservationIgnored private var autoSaves: Set<String> = []
    @ObservationIgnored private var autoRunning = false
    @ObservationIgnored private var autoAgain = false
    @ObservationIgnored let wifi = NWPathMonitor(requiredInterfaceType: .wifi)
    @ObservationIgnored private var wifiIsOn = false
    /// A video that couldn't be saved is tried again by itself after this long. Shorter in tests.
    @ObservationIgnored var retryAfter: TimeInterval = 3 * 3600
    @ObservationIgnored private var retryTask: Task<Void, Never>?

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
         fetch: @escaping (YouTube.OfflineAudio) async throws -> Data = YouTubeOffline.download,
         settings: UserDefaults = .standard) {
        self.folder = folder
        self.askAudio = askAudio
        self.fetch = fetch
        self.settings = settings
        // On at first, keeping the newest 200 watched videos, until you choose something else.
        autoLimit = settings.object(forKey: "offlineAuto") == nil ? YouTubeOffline.defaultLimit : settings.integer(forKey: "offlineAuto")
        wifiOnly = settings.object(forKey: "offlineWifiOnly") as? Bool ?? true
        pictures = folder.appending(path: "pictures")
        index = folder.appending(path: "videos.json")
        try? FileManager.default.createDirectory(at: pictures, withIntermediateDirectories: true)
        if let data = settings.data(forKey: "offlineAutoDeclined"),
           let old = try? JSONDecoder().decode([String: Date].self, from: data) { declined = old }
        candidates = settings.stringArray(forKey: "offlineAutoCandidates") ?? []
        onWiFi = { [weak self] in self?.wifiIsOn ?? false }
        read()
        #if DEBUG
        if TestSupport.autoWifiExchanged { return } // Tests give their own answer, and need no Wi‑Fi.
        #endif
        wifi.pathUpdateHandler = { [weak self] path in
            let on = path.status == .satisfied
            Task { @MainActor in
                guard let self else { return }
                let was = self.wifiIsOn
                self.wifiIsOn = on
                if on && !was { self.autoChanged() } // Wi‑Fi is back: go on with Auto-download.
            }
        }
        wifi.start(queue: .main)
    }

    private func read() {
        guard !isRead else { return }
        guard let data = try? Data(contentsOf: index) else {
            // There, but not readable right now (a phone just restarted and still locked): tried again later.
            isRead = !FileManager.default.fileExists(atPath: index.path(percentEncoded: false))
            return
        }
        isRead = true
        guard let saved = try? JSONDecoder().decode([Saved].self, from: data) else {
            // Never overwrite a list that can't be read; keep it aside.
            try? FileManager.default.moveItem(at: index, to: folder.appending(path: "videos-unreadable-\(Int(Date().timeIntervalSince1970)).json"))
            return
        }
        videos = saved.filter { FileManager.default.fileExists(atPath: folder.appending(path: $0.file).path(percentEncoded: false)) }
    }

    /// The history is lost, so Auto-download can't know any more what it wanted. What it saved stays, as if you had.
    func keepAll() {
        for place in videos.indices { videos[place].isAuto = nil }
        persist()
    }

    /// Downloads of your own that iOS stopped by closing the app begin again.
    func goOn() {
        guard let data = settings.data(forKey: "offlineWaiting"), let old = try? JSONDecoder().decode([Video].self, from: data) else { return }
        old.forEach { save($0) }
    }
    private func rememberWaiting() {
        settings.set(try? JSONEncoder().encode(saving.values.filter { !autoSaves.contains($0.id) }), forKey: "offlineWaiting")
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
    /// A video you download yourself says so when it can't be saved; Auto-download just passes it over.
    func save(_ video: Video) { start(video, auto: false) }

    private func start(_ video: Video, auto: Bool) {
        read()
        guard !isSaved(video.id), !isSaving(video.id) else { return }
        saving[video.id] = video
        if auto { autoSaves.insert(video.id) } else { rememberWaiting() }
        let pause = retryDelay
        let ticket = UUID()
        current[video.id] = ticket
        downloads[video.id] = ticket
        tasks[video.id] = Task {
            do {
                var info = try await askAudio(video.id)
                try Task.checkCancellation()
                if auto && info.size > Self.largestAuto { throw TooLarge() }
                var raw = Data()
                var lastError: Error?
                for attempt in 1...5 {
                    // Wi‑Fi went away meanwhile: it begins again when Wi‑Fi is back.
                    if auto && wifiOnly && !onWiFi() { throw CancellationError() }
                    info.wifiOnly = auto && wifiOnly
                    do { raw = try await fetch(info); lastError = nil; break }
                    catch {
                        lastError = error
                        guard !Task.isCancelled else { throw CancellationError() }
                        try? await Task.sleep(for: .seconds(pause))
                        if attempt < 5 { info = try await askAudio(video.id) }
                    }
                }
                if let lastError { throw lastError }
                try Task.checkCancellation()
                // A long video takes a moment to unpack; this happens off the main thread.
                let (data, seconds) = try await Task.detached(priority: .userInitiated) {
                    try info.isOpus ? WebmToOgg.convert(raw, title: info.title, artist: info.channel) : (raw, info.seconds)
                }.value
                try Task.checkCancellation()
                guard !isSaved(video.id) else { throw CancellationError() } // Saved in the meantime, by hand or otherwise.
                let file = "yt-\(video.id).\(info.isOpus ? "ogg" : "m4a")"
                try data.write(to: folder.appending(path: file), options: .atomic)
                let saved = Saved(id: video.id, title: info.title.isEmpty ? video.title : info.title,
                                  channel: info.channel.isEmpty ? video.channel : info.channel,
                                  file: file, seconds: seconds > 0 ? seconds : info.seconds,
                                  isAuto: auto ? true : nil)
                videos.insert(saved, at: 0)
                persist()
                failed[video.id] = nil
                // Its picture, for the list and the lock screen. Without it, a music note is shown.
                if let pictureURL = URL(string: "https://i.ytimg.com/vi/\(video.id)/hqdefault.jpg"),
                   let (image, _) = try? await YouTubeOffline.session.data(from: pictureURL) {
                    try? image.write(to: pictures.appending(path: Self.pictureName(for: file)), options: .atomic)
                }
                if auto { trim() } else { autoChanged() }
            } catch is CancellationError {
                // The user stopped it: say nothing. Auto-download remembers not to start it again.
            } catch {
                if Task.isCancelled {
                    // Stopped while it waited for an answer: say nothing either.
                } else if auto {
                    failed[video.id] = Date()
                    isFull = Self.isNoRoom(error)
                } else { problem = Self.words(error) }
            }
            // A video you stopped yourself is no longer being saved and says nothing.
            if current[video.id] == ticket {
                current[video.id] = nil
                autoSaves.remove(video.id)
                saving[video.id] = nil
                tasks[video.id] = nil
                if !auto { rememberWaiting() }
            }
        }
    }

    struct Refused: Error {}
    private struct TooLarge: Error {}
    private static func isNoRoom(_ error: Error) -> Bool { (error as? CocoaError)?.code == .fileWriteOutOfSpace }

    /// The whole sound in one request. Google's servers want the byte range written out in full, and a
    /// browser-like name; without those, they answer 403 with an empty body.
    nonisolated static func download(_ audio: YouTube.OfflineAudio) async throws -> Data {
        guard audio.size > 0 else { throw Refused() }
        var request = URLRequest(url: audio.url)
        request.timeoutInterval = 60
        request.allowsCellularAccess = !audio.wifiOnly
        request.setValue("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/146.0.0.0 Safari/537.36", forHTTPHeaderField: "User-Agent")
        request.setValue("bytes=0-\(audio.size - 1)", forHTTPHeaderField: "Range")
        let (data, answer) = try await session.data(for: request)
        let code = (answer as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 206 || code == 200, data.count == audio.size else { throw Refused() }
        return data
    }

    func cancel(_ id: String) {
        // A video Auto-download was saving, stopped by you, stays away until you watch it again.
        if autoSaves.contains(id) {
            decline(id)
            tasks[id]?.cancel()
            tasks[id] = nil
            saving[id] = nil
            autoSaves.remove(id)
            autoChanged() // A place just freed may be taken by the next newest one.
        } else {
            // A video you were saving yourself. Its picture, if it was already there, is not left behind.
            for end in ["ogg", "m4a"] {
                try? FileManager.default.removeItem(at: pictures.appending(path: Self.pictureName(for: "yt-\(id).\(end)")))
            }
            tasks[id]?.cancel()
            tasks[id] = nil
            saving[id] = nil
            rememberWaiting()
            if !isSaved(id) { autoChanged() } // The same video may be watched and wanted by Auto-download now.
        }
    }

    func remove(_ id: String) {
        guard let saved = videos.first(where: { $0.id == id }) else { return }
        if saved.isAuto == true { decline(id) }
        delete(saved)
        autoChanged()
    }

    private func delete(_ saved: Saved) {
        try? FileManager.default.removeItem(at: folder.appending(path: saved.file))
        try? FileManager.default.removeItem(at: pictures.appending(path: Self.pictureName(for: saved.file)))
        videos.removeAll { $0.id == saved.id }
        persist()
        isFull = false
        removed(Song(id: saved.file, title: saved.title, artist: saved.channel, length: saved.seconds, added: saved.added))
    }

    private func persist() { if isRead { try? JSONEncoder().encode(videos).write(to: index, options: .atomic) } }

    // MARK: Auto-download: watched videos kept by themselves

    private func decline(_ id: String) {
        declined[id] = Date()
        saveDeclined()
    }

    private func saveDeclined() {
        settings.set(try? JSONEncoder().encode(declined), forKey: "offlineAutoDeclined")
    }

    /// Called by the library when the place in a video changes. Nil means the history itself changed.
    func noted(_ watched: Library.Watched?) {
        if let watched {
            guard watched.keepsOffline, !watched.video.isLive else { return }
            // Watched while Auto-download is on: from now on it is one of the videos to keep.
            // What was watched before the feature was on is left alone.
            if autoLimit > 0 {
                candidates.removeAll { $0 == watched.video.id }
                candidates.insert(watched.video.id, at: 0)
                if candidates.count > 500 { candidates.removeLast(candidates.count - 500) }
                settings.set(candidates, forKey: "offlineAutoCandidates")
            }
            // Watched again: it may be kept again, even if you removed it or it couldn't be saved before.
            if declined[watched.video.id] != nil { declined[watched.video.id] = nil; saveDeclined() }
            failed[watched.video.id] = nil
        } else if knowsHistory(), !declined.isEmpty || !failed.isEmpty || !candidates.isEmpty {
            // A video taken out of the history is no longer remembered.
            let known = Set(history().map(\.id))
            let before = declined.count
            for id in declined.keys where !known.contains(id) { declined[id] = nil }
            if declined.count != before { saveDeclined() }
            for id in failed.keys where !known.contains(id) { failed[id] = nil }
            let kept = candidates.filter { known.contains($0) }
            if kept.count != candidates.count { candidates = kept; settings.set(candidates, forKey: "offlineAutoCandidates") }
        }
        autoChanged()
    }

    /// The videos Auto-download wants on the phone now, newest watched first: the videos watched while it was on,
    /// without the ones you saved yourself (those are yours and are never counted or removed) and without
    /// the ones you removed, so the next newest one takes their place. Older history is not included.
    private var target: [Video] {
        guard autoLimit > 0 else { return [] }
        // (Once watched long enough is enough: playing it again from the start doesn't take it away.)
        let byID = Dictionary(history().map { ($0.id, $0.video) }, uniquingKeysWith: { first, _ in first })
        let mine = Set(videos.filter { $0.isAuto != true }.map(\.id))
        let wanted = candidates.compactMap { byID[$0] }.filter { !mine.contains($0.id) && declined[$0.id] == nil }
        return Array(wanted.prefix(autoLimit))
    }

    /// Watched, saved, removed, or the settings changed: look again at what should be kept.
    func autoChanged() {
        guard autoLimit > 0 else { return }
        if autoRunning { autoAgain = true; return }
        autoRunning = true
        Task { [weak self] in
            var again = true
            while again {
                again = false
                // Let a burst of changes settle first: five seconds of playing notes the place many times.
                try? await Task.sleep(for: .milliseconds(300))
                guard let self, self.autoLimit > 0 else { break }
                self.autoAgain = false
                await self.autoWork()
                again = self.autoAgain && self.autoLimit > 0
            }
            self?.autoRunning = false
        }
    }

    /// One video at a time, newest first. Removes Auto-download's oldest when they are no longer wanted.
    /// Stops quietly on mobile data when only Wi‑Fi is allowed; Wi‑Fi coming back starts it again.
    private func autoWork() async {
        while autoLimit > 0 {
            read()
            guard isRead, knowsHistory(), !isFull else { return }
            if wifiOnly && !onWiFi() { return }
            let wanted = target
            let ids = Set(wanted.map(\.id))
            for (id, at) in failed where !ids.contains(id) || Date().timeIntervalSince(at) > retryAfter { failed[id] = nil }
            // Out of the newest ones, or out of the history: removed. Oldest first. Videos you saved stay.
            while let gone = videos.filter({ $0.isAuto == true && !ids.contains($0.id) && !isPlaying($0.file) }).min(by: { $0.added < $1.added }) {
                delete(gone)
            }
            guard let next = wanted.first(where: { !isSaved($0.id) && !isSaving($0.id) && failed[$0.id] == nil }) else {
                scheduleRetry(for: wanted)
                return
            }
            start(next, auto: true)
            let ticket = downloads[next.id] // The one just started. An older one that is still running is not waited for again.
            // Wait for this one before starting the next.
            while isSaving(next.id) && downloads[next.id] == ticket { try? await Task.sleep(for: .milliseconds(80)) }
        }
    }

    /// Something on the phone was not to blame for a failure (no internet, YouTube busy): try the left-out ones again later.
    private func scheduleRetry(for wanted: [Video]) {
        guard retryTask == nil, wanted.contains(where: { failed[$0.id] != nil }) else { return }
        let after = retryAfter
        retryTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(after))
            guard let self, !Task.isCancelled else { return }
            self.retryTask = nil
            self.retryFailed()
        }
    }

    /// The internet is back, or the wait is over: the videos left out get another go now.
    func retryFailed() {
        guard !failed.isEmpty else { return }
        failed.removeAll()
        autoChanged()
    }

    /// Keeps no more Auto-download videos than the chosen number: the oldest go first.
    private func trim() {
        guard autoLimit > 0 else { return } // Switched off meanwhile: what is kept stays.
        while videos.filter({ $0.isAuto == true }).count > autoLimit,
              let gone = videos.filter({ $0.isAuto == true && !isPlaying($0.file) }).min(by: { $0.added < $1.added }) {
            delete(gone)
        }
    }

    private static func words(_ error: Error) -> String {
        if let failure = error as? WebmToOgg.Failure { return failure.message }
        if let problem = error as? YouTube.Problem { return problem.errorDescription ?? "This video can't be saved offline." }
        if error is URLError { return plainWords(error) }
        if isNoRoom(error) { return "There is not enough room on this iPhone. Remove something and try again." }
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
