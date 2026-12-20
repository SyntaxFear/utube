import AVFoundation
import CryptoKit
import Observation
import UIKit
import UniformTypeIdentifiers

/// One of your own music files.
struct Song: Codable, Identifiable, Hashable {
    /// Where it is inside the app's folder.
    let id: String
    var title: String
    var artist = ""
    var album = ""
    var length = 0.0
    var added = Date()
    var size = 0
    var changed = Date.distantPast
}

/// Your own music on this phone. The files are in the app's folder in the Files app, so they can also
/// be put there or taken out by hand; the app looks again whenever it opens.
@MainActor @Observable
final class SongStore {
    enum Order: String, CaseIterable { case newest = "Recently added", title = "Title", artist = "Artist" }

    private(set) var songs: [Song] = []
    private(set) var hasLooked = false
    /// How many files are being added right now.
    private(set) var adding = 0
    var problem: String?
    var order: Order { didSet { UserDefaults.standard.set(order.rawValue, forKey: "songOrder"); sort() } }

    @ObservationIgnored let folder: URL
    @ObservationIgnored private let index: URL
    @ObservationIgnored private let pictures: URL
    @ObservationIgnored private var lastLook: Task<Void, Never>?
    nonisolated static let kinds: Set = ["mp3", "m4a", "m4b", "aac", "wav", "aif", "aiff", "flac", "caf"]

    init(folder: URL = .documentsDirectory, support: URL = .applicationSupportDirectory) {
        self.folder = folder.resolvingSymlinksInPath()
        index = support.appending(path: "songs.json")
        pictures = support.appending(path: "song-pictures")
        try? FileManager.default.createDirectory(at: pictures, withIntermediateDirectories: true)
        order = UserDefaults.standard.string(forKey: "songOrder").flatMap(Order.init) ?? .newest
        songs = (try? JSONDecoder().decode([Song].self, from: Data(contentsOf: index))) ?? []
        sort()
    }

    /// Remembered for the widget.
    var lastPlayed: Song? { UserDefaults.standard.string(forKey: "lastSong").flatMap { id in songs.first { $0.id == id } } }
    var size: Int { songs.reduce(0) { $0 + $1.size } }
    func file(of song: Song) -> URL { folder.appending(path: song.id) }
    func picture(of song: Song) -> URL { pictures.appending(path: Self.name(for: song.id)) }
    nonisolated private static func name(for id: String) -> String {
        SHA256.hash(data: Data(id.utf8)).prefix(12).map { String(format: "%02x", $0) }.joined() + ".jpg"
    }

    /// Finds new, changed and removed files. One look at a time.
    func look() async {
        lastLook = Task { [lastLook] in
            await lastLook?.value
            let (folder, pictures, known) = (folder, pictures, Dictionary(uniqueKeysWithValues: songs.map { ($0.id, $0) }))
            let found = await Task.detached { await Self.read(folder, known: known, pictures: pictures) }.value
            if Set(found) != Set(songs) { songs = found; sort(); save() }
            hasLooked = true
        }
        await lastLook?.value
    }

    nonisolated private static func read(_ folder: URL, known: [String: Song], pictures: URL) async -> [Song] {
        let facts: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey]
        let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: facts, options: [.skipsHiddenFiles])?.allObjects as? [URL] ?? []
        var found: [Song] = []
        for file in files where kinds.contains(file.pathExtension.lowercased()) {
            guard let values = try? file.resourceValues(forKeys: Set(facts)), values.isRegularFile == true else { continue }
            let id = String(file.resolvingSymlinksInPath().path(percentEncoded: false).dropFirst(folder.path(percentEncoded: false).count))
                .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            let (size, changed) = (values.fileSize ?? 0, values.contentModificationDate ?? .distantPast)
            if let old = known[id], old.size == size, abs(old.changed.timeIntervalSince(changed)) < 1 { found.append(old); continue }
            guard var song = await describe(file, id: id, picture: pictures.appending(path: name(for: id))) else { continue }
            (song.size, song.changed, song.added) = (size, changed, known[id]?.added ?? Date())
            found.append(song)
        }
        return found
    }

    /// Nil when it can't be played, for example a protected or half-copied file.
    nonisolated private static func describe(_ file: URL, id: String, picture: URL) async -> Song? {
        guard let sound = try? AVAudioFile(forReading: file), sound.length > 0 else { return nil }
        var song = Song(id: id, title: file.deletingPathExtension().lastPathComponent)
        song.length = Double(sound.length) / sound.processingFormat.sampleRate
        let facts = (try? await AVURLAsset(url: file).load(.commonMetadata)) ?? []
        for fact in facts {
            switch fact.commonKey {
            case .commonKeyTitle?: if let text = try? await fact.load(.stringValue), !text.isEmpty { song.title = text }
            case .commonKeyArtist?: song.artist = (try? await fact.load(.stringValue)) ?? ""
            case .commonKeyAlbumName?: song.album = (try? await fact.load(.stringValue)) ?? ""
            case .commonKeyArtwork?:
                if let data = try? await fact.load(.dataValue), let small = await UIImage(data: data)?.byPreparingThumbnail(ofSize: CGSize(width: 800, height: 800)) {
                    try? small.jpegData(compressionQuality: 0.85)?.write(to: picture, options: .atomic)
                }
            default: break
            }
        }
        return song
    }

    /// Copies files, or everything in a folder, into the app's own folder.
    func add(_ places: [URL]) async {
        adding += places.count
        let folder = folder
        let failed = await Task.detached { () -> [String] in
            places.flatMap { place -> [String] in
                let isOpen = place.startAccessingSecurityScopedResource()
                defer { if isOpen { place.stopAccessingSecurityScopedResource() } }
                var failed: [String] = []
                // Asking this way also brings files down from iCloud first.
                var problem: NSError?
                NSFileCoordinator().coordinate(readingItemAt: place, options: .withoutChanges, error: &problem) { place in
                    let isFolder = (try? place.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
                    let files = isFolder ? (FileManager.default.enumerator(at: place, includingPropertiesForKeys: nil)?.allObjects as? [URL] ?? [])
                        .filter { Self.kinds.contains($0.pathExtension.lowercased()) } : [place]
                    for file in files where !Self.copy(file, to: folder) { failed.append(file.lastPathComponent) }
                }
                return problem == nil ? failed : [place.lastPathComponent]
            }
        }.value
        let before = Set(songs.map(\.id))
        await look()
        adding -= places.count
        let unreadable = songs.count == before.count && failed.isEmpty && !places.isEmpty
        if !failed.isEmpty { problem = "Not added: " + failed.prefix(3).joined(separator: ", ") + (failed.count > 3 ? " and \(failed.count - 3) more." : ".") }
        else if unreadable { problem = "Nothing new was added. The files are already here, or they are protected and can't be played outside their own app." }
    }

    /// False when it could not be copied. A file that is already here, with the same size, counts as copied.
    nonisolated private static func copy(_ file: URL, to folder: URL) -> Bool {
        guard kinds.contains(file.pathExtension.lowercased()) else { return false }
        func size(_ url: URL) -> Int? { (try? FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false)))?[.size] as? Int }
        let (name, ext) = (file.deletingPathExtension().lastPathComponent, file.pathExtension)
        for number in 1...99 {
            let place = folder.appending(path: number == 1 ? "\(name).\(ext)" : "\(name) \(number).\(ext)")
            if let there = size(place) { if there == size(file) { return true } else { continue } }
            return (try? FileManager.default.copyItem(at: file, to: place)) != nil
        }
        return false
    }

    func delete(_ song: Song) {
        do {
            let file = file(of: song)
            if FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) { try FileManager.default.removeItem(at: file) }
            try? FileManager.default.removeItem(at: picture(of: song))
            songs.removeAll { $0.id == song.id }
            save()
        } catch { problem = "This song couldn't be deleted." }
    }

    private func sort() {
        func name(_ text: String) -> String { text.isEmpty ? "\u{10FFFF}" : text }
        songs.sort { a, b in
            switch order {
            case .newest: a.added != b.added ? a.added > b.added : a.title.localizedStandardCompare(b.title) == .orderedAscending
            case .title: a.title.localizedStandardCompare(b.title) == .orderedAscending
            case .artist: a.artist == b.artist ? a.title.localizedStandardCompare(b.title) == .orderedAscending
                : name(a.artist).localizedStandardCompare(name(b.artist)) == .orderedAscending
            }
        }
    }
    private func save() { try? JSONEncoder().encode(songs).write(to: index, options: .atomic) }
}
