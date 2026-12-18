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

    override func setUp() async throws {
        page = FakePage()
        page.isReady = true
        library = Library(folder: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString))
        info = WatchInfo()
        info.related = Page(items: [
            .video(Video(id: "live", title: "Live", isLive: true)),
            .video(Video(id: "coming", title: "Starts tomorrow")),
            .video(video("s1")), .video(video("s2")),
        ])
        internet = true
        player = Player(library: library, page: page) { [unowned self] _ in
            guard await self.internet else { throw URLError(.notConnectedToInternet) }
            return await self.info
        }
        player.autoplay = true
    }

    private func video(_ id: String) -> Video { Video(id: id, title: id, channel: "c", length: "3:20") }
    private func settle(_ seconds: Double = 0.1) async { try? await Task.sleep(for: .seconds(seconds)) }
    private func start(_ id: String, at time: Double = 1, of length: Double = 200) async {
        player.play(video(id), open: false)
        page.plays(id, at: time, of: length)
        await settle()
    }

    func testChoosesOnlyVideosThatCanPlayNext() async {
        await start("a")
        XCTAssertEqual(player.upcoming.map(\.id), ["s1", "s2"])
        page.says(["moved": "s1", "skipped": false])
        XCTAssertEqual(player.video?.id, "s1")
        await settle()
        XCTAssertEqual(player.upcoming.map(\.id), ["s2"], "never back to what was just heard")
    }

    func testKeepsGoingWhenTheNextInfoNeverArrives() async {
        await start("a")
        internet = false
        page.says(["moved": "s1", "skipped": false])
        await settle()
        XCTAssertEqual(player.upcoming.map(\.id), ["s2"], "the suggestions from before are still there")
    }

    func testRefusedVideosLeaveHistoryButHalfWatchedOnesStay() async {
        await start("a", at: 100)
        page.says(["moved": "s1", "skipped": false])
        page.says(["moved": "s2", "skipped": true])
        XCTAssertEqual(library.watched.map(\.id), ["s2", "a"])
        XCTAssertGreaterThan(library.progress(of: "a"), 0.4)

