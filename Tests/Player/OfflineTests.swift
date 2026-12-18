import AVFoundation
import XCTest
@testable import QuietTube2

/// Your own music. Everything is measured in numbers; nothing can be heard.
@MainActor final class OfflineTests: XCTestCase {
    private var folder: URL!
    private var support: URL!
    private var store: SongStore!

    override func setUp() async throws {
        let place = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        (folder, support) = (place.appending(path: "Music"), place.appending(path: "Support"))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        store = SongStore(folder: folder, support: support)
        store.order = .title
    }
