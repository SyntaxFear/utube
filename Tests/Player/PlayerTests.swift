import WebKit
import XCTest
@testable import UTube

/// Stands in for YouTube's page: notes what the app asks for, and the tests say what the page answers.
@MainActor private final class FakePage: PlayerPage {
    var asked: [String] = []
    var opened: [String] = []
    override func run(_ code: String) { asked.append(code) }
    override func open(_ id: String) { opened.append(id); isReady = false; hasFailed = false }
    override func warmUp(with id: String) {}
    var qualities: [String] = [], captions: [String] = []
    override func options() async -> Any? { ["qualities": qualities, "captions": ["list": captions.map { ["code": $0, "name": $0] }, "current": ""]] }
    override func tellPage(_ code: String) {}
    override func stayAwake() {}
    override func wakeUp(then run: @escaping () -> Void) { run() }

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
    private var sponsors: [Sponsors.Part] = []
    private var sponsorQuestions = 0
    private func countSponsors() { sponsorQuestions += 1 }
    private var labels: Labels!
    private actor Labels {
        private var slow = false
        func isSlow(_ on: Bool) { slow = on }
        func answer(_ id: String) async -> Bool {
            while slow { try? await Task.sleep(for: .milliseconds(20)) }
            return id.hasPrefix("ai")
        }
    }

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
        labels = Labels()
        let answers = labels!
        player = Player(library: library, page: page, sieve: Sieve(library: library, labels: AILabels(folder: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)) { await answers.answer($0) })) { [unowned self] _ in
            guard await self.internet else { throw URLError(.notConnectedToInternet) }
            return await self.info
        } askSponsors: { [unowned self] _ in await self.countSponsors(); return await self.sponsors }
        player.autoplay = true
        library.hidesChanged = { [unowned self] in player.hidesChanged() }
        player.skips = [.sponsor]
    }

    private func video(_ id: String) -> Video { Video(id: id, title: id, channel: "c", length: "3:20") }

    func testSponsorsAreSentShownAndCanBeUndone() async {
        sponsors = [Sponsors.Part(from: 10, until: 40, length: 200)]
        player.skips = [.sponsor]
        player.play(video("a"))
        await settle()
        XCTAssertTrue(page.asked.contains { $0.contains(#"sponsors("a", [{from:10.0,until:40.0,length:200.0}])"#) })
        page.says(["sponsor": 10.0, "until": 40.0])
        XCTAssertEqual(player.skippedPart?.from, 10)
        player.playSkippedPart()
        XCTAssertTrue(page.asked.last?.contains("seek(10") ?? false)
        XCTAssertNil(player.skippedPart)
        player.skips = []
        XCTAssertTrue(page.asked.last?.contains(#"sponsors("a", [])"#) ?? false, "switched off at once")
        player.skips = [.sponsor]
    }

    // MARK: Paused stays paused

    private func says(_ id: String, held: Bool) {
        page.says(["state": ["id": id, "time": 0.0, "length": 200.0, "buffered": 0.0, "paused": true, "held": held, "waiting": false, "wide": 16.0, "high": 9.0]])
    }
    func testAPauseJustBeforeTheNextOneArrivesIsKept() async {
        await start("a")
        player.next()
        player.pause()
        page.says(["moved": "s1", "from": "a", "skipped": false])
        XCTAssertFalse(player.isPaused)
        says("s1", held: true)
        XCTAssertTrue(player.isPaused)
        page.says(["failed": "s1", "reason": "Gone"])
        XCTAssertEqual(player.video?.id, "s1", "a refusal starts nothing else then")
    }
    func testLoadingIsNotHeard() async {
        player.play(video("a"), open: false)
        says("a", held: false)
        XCTAssertTrue(player.isWaiting)
        XCTAssertFalse(player.isHeard)
        page.plays("a", at: 1)
        XCTAssertTrue(player.isHeard)
        page.plays("a", at: 2, waiting: true)
        XCTAssertFalse(player.isHeard)
    }
    func testLateNewsOfAnotherVideoIsIgnored() async {
        await start("a")
        player.play(video("x"), open: false)
        page.says(["moved": "s1", "from": "a", "skipped": false])
        XCTAssertEqual(player.video?.id, "x")
        page.says(["ended": true, "id": "a"])
        XCTAssertFalse(player.isFinished)
        player.close()
        page.says(["moved": "s1", "from": "x", "skipped": false])
        XCTAssertNil(player.video, "closed stays closed")
    }
    func testAPageThatStartsOverGetsItsVideoAgain() async {
        await start("a", at: 70)
        page.says(["ready": true, "again": true])
        XCTAssertTrue(page.lastLoad.contains("load(\"a\", 70"))
        XCTAssertFalse(player.isHeard)
    }

    // MARK: Your rules

    private let one = Channel(id: "UC1", name: "One"), two = Channel(id: "UC2", name: "Two")
    private func video(_ id: String, by channel: Channel, title: String? = nil) -> Video { Video(id: id, title: title ?? id, channel: channel.name, channelID: channel.id, length: "3:20") }
    private func offer(_ videos: [Video], mix: [Video] = []) { info.related = Page(items: videos.map(FeedItem.video)); info.mix = mix }
    private func begins(_ video: Video) async { player.play(video, open: false); page.plays(video.id, at: 1); await settle() }

    func testWhatIsBlockedNeverPlaysByItself() async { // B4
        offer([video("a", by: one), video("b", by: two), video("c", by: two, title: "Best pranks")], mix: [video("m", by: one)])
        await begins(video("now", by: one))
        XCTAssertEqual(player.upcoming.map(\.id), ["m", "a", "b", "c"])
        library.change { $0.block(one); $0.block(words: "pranks") }
        XCTAssertEqual(player.upcoming.map(\.id), ["b"])
        XCTAssertTrue(page.lastNeighbours.contains("{id:\"b\"") && !page.lastNeighbours.contains("{id:\"m\""), "the page moves on by itself on a locked phone, so it has to know")
        XCTAssertEqual(player.similar, [])
        XCTAssertEqual(player.video?.id, "now")
        XCTAssertFalse(player.isPaused, "what plays now plays on")
        library.change { $0.unblock(one) }
        XCTAssertEqual(player.upcoming.map(\.id), ["m", "a", "b"])
    }
    func testWhatYouQueuedStays() async { // B6
        offer([])
        await begins(video("now", by: two))
        player.playNext(video("mine", by: one))
        library.change { $0.block(one) }
        XCTAssertEqual(player.upcoming.map(\.id), ["mine"])
    }
    func testAIVideosDoNotPlayByThemselves() async { // A8
        offer([video("ai1", by: one), video("b", by: one)], mix: [video("ai2", by: one)])
        library.change { $0.hidesAI = true }
        await begins(video("now", by: one))
        await settle()
        XCTAssertEqual(player.upcoming.map(\.id), ["b"])
        library.change { $0.hidesAI = false }
        XCTAssertEqual(player.upcoming.map(\.id), ["ai2", "ai1", "b"])
    }
    func testSwitchingOnWhileItPlays() async { // A1, A8
        offer([video("ai1", by: one), video("b", by: one)])
        await begins(video("now", by: one))
        XCTAssertEqual(player.upcoming.map(\.id), ["ai1", "b"])
        library.change { $0.hidesAI = true }
        await settle()
        XCTAssertEqual(player.upcoming.map(\.id), ["b"])
    }

    private func speeds() -> [String] { page.asked.filter { $0.contains("speed(") } }
    func testSettingsOfAChannel() async { // K1, K2, K3, K4, K7
        offer([])
        await begins(video("a", by: one))
        player.setSpeed(1.5)
        player.keepSettings(true)
        XCTAssertTrue(player.keepsSettings)
        XCTAssertEqual(library.rules.kept(for: "UC1")?.speed, 1.5)
        await begins(video("b", by: two))
        XCTAssertEqual(player.options.speed, 1, "your usual speed, as it was before that video")
        XCTAssertEqual(speeds().last, "quietPlayer.speed(1.0)")
        XCTAssertFalse(player.keepsSettings)
        await begins(video("c", by: one))
        XCTAssertEqual(player.options.speed, 1.5)
        XCTAssertEqual(speeds().last, "quietPlayer.speed(1.5)")
        player.setSpeed(2)
        XCTAssertEqual(library.rules.kept(for: "UC1")?.speed, 2, "belongs to this channel")
        await begins(video("d", by: two))
        XCTAssertEqual(player.options.speed, 1)
        player.setSpeed(1.25)
        await begins(video("e", by: one))
        XCTAssertEqual(player.options.speed, 2)
        player.keepSettings(false)
        XCTAssertEqual(player.options.speed, 2, "this video stays as it is")
        await begins(video("f", by: one))
        XCTAssertEqual(player.options.speed, 1.25, "forgotten")
    }
    func testCaptionsAndQualityGoBackForTheNextChannel() async { // K1, K3
        offer([])
        await begins(video("a", by: one))
        player.setCaption("en"); player.setQuality("hd1080")
        player.keepSettings(true)
        XCTAssertEqual(library.rules.kept(for: "UC1"), KeptSettings(channel: one, caption: "en", quality: "hd1080"))
        page.asked = []
        await begins(video("b", by: two))
        XCTAssertTrue(page.asked.contains(#"quietPlayer.quality("auto")"#))
        page.asked = []
        await begins(video("c", by: two))
        XCTAssertFalse(page.asked.contains { $0.contains("quality") || $0.contains("captions(") }, "only once")
    }
    func testYourUsualPictureComesBackToo() async { // K3
        offer([])
        await begins(video("a", by: two))
        player.setQuality("hd1080")
        await begins(video("b", by: one))
        player.setQuality("large"); player.setSpeed(1.5)
        player.keepSettings(true)
        page.asked = []
        page.qualities = ["hd1080", "hd720", "large"]
        await begins(video("c", by: two))
        XCTAssertTrue(page.asked.contains(#"quietPlayer.quality("hd1080")"#))
        XCTAssertEqual(player.options.speed, 1)
        page.asked = []
        await begins(video("d", by: one))
        XCTAssertTrue(page.asked.contains(#"quietPlayer.quality("large")"#))
    }
    func testKeptByMistake() async { // K7
        offer([])
        await begins(video("a", by: one))
        player.setSpeed(1.5)
        player.keepSettings(true); player.keepSettings(false)
        await begins(video("b", by: two))
        XCTAssertEqual(player.options.speed, 1.5, "as if it was never kept")
    }
    func testAPageThatIsLoadedAgainChangesNothing() async { // K7
        offer([])
        library.change { $0.keep(KeptSettings(channel: one, speed: 1.5)) }
        await begins(video("a", by: one))
        player.keepSettings(false)
        page.says(["crashed": true])
        page.isReady = true
        page.plays("a", at: 2); await settle()
        XCTAssertEqual(speeds().last, "quietPlayer.speed(1.5)")
        XCTAssertEqual(player.options.speed, 1.5)
    }
    func testAPageThatIsLoadedAgainBeforeItStarted() async { // K2
        offer([])
        library.change { $0.keep(KeptSettings(channel: one, speed: 1.5, quality: "large")) }
        page.qualities = ["hd720", "large"]
        player.play(video("a", by: one), open: false)
        page.says(["crashed": true]); page.isReady = true
        page.plays("a", at: 1); await settle()
        XCTAssertEqual(speeds().last, "quietPlayer.speed(1.5)")
        XCTAssertTrue(page.asked.contains(#"quietPlayer.quality("large")"#))
    }
    func testChangedBeforeTheChannelIsKnown() async { // K8, K4
        library.change { $0.keep(KeptSettings(channel: one, speed: 1.5)) }
        offer([]); info.channel = one
        player.play(Video(id: "a", title: "From a link"), open: false)
        page.plays("a", at: 1)
        player.setSpeed(2)
        await settle()
        XCTAssertEqual(player.options.speed, 2)
        XCTAssertEqual(library.rules.kept(for: "UC1")?.speed, 2, "meant for this channel")
        info.channel = nil
        await begins(video("b", by: two))
        XCTAssertEqual(player.options.speed, 1)
    }
    func testTheLockedPhoneKnowsTheSpeedOfTheNextOne() async { // K2, K3
        library.change { $0.keep(KeptSettings(channel: one, speed: 1.5)) }
        offer([video("b", by: two), video("c", by: one)])
        await begins(video("a", by: one))
        XCTAssertTrue(page.lastNeighbours.contains(#"{id:"b",start:0.0,speed:1.0},{id:"c",start:0.0,speed:1.5}"#), page.lastNeighbours)
    }
    func testWhatAVideoLacksStaysKept() async { // K5, K6
        offer([])
        library.change { $0.keep(KeptSettings(channel: one, caption: "ka", quality: "hd1080")) }
        (page.qualities, page.captions) = (["hd720", "large"], ["en"])
        await begins(video("a", by: one))
        XCTAssertEqual(player.options.caption, "")
        XCTAssertEqual(player.options.quality, "hd720")
        page.captions = ["en", "ka"]
        await begins(video("a2", by: one))
        XCTAssertEqual(player.options.caption, "ka")
        player.setSpeed(1.5)
        XCTAssertEqual(library.rules.kept(for: "UC1"), KeptSettings(channel: one, speed: 1.5, caption: "ka", quality: "hd1080"))
    }
    func testTheChannelIsKnownLater() async { // K8
        library.change { $0.keep(KeptSettings(channel: one, speed: 1.75)) }
        offer([])
        info.channel = one
        player.play(Video(id: "a", title: "From a link"), open: false)
        page.plays("a", at: 1)
        XCTAssertEqual(player.options.speed, 1)
        await settle()
        XCTAssertEqual(player.options.speed, 1.75)
        XCTAssertEqual(speeds().last, "quietPlayer.speed(1.75)")
    }
    func testHoldingForDoubleSpeedIsNotKept() async { // K9
        offer([])
        library.change { $0.keep(KeptSettings(channel: one, speed: 1.5)) }
        await begins(video("a", by: one))
        player.hurry(true)
        XCTAssertEqual(speeds().last, "quietPlayer.speed(2.0)")
        player.hurry(false)
        XCTAssertEqual(speeds().last, "quietPlayer.speed(1.5)")
        XCTAssertEqual(library.rules.kept(for: "UC1")?.speed, 1.5)
    }

    func testSkippingMoreParts() async { // S1, S4, S5, S7, S8
        offer([video("next", by: two)])
        player.skips = [.sponsor, .intro]
        sponsors = [.init(from: 0, until: 12, length: 200, kind: .intro), .init(from: 150, until: 200, length: 200, kind: .ending)]
        await begins(video("a", by: one))
        XCTAssertTrue(page.asked.contains(#"quietPlayer.sponsors("a", [{from:0.0,until:12.0,length:200.0}])"#), "only what you want")
        page.says(["sponsor": 0.0, "until": 12.0, "at": 3.5])
        XCTAssertEqual(player.skippedPart?.kind.skipped, "Intro skipped")
        player.playSkippedPart()
        XCTAssertEqual(page.asked.last, "quietPlayer.seek(3.5)", "where you were")
        player.skips = [.ending]
        XCTAssertEqual(page.asked.last, #"quietPlayer.sponsors("a", [{from:150.0,until:200.0,length:200.0}])"#, "at once, and nobody is asked again")
        XCTAssertEqual(sponsorQuestions, 1)
        page.says(["sponsor": 150.0, "until": 200.0, "at": 150.1])
        XCTAssertEqual(player.skippedPart?.kind.skipped, "Ending skipped")
        page.says(["moved": "next"])
        XCTAssertEqual(player.video?.id, "next")
        XCTAssertNil(player.skippedPart, "Undo would jump in the wrong video")
    }
    func testNothingToSkipAsksNobody() async { // S6
        player.skips = []
        await begins(video("a", by: one))
        XCTAssertEqual(sponsorQuestions, 0)
        player.skips = [.intro]
        await settle()
        XCTAssertEqual(sponsorQuestions, 1, "now it is needed")
    }
    func testUndoAfterTheLastVideo() async { // S4
        offer([])
        sponsors = [.init(from: 150, until: 200, length: 200)]
        await begins(video("a", by: one))
        page.says(["sponsor": 150.0, "until": 200.0, "at": 150.0]); page.says(["ended": true])
        XCTAssertTrue(player.isFinished)
        player.playSkippedPart()
        XCTAssertFalse(player.isPaused)
        XCTAssertTrue(page.asked.contains("quietPlayer.resume()"))
    }

    func testWhatPlayedByItselfDoesNotComeBack() async { // B4
        offer([video("rick1", by: one), video("b", by: two)])
        await begins(video("now", by: two))
        page.says(["moved": "rick1"]); await settle()
        library.change { $0.block(one) }
        page.says(["moved": "now", "back": true]); await settle()
        XCTAssertEqual(player.video?.id, "now")
        XCTAssertEqual(player.upcoming.map(\.id), ["b"])
    }
    func testGoingBackAndThenBlocking() async { // B4
        offer([video("rick1", by: one), video("b", by: two)])
        await begins(video("now", by: two))
        page.says(["moved": "rick1"]); await settle()
        page.says(["moved": "now", "back": true]); await settle()
        XCTAssertEqual(player.upcoming.first?.id, "rick1")
        library.change { $0.block(one) }
        XCTAssertEqual(player.upcoming.map(\.id), ["b"])
    }
    func testAPlaylistStaysCompleteAlsoWithWhatOncePlayedByItself() async { // B6
        offer([video("x", by: one)])
        await begins(video("now", by: two))
        page.says(["moved": "x"]); await settle()
        player.play(video("p1", by: two), queue: [video("x", by: one), video("p2", by: two)], from: UUID(), open: false)
        library.change { $0.block(one) }
        XCTAssertEqual(player.queue.map(\.id), ["x", "p2"])
    }
    func testBackAndForthAndThenBlocking() async { // B4
        offer([video("rick1", by: one), video("b", by: two)])
        await begins(video("now", by: two))
        for _ in 0..<2 {
            page.says(["moved": "rick1"]); await settle()
            page.says(["moved": "now", "back": true]); await settle()
        }
        library.change { $0.block(one) }
        XCTAssertEqual(player.upcoming.map(\.id), ["b"])
    }
    func testAnAIVideoYouWentBackFromIsLookedAtToo() async { // A8
        offer([video("ai1", by: one), video("b", by: two)])
        await begins(video("now", by: two))
        page.says(["moved": "ai1"]); await settle()
        page.says(["moved": "now", "back": true]); await settle()
        XCTAssertEqual(player.upcoming.first?.id, "ai1")
        library.change { $0.hidesAI = true }
        await settle(0.3)
        XCTAssertEqual(player.upcoming.map(\.id), ["b"])
    }
    func testKeepsWhatYouChoseNotWhatThisVideoHas() async { // K5, K6
        offer([])
        (page.qualities, page.captions) = (["hd1080", "hd720"], ["ka", "en"])
        await begins(video("a", by: two))
        player.setQuality("hd1080"); player.setCaption("ka")
        (page.qualities, page.captions) = (["hd720"], ["en"])
        await begins(video("b", by: one))
        XCTAssertEqual(player.options.quality, "hd720")
        player.keepSettings(true)
        XCTAssertEqual(library.rules.kept(for: "UC1"), KeptSettings(channel: one, caption: "ka", quality: "hd1080"))
    }
    func testCaptionsOfOneChannelAreSwitchedOffForTheNext() async { // K3
        offer([])
        page.captions = ["en"]
        library.change { $0.keep(KeptSettings(channel: one, caption: "en")) }
        await begins(video("a", by: one))
        XCTAssertEqual(player.options.caption, "en")
        page.asked = []
        await begins(video("b", by: two))
        XCTAssertTrue(page.asked.contains(#"quietPlayer.captions("")"#), "also if the page says that there are none yet")
    }
    func testDraggedToTheEndOnTheLockScreen() async {
        offer([video("b", by: two)])
        await begins(video("a", by: one))
        page.plays("a", at: 100, of: 600); await settle()
        page.says(["moved": "b", "over": true])
        XCTAssertEqual(library.progress(of: "a"), 1)
    }
    func testUndoAfterTheSleepTimerStillEndsThere() async { // S4
        offer([video("b", by: two)])
        sponsors = [.init(from: 150, until: 200, length: 200)]
        await begins(video("a", by: one))
        page.says(["sponsor": 150.0, "until": 200.0, "at": 150.0]); page.says(["ended": true, "slept": true])
        player.playSkippedPart()
        XCTAssertTrue(page.asked.contains("quietPlayer.sleep(null, true)"))
    }
    func testAllNewSuggestionsBlockedUsesTheOnesFromBefore() async { // the music never stops
        offer([video("x1", by: two), video("x2", by: two), video("x3", by: two)])
        await begins(video("now", by: two))
        offer([video("r1", by: one), video("r2", by: one)])
        library.change { $0.block(one) }
        page.says(["moved": "x1"]); await settle()
        XCTAssertEqual(player.upcoming.map(\.id), ["x2", "x3"])
    }
    func testUnlookedSuggestionsWait() async { // A8
        library.change { $0.hidesAI = true }
        offer([video("x1", by: two), video("x2", by: two)])
        await begins(video("now", by: two))
        await labels.isSlow(true)
        offer([video("ai1", by: one), video("b", by: one)], mix: [video("ai2", by: one)])
        page.says(["moved": "x1"]); await settle()
        XCTAssertEqual(player.upcoming.map(\.id), ["x2"], "the ones from before, until the new ones are known")
        XCTAssertEqual(player.similar, [])
        await labels.isSlow(false)
        await settle(0.4)
        XCTAssertEqual(player.upcoming.map(\.id), ["b"])
    }

    func testTheSleepTimerReachesThePageAndNothingFollows() async {
        var slept = 0
        player.slept = { slept += 1 }
        player.play(video("a"))
        await settle()
        player.sleep(at: nil, atEnd: true)
        XCTAssertEqual(page.asked.last, "quietPlayer.sleep(null, true)")
        page.plays("a", at: 199)
        page.says(["ended": true, "slept": true])
        XCTAssertEqual(slept, 1)
        XCTAssertTrue(player.isPaused)
        XCTAssertEqual(player.video?.id, "a")
    }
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

        page.plays("s2", at: 90)
        page.isReady = false
        page.says(["offline": "gone"])
        player.playNext(video("x"))
        player.next()
        XCTAssertTrue(library.watched.contains { $0.id == "s2" }, "an internet problem must not delete anything")
    }

    func testComesBackByItselfAfterTheInternetDrops() async {
        await start("a", at: 80)
        page.isReady = false
        page.says(["crashed": true])
        XCTAssertEqual(page.opened, ["a"])
        page.says(["offline": "gone"])
        XCTAssertEqual(player.problem?.isOffline, true)
        await settle(3.4)
        XCTAssertEqual(page.opened, ["a", "a"], "tried again without anyone pressing a button")
        XCTAssertTrue(page.lastLoad.contains("80"), page.lastLoad)
        page.plays("a", at: 80.5)
        XCTAssertNil(player.problem)
        XCTAssertTrue(player.hasStarted)
    }

    func testStaysQuietWhenPausedDuringTheDrop() async {
        await start("a", at: 80)
        page.isReady = false
        page.says(["crashed": true])
        page.says(["offline": "gone"])
        player.pause()
        await settle(3.4)
        XCTAssertEqual(page.opened.count, 1)
        XCTAssertNil(player.problem)
        player.togglePlay()
        XCTAssertEqual(page.opened.count, 2)
        XCTAssertTrue(page.lastLoad.contains("80"))
    }

    func testPlayWorksAfterThePageWasUnloadedInALongPause() async {
        await start("a", at: 50)
        player.pause()
        page.isReady = false
        page.says(["crashed": true])
        XCTAssertEqual(page.opened, [], "no work while paused")
        player.togglePlay()
        XCTAssertEqual(page.opened, ["a"])
        XCTAssertTrue(page.lastLoad.contains("50"))
    }

    func testAutoplayOffStopsUnlessThereIsAList() async {
        player.autoplay = false
        await start("a")
        XCTAssertTrue(page.lastNeighbours.hasSuffix("false)"))
        XCTAssertTrue(player.hasNext, "the Next button still works")
        page.says(["moved": "s1", "skipped": false])
        page.says(["moved": "a", "back": true])
        await settle()
        XCTAssertTrue(page.lastNeighbours.hasSuffix("false)"), "going back does not make a list")
        player.play(video("p1"), queue: [video("p2")], from: UUID(), open: false)
        XCTAssertTrue(page.lastNeighbours.hasSuffix("true)"))
    }

    func testShuffleKeepsYourOwnChoicesFirstAndLosesNothing() async {
        let list = UUID()
        player.play(video("p0"), queue: (1...5).map { video("p\($0)") }, from: list, open: false)
        player.playNext(video("mine"))
        player.extendQueue(with: (6...40).map { video("p\($0)") }, from: list, shuffled: true)
        XCTAssertEqual(player.queue.first?.id, "mine")
        XCTAssertEqual(Set(player.queue.map(\.id)), Set((1...40).map { "p\($0)" } + ["mine"]))
        player.extendQueue(with: [video("old")], from: UUID(), shuffled: false)
        XCTAssertFalse(player.queue.contains { $0.id == "old" }, "a playlist that is no longer playing adds nothing")
    }

    func testPlayNextStaysInLineWhenAnotherVideoIsOpened() async {
        await start("a")
        player.playNext(video("mine"))
        player.play(video("b"), open: false)
        XCTAssertEqual(player.queue.map(\.id), ["mine"])
    }

    func testLongVideosGoOnWhereTheyWereAndSongsStartAgain() async {
        await start("podcast", at: 2400, of: 6000)
        await start("song", at: 100, of: 200)
        XCTAssertTrue(page.lastNeighbours.contains("{id:\"podcast\",start:2400"), page.lastNeighbours)
        player.play(video("b"), open: false)
        XCTAssertTrue(page.lastNeighbours.contains("{id:\"song\",start:0"), page.lastNeighbours)
        player.play(video("podcast"), open: false)
        XCTAssertTrue(page.lastLoad.contains("2400"), page.lastLoad)
    }

    func testPreviousInAPlaylistGoesToTheSongAbove() async {
        player.play(video("p5"), before: (1...4).map { video("p\($0)") }, queue: [video("p6")], from: UUID(), open: false)
        XCTAssertTrue(page.lastNeighbours.contains("{id:\"p4\""), page.lastNeighbours)
        page.says(["moved": "p4", "back": true])
        XCTAssertEqual(player.video?.id, "p4")
        XCTAssertEqual(player.queue.map(\.id), ["p5", "p6"])
    }

    func testSongsHeardBeforeAreNotMissingFromAPlaylist() async {
        await start("p30")
        let list = UUID()
        player.play(video("p1"), queue: [video("p2")], from: list, open: false)
        player.extendQueue(with: [video("p2"), video("p30"), video("p31")], from: list, shuffled: false)
        XCTAssertEqual(player.queue.map(\.id), ["p2", "p30", "p31"])
    }

    func testSavedPlaceSurvivesASlowStart() async {
        await start("podcast", at: 2400, of: 6000)
        await start("b")
        page.says(["moved": "podcast", "back": true])
        XCTAssertEqual(player.time, 2400)
        page.isReady = false
        page.says(["crashed": true])
        XCTAssertTrue(page.lastLoad.contains("2400"), page.lastLoad)
    }

    func testReloadsWhenPlayIsIgnored() async {
        await start("a", at: 50)
        player.pause()
        player.togglePlay()
        await settle(6.4)
        XCTAssertEqual(page.opened, ["a"])
        XCTAssertTrue(page.lastLoad.contains("50"))
    }

    func testPauseOnTheLockScreenBeforeTheStartIsKept() async {
        await start("a")
        page.says(["moved": "s1", "skipped": false])
        page.says(["pressed": "pause"])
        XCTAssertTrue(player.isPaused)
        page.plays("s1", at: 0, paused: true)
        XCTAssertTrue(player.isPaused)
        page.says(["pressed": "play"])
        XCTAssertFalse(player.isPaused)
    }

    func testGoingBackNeverShortensTheQueue() async {
        await start("p3")
        player.play(video("p9"), queue: ["p1", "p2", "p3", "p4"].map(video), from: UUID(), open: false)
        page.says(["moved": "p3", "back": true])
        XCTAssertEqual(player.video?.id, "p3")
        XCTAssertEqual(player.queue.map(\.id), ["p9", "p1", "p2", "p3", "p4"])
    }

    func testAppFollowsThePageWhenTheListChangedAMomentBefore() async {
        internet = false
        player.play(video("a"), queue: [video("old")], open: false)
        page.plays("a", at: 1)
        player.removeFromQueue("old")
        page.says(["moved": "old", "skipped": false])
        XCTAssertEqual(player.video?.id, "old")
        page.says(["moved": "nobody knows this one", "skipped": false])
        XCTAssertEqual(player.video?.id, "nobody knows this one", "the app follows, and never stops the sound")
    }

    func testRefusedVideoYouTappedIsNotInHistory() async {
        player.play(video("private"), open: false)
        page.says(["failed": "private", "reason": "This video is private"])
        XCTAssertEqual(player.problem?.isRefused, true)
        XCTAssertTrue(library.watched.isEmpty)
    }

    func testVideosFromLinksGetTheirTitle() async {
        info.title = "Real title"
        info.channel = Channel(id: "UC1", name: "Real channel")
        player.play(Video(id: "x", title: ""), at: 90, open: false)
        await settle()
        XCTAssertTrue(page.lastLoad.contains("90"))
        XCTAssertEqual(library.watched.first?.video.title, "Real title")
        XCTAssertEqual(player.video?.channel, "Real channel")
    }

    func testPlayLastStaysLast() async {
        let list = UUID()
        player.play(video("p1"), queue: [video("p2")], from: list, open: false)
        player.playLast(video("mine"))
        player.extendQueue(with: [video("p3"), video("p4")], from: list, shuffled: false)
        XCTAssertEqual(player.queue.map(\.id), ["p2", "p3", "p4", "mine"])
        player.play(video("q1"), queue: [video("q2")], from: UUID(), open: false)
        XCTAssertEqual(player.queue.map(\.id), ["q2", "mine"])
    }

    func testDeadConnectionNeverSkipsYourVideo() async {
        await start("podcast", at: 2400, of: 6000)
        page.isReady = false
        page.says(["crashed": true])
        page.says(["offline": "timed out"])
        XCTAssertEqual(player.problem?.isOffline, true)
        XCTAssertEqual(player.video?.id, "podcast")
        player.play(video("podcast"), open: false)
        XCTAssertFalse(page.lastNeighbours.contains("around({id:\"podcast\""), "it is not its own previous video")
    }

    func testOldLibraryFilesStillOpen() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let old = #"{"following":[{"id":"UC1","name":"One","subscribers":""}],"watched":[{"video":{"id":"v","title":"V","channel":"","views":"","published":"","length":"","isLive":false},"seconds":5,"length":10}]}"#
        try Data(old.utf8).write(to: folder.appending(path: "library.json"))
        let library = Library(folder: folder)
        XCTAssertEqual(library.following.map(\.name), ["One"])
        XCTAssertEqual(library.watched.map(\.id), ["v"])
    }
}

@MainActor final class AccountTests: XCTestCase {
    private func cookie(_ name: String, _ value: String = "x", _ domain: String = ".youtube.com") -> HTTPCookie {
        HTTPCookie(properties: [.name: name, .value: value, .domain: domain, .path: "/", .secure: "TRUE", .expires: Date(timeIntervalSinceNow: 9000)])!
    }

    func testQuestionsAreSignedLikeYouTubesSite() {
        XCTAssertEqual(Account.headers(for: [cookie("PREF")], at: .now), [:], "no account, nothing extra")
        let headers = Account.headers(for: [cookie("SAPISID", "abc/123"), cookie("SID", "s")], at: Date(timeIntervalSince1970: 1_700_000_000))
        XCTAssertEqual(headers["Authorization"], "SAPISIDHASH 1700000000_3cf9bcb0f919abaa38afe55bafc11af12cd8b50d")
        XCTAssertEqual(headers["Cookie"], "SAPISID=abc/123; SID=s")
    }

    func testSigningOutKeepsOnlyTheAnonymousVisitor() async {
        let store = WKWebsiteDataStore.nonPersistent()
        for c in [cookie("SAPISID"), cookie("LOGIN_INFO"), cookie("VISITOR_INFO1_LIVE"), cookie("SID", "x", ".google.com")] { await store.httpCookieStore.setCookie(c) }
        let account = Account(store: store)
        await account.check()
        XCTAssertTrue(account.isSignedIn)
        await account.signOut()
        XCTAssertFalse(account.isSignedIn)
        let left = await store.httpCookieStore.allCookies().map(\.name)
        XCTAssertEqual(left, ["VISITOR_INFO1_LIVE"])
    }

    func testOnlyGooglesPagesOpenWhileSigningIn() {
        for good in ["https://accounts.google.com/x", "https://accounts.google.ge/x", "https://accounts.google.co.uk/x", "https://m.youtube.com/", "https://accounts.youtube.com/x"] {
            XCTAssertTrue(Account.isSignInPage(URL(string: good)!), good)
        }
        for bad in ["http://accounts.google.com/", "https://accounts.google.com.evil.io/", "https://notgoogle.com/", "https://accounts.google.evil.ge/"] {
            XCTAssertFalse(Account.isSignInPage(URL(string: bad)!), bad)
        }
    }

    private func signedIn(_ send: @escaping (YouTube.Change) async throws -> Void) async -> Account {
        let store = WKWebsiteDataStore.nonPersistent()
        let account = Account(store: store, send: send)
        while !account.hasChecked { try? await Task.sleep(for: .milliseconds(10)) }
        account.pretend()
        return account
    }

    func testChangesShowAtOnceAndGoInOrder() async {
        var sent: [YouTube.Change] = []
        let account = await signedIn { sent.append($0) }
        account.rate("a", .like, known: .none)
        XCTAssertEqual(account.rating(of: "a", known: .none), .like, "before YouTube answered")
        account.rate("a", .none, known: .none)
        let new = Channel(id: "UCnew", name: "New")
        account.subscribe(to: new, true)
        XCTAssertTrue(account.isSubscribed(to: new))
        await account.changesDone()
        XCTAssertEqual(sent, [.rate(video: "a", .like), .rate(video: "a", .none), .subscribe(channel: "UCnew", true)])
        XCTAssertEqual(account.rating(of: "a", known: .like), .none, "your tap counts more than the old answer")
    }

    func testRefusedChangesAreTakenBackAndTold() async {
        let account = await signedIn { _ in throw YouTube.Problem.notDone }
        let before = account.channels
        account.rate("a", .dislike, known: .like)
        account.subscribe(to: before[0], false)
        XCTAssertFalse(account.isSubscribed(to: before[0]))
        await account.changesDone()
        XCTAssertEqual(account.rating(of: "a", known: .like), .like)
        XCTAssertTrue(account.isSubscribed(to: before[0]))
        XCTAssertEqual(account.channels, before)
        XCTAssertNotNil(account.problem)
    }

    func testNothingIsChangedWithoutSigningIn() async {
        _ = Account(store: .nonPersistent())
        do { try await YouTube.make(.rate(video: "a", .like)); XCTFail("sent without an account") } catch { XCTAssertTrue("\(error)".contains("signedOut")) }
    }

    func testChangesAreAskedInYouTubesWords() {
        XCTAssertEqual(YouTube.Change.rate(video: "a", .none).question.what, "like/removelike")
        XCTAssertEqual(YouTube.Change.subscribe(channel: "c", false).question.what, "subscription/unsubscribe")
        let add = YouTube.Change.put(video: "a", playlist: "PL", true).question
        XCTAssertEqual(add.what, "browse/edit_playlist")
        XCTAssertEqual((add.details["actions"] as? [[String: String]])?.first?["addedVideoId"], "a")
    }

    func testReadsRatingsAndSaveLists() throws {
        let answer = try JSON(data: Data(#"{"a":[{"playlistAddToOptionRenderer":{"playlistId":"WL","title":{"simpleText":"Watch later"},"privacy":"PRIVATE","containsSelectedVideos":"ALL"}},{"playlistAddToOptionRenderer":{"playlistId":"PL1","title":{"simpleText":"Mine"},"privacy":"PUBLIC","containsSelectedVideos":"NONE"}}]}"#.utf8))
        XCTAssertEqual(Reader.saveOptions(answer), [SaveOption(id: "WL", title: "Watch later", isPrivate: true, isIn: true), SaveOption(id: "PL1", title: "Mine")])
        let video = try JSON(data: Data(#"{"contents":{"x":{"likeStatusEntity":{"likeStatus":"LIKE"}}},"frameworkUpdates":{"m":[{"subscriptionStateEntity":{"subscribed":true}}]}}"#.utf8))
        XCTAssertEqual(Reader.watch(video).rating, .like)
        XCTAssertTrue(Reader.watch(video).isSubscribed)
    }

    func testReadsPlaylistsFromTheLibrary() throws {
        let library = try JSON(data: Data(#"{"contents":{"items":[{"horizontalCardListRenderer":{"header":{"richListHeaderRenderer":{"b":{"browseEndpoint":{"browseId":"FEall","params":"x"}}}},"cards":[{"playlistCardRenderer":{"title":{"runs":[{"text":"Mine"}]},"navigationEndpoint":{"browseEndpoint":{"browseId":"VLPLabc"}},"thumbnailOverlays":[{"thumbnailOverlayBottomPanelRenderer":{"text":{"simpleText":"12 videos"}}}]}},{"playlistCardRenderer":{"title":{"simpleText":"Mix"},"playlistId":"RDx"}}]}}]}}"#.utf8))
        XCTAssertEqual(Reader.page(library).items, [.playlist(Playlist(id: "PLabc", title: "Mine", count: "12 videos"))])
        XCTAssertEqual(Reader.allPlaylists(library)?["browseId"] as? String, "FEall")
    }

    func testPhoneOnlyChannelsDoNotBreakTheOrder() {
        func video(_ id: String, _ age: String) -> Video { Video(id: id, title: id, published: age) }
        var page = Page(items: [.video(video("a", "1 hour ago")), .video(video("b", "2 days ago"))])
        page.more = "next"
        let others = [video("old", "3 years ago"), video("new", "5 hours ago")]
        XCTAssertEqual(YouTube.mix(others, into: page).videos.map(\.id), ["a", "new", "b"], "older ones would come before the list's own next part")
        page.more = nil
        XCTAssertEqual(YouTube.mix(others, into: page).videos.map(\.id), ["a", "new", "b", "old"])
    }

    func testFindingOutAtTheStartIsNotASwitch() async {
        let store = WKWebsiteDataStore.nonPersistent()
        await store.httpCookieStore.setCookie(cookie("SAPISID"))
        let account = Account(store: store)
        await account.check()
        XCTAssertTrue(account.isSignedIn)
        XCTAssertEqual(account.switches, 0, "Home and the player would load twice")
        await account.signOut()
        XCTAssertEqual(account.switches, 1)
    }

    func testRefusedUnsubscribeKeepsOtherChanges() async {
        let account = await signedIn { if case .subscribe(_, false) = $0 { throw YouTube.Problem.notDone } }
        let (old, new) = (account.channels[0], Channel(id: "UCnew", name: "New"))
        account.subscribe(to: old, false)
        account.subscribe(to: new, true)
        await account.changesDone()
        XCTAssertEqual(Set(account.channels), [old, new])
    }

    func testTappingTwiceWithoutInternetEndsWhereItBegan() async {
        let account = await signedIn { _ in throw URLError(.notConnectedToInternet) }
        account.rate("a", .like, known: .none)
        account.rate("a", .none, known: .none)
        let option = SaveOption(id: "WL", title: "Watch later")
        account.put("a", in: "WL", true)
        account.put("a", in: "WL", false)
        account.put("a", in: "WL", true)
        await account.changesDone()
        XCTAssertEqual(account.rating(of: "a", known: .like), .none)
        XCTAssertFalse(account.isIn("a", option))
    }

    func testPhoneFollowIsOnlyDroppedWhenYouTubeAgreed() async {
        var works = false
        let account = await signedIn { _ in if !works { throw YouTube.Problem.notDone } }
        var agreed = 0
        account.subscribe(to: account.channels[0], false) { agreed += 1 }
        await account.changesDone()
        XCTAssertEqual(agreed, 0)
        works = true
        account.subscribe(to: account.channels[0], false) { agreed += 1 }
        await account.changesDone()
        XCTAssertEqual(agreed, 1)
        XCTAssertTrue(account.channels.isEmpty)
    }
}
