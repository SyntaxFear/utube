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
        } askSponsors: { [unowned self] _ in await self.sponsors }
        player.autoplay = true
    }

    private func video(_ id: String) -> Video { Video(id: id, title: id, channel: "c", length: "3:20") }

    func testSponsorsAreSentShownAndCanBeUndone() async {
        sponsors = [Sponsors.Part(from: 10, until: 40, length: 200)]
        player.skipsSponsors = true
        player.play(video("a"))
        await settle()
        XCTAssertTrue(page.asked.contains { $0.contains(#"sponsors("a", [{from:10.0,until:40.0,length:200.0}])"#) })
        page.says(["sponsor": 10.0, "until": 40.0])
        XCTAssertEqual(player.skippedPart?.from, 10)
        player.playSkippedPart()
        XCTAssertTrue(page.asked.last?.contains("seek(10") ?? false)
        XCTAssertNil(player.skippedPart)
        player.skipsSponsors = false
        XCTAssertTrue(page.asked.last?.contains(#"sponsors("", [])"#) ?? false, "switched off at once")
        player.skipsSponsors = true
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
