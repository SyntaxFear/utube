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
        /// Watched long enough to keep for offline listening: a minute and a fifth of the video, or to its end.
        var keepsOffline: Bool {
            guard length > 0, seconds > 0 else { return false }
            return progress >= 0.95 || (seconds >= 60 && progress >= 0.2)
        }
    }
    private struct Saved: Codable {
        var following: [Channel] = []
        var watched: [Watched] = []
        var searches: [String] = []
        var rules = Rules()

        init() {}
        // A part that is missing, because an older version saved the file, is simply empty.
        init(from decoder: Decoder) throws {
            let parts = try decoder.container(keyedBy: CodingKeys.self)
            following = try parts.decodeIfPresent([Channel].self, forKey: .following) ?? []
            watched = try parts.decodeIfPresent([Watched].self, forKey: .watched) ?? []
            searches = try parts.decodeIfPresent([String].self, forKey: .searches) ?? []
            rules = (try? parts.decodeIfPresent(Rules.self, forKey: .rules)) ?? Rules()
        }
    }

    private var saved: Saved
    /// Apart from the rest, so that lists are not drawn again each time a video notes its place.
    private(set) var rules = Rules()
    /// Called when other videos may be seen than before.
    @ObservationIgnored var hidesChanged: () -> Void = {}
    /// Called after the place in a video changes, for Auto-download.
    @ObservationIgnored var noted: (Watched?) -> Void = { _ in }
    private let file: URL
    private var canSave = true
    /// False while the file is there but can't be read, so what is remembered seems empty.
    var isRead: Bool { canSave }
    /// The file was damaged and set aside, so this began empty.
    private(set) var wasBroken = false

    init(folder: URL = .applicationSupportDirectory) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        file = folder.appending(path: "library.json")
        if let data = try? Data(contentsOf: file) {
            if let old = try? JSONDecoder().decode(Saved.self, from: data) {
                saved = old
                rules = old.rules
                return
            }
            // Never overwrite a file that can't be read; keep it aside.
            wasBroken = true
            try? FileManager.default.moveItem(at: file, to: folder.appending(path: "library-unreadable-\(Int(Date().timeIntervalSince1970)).json"))
        }
        // There, but not readable right now (a phone just restarted and still locked): leave it alone.
        canSave = !FileManager.default.fileExists(atPath: file.path())
        saved = Saved()
    }

    /// Tried again when the app is opened, because the phone is unlocked then.
    func readAgain() {
        guard !canSave, let data = try? Data(contentsOf: file), let old = try? JSONDecoder().decode(Saved.self, from: data) else { return }
        let new = saved
        saved = old
        // What was done meanwhile comes first.
        saved.following = new.following + old.following.filter { !new.following.contains($0) }
        saved.watched = Array((new.watched + old.watched.filter { one in !new.watched.contains { $0.id == one.id } }).prefix(500))
        saved.searches = Array((new.searches + old.searches.filter { !new.searches.contains($0) }).prefix(20))
        if rules == Rules() { rules = old.rules }
        canSave = true
        save()
        hidesChanged()
    }

    var following: [Channel] { saved.following }
    var watched: [Watched] { saved.watched }
    var searches: [String] { saved.searches }

    /// Your subscriptions, and the channels followed on this phone only.
    func following(with subscriptions: [Channel]) -> [Channel] { subscriptions + saved.following.filter { !subscriptions.contains($0) } }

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
        noted(nil)
    }

    func note(_ id: String, seconds: Double, length: Double) {
        guard let index = saved.watched.firstIndex(where: { $0.id == id }), length > 0 else { return }
        saved.watched[index].seconds = seconds
        saved.watched[index].length = length
        save()
        noted(saved.watched[index])
    }

    /// Takes a video out that never played. One that did keeps its place in history.
    func forgetUnplayed(_ id: String) { if progress(of: id) == 0 { forget(id) } }
    func forget(_ id: String) { saved.watched.removeAll { $0.id == id }; save(); noted(nil) }
    func forgetAllWatched() { saved.watched = []; save(); noted(nil) }

    func rememberSearch(_ words: String) {
        saved.searches.removeAll { $0.caseInsensitiveCompare(words) == .orderedSame }
        saved.searches.insert(words, at: 0)
        saved.searches = Array(saved.searches.prefix(20))
        save()
    }

    func forgetSearch(_ words: String) { saved.searches.removeAll { $0 == words }; save() }

    /// Every rule is changed here, so it is also saved, and what plays next follows it.
    func change(_ edit: (inout Rules) -> Void) {
        var new = rules
        edit(&new)
        guard new != rules else { return }
        let old = rules
        rules = new
        save()
        if !new.hidesTheSame(as: old) { hidesChanged() }
    }

    private func save() {
        guard canSave else { return }
        var saved = saved
        saved.rules = rules
        do { try JSONEncoder().encode(saved).write(to: file, options: .atomic) } catch {
            NSLog("UTube: could not save: \(error)")
        }
    }
}
