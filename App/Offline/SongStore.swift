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

