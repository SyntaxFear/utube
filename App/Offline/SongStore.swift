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

