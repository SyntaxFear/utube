import WebKit
import XCTest
@testable import QuietTube2

/// Stands in for YouTube's page: notes what the app asks for, and the tests say what the page answers.
@MainActor private final class FakePage: PlayerPage {
    var asked: [String] = []
    var opened: [String] = []
    override func run(_ code: String) { asked.append(code) }
    override func open(_ id: String) { opened.append(id); isReady = false; hasFailed = false }
    override func warmUp(with id: String) {}
    override func tellPage(_ code: String) {}

    func says(_ message: [String: Any]) { received(message) }
    func plays(_ id: String, at time: Double, of length: Double = 200, paused: Bool = false, waiting: Bool = false) {
        says(["state": ["id": id, "time": time, "length": length, "buffered": time, "paused": paused, "waiting": waiting, "wide": 16.0, "high": 9.0]])
    }
    var lastNeighbours: String { asked.last { $0.contains("around") } ?? "" }
    var lastLoad: String { asked.last { $0.contains("load(") } ?? "" }
}

@MainActor final class PlayerTests: XCTestCase {
    private var page: FakePage!
    private var library: Library!
    private var player: Player!
    private var info = WatchInfo()
    private var internet = true

