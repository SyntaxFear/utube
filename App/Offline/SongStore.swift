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

    var size: Int { songs.reduce(0) { $0 + $1.size } }
    func file(of song: Song) -> URL { folder.appending(path: song.id) }
    func picture(of song: Song) -> URL { pictures.appending(path: Self.name(for: song.id)) }
    nonisolated private static func name(for id: String) -> String {
        SHA256.hash(data: Data(id.utf8)).prefix(12).map { String(format: "%02x", $0) }.joined() + ".jpg"
    }

