import AVFoundation
import XCTest
@testable import UTube

/// YouTube videos saved for offline listening. Everything is measured in numbers; nothing can be heard.
@MainActor final class OfflineYouTubeTests: XCTestCase {
    private var folder: URL!
    private var support: URL!

    override func setUp() async throws {
        let place = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        (folder, support) = (place.appending(path: "YouTube"), place.appending(path: "Support"))
    }
    override func tearDown() async throws { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }

