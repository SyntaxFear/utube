import XCTest
@testable import UTube

@MainActor final class ExtrasTests: XCTestCase {
    private func wait(_ seconds: Double = 5, until done: () -> Bool) async {
        let end = Date().addingTimeInterval(seconds)
        while !done() && Date() < end { try? await Task.sleep(for: .milliseconds(30)) }
    }

    func testTheSleepTimerStopsOnceAndCanBeSwitchedOff() async {
        let timer = SleepTimer()
        var (stops, changes) = (0, 0)
        timer.stop = { stops += 1 }
        timer.changed = { changes += 1 }
        timer.set(.minutes(1), unit: 0.2)
        XCTAssertNotNil(timer.ends)
        await wait { stops == 1 }
        XCTAssertEqual(stops, 1)
        XCTAssertNil(timer.choice)
        XCTAssertEqual(changes, 2, "set, and off again")
        timer.set(.minutes(1), unit: 0.2)
        timer.set(nil)
        try? await Task.sleep(for: .milliseconds(500))
        XCTAssertEqual(stops, 1, "switched off in time")
        timer.set(.minutes(30))
        XCTAssertEqual(timer.text(at: Date().addingTimeInterval(60 * 6 + 5)), "24 min")
        timer.set(.end)
        XCTAssertEqual(timer.text(at: .now), "At the end")
        timer.finished()
        XCTAssertNil(timer.choice)
    }

    func testReadsOnlyThisVideosSponsors() throws {
        let answer = try JSON(data: Data(#"[{"videoID":"other","segments":[{"segment":[1,50],"votes":9,"videoDuration":100}]},{"videoID":"mine","segments":[{"segment":[90.5,120],"votes":3,"videoDuration":300.2},{"segment":[10,40],"votes":0,"videoDuration":0},{"segment":[200,220],"votes":-5},{"segment":[5,6],"votes":1}]}]"#.utf8))
        XCTAssertEqual(Sponsors.read(answer, video: "mine"), [Sponsors.Part(from: 10, until: 40, length: 0), Sponsors.Part(from: 90.5, until: 120, length: 300.2)])
        XCTAssertEqual(Sponsors.read(answer, video: "none"), [])
    }

    func testTheNoteForTheWidgetComesBackTheSame() {
        let old = Latest.load()
        defer { old?.save() }
        let note = Latest(kind: .song, title: "Test", subtitle: "Someone", picture: Data([1, 2, 3]))
        XCTAssertTrue(note.save())
        XCTAssertEqual(Latest.load(), note)
        LatestNote.set(.init(isPlaying: true))
        XCTAssertEqual(Latest.load()?.isPlaying, true)
        LatestNote.set(.init(isPlaying: false))
        XCTAssertEqual(Latest.load()?.isPlaying, false)
    }

    func testPlayingRunsOutWhenTheAppSaysNothingMore() {
        let now = Date()
        var note = Latest(kind: .video, title: "Test", isPlaying: true, position: 40, length: 240, speed: 2, noted: now)
        XCTAssertTrue(note.plays(at: now.addingTimeInterval(110)))
        XCTAssertFalse(note.plays(at: now.addingTimeInterval(121)), "100 seconds at double speed, and a little more")
        XCTAssertFalse(note.plays(at: now.addingTimeInterval(-3600)), "the clock was set back")
        (note.position, note.length) = (0, 0)
        XCTAssertTrue(note.plays(at: now.addingTimeInterval(60)), "still loading")
        XCTAssertFalse(note.plays(at: now.addingTimeInterval(130)), "it never started")
        note.isLive = true
        XCTAssertTrue(note.plays(at: now.addingTimeInterval(3600)))
        note.isPlaying = false
        XCTAssertFalse(note.plays(at: now))
    }

    func testTheNoteNeverMixesTwoVideos() {
        let old = Latest.load()
        defer { old?.save() }
        Latest(kind: .video, title: "First", position: 90, length: 200).save()
        LatestNote.set(.init(isPlaying: true, title: "Second", next: [], position: 5, length: 300))
        XCTAssertEqual(Latest.load()?.length, 0, "the second one's bar doesn't belong to the first one's title")
        LatestNote.set(.init(isPlaying: true, title: "First", next: [], position: 95, length: 200))
        XCTAssertEqual(Latest.load()?.position, 95)
        LatestNote.set(.init(goesOnAt: 0))
        XCTAssertEqual(Latest.load()?.position, 0, "closed: the place where Play goes on")
    }

    private func remote(_ player: Player, _ library: Library, _ songs: SongPlayer, _ store: SongStore, _ folder: URL) -> WidgetRemote {
        WidgetRemote(player: player, songs: songs, store: store, saved: YouTubeOffline(folder: folder.appending(path: "YouTube")), library: library, sleep: SleepTimer())
    }
    func testPauseOnTheWidgetNeverStartsTheMusic() async {
        let old = Latest.load()
        defer { old?.save() }
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let library = Library(folder: folder)
        library.remember(Video(id: "a", title: "Song"))
        Latest(kind: .video, title: "Song", isPlaying: true).save()
        let player = Player(library: library) { _ in WatchInfo() } askSponsors: { _ in [] }
        let store = SongStore(folder: folder.appending(path: "Music"), support: folder)
        let remote = remote(player, library, SongPlayer(store: store, equalizer: Equalizer()), store, folder)
        let worked = await remote.press(.pause)
        XCTAssertTrue(worked)
        XCTAssertNil(player.video, "iOS had closed the app: nothing was playing, so nothing starts")
        XCTAssertEqual(Latest.load()?.isPlaying, false, "and the widget is told")
    }

    func testAnUnreadableHistoryComesBackWhole() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let before = Library(folder: folder)
        before.remember(Video(id: "old", title: "Old"))
        let (file, aside) = (folder.appending(path: "library.json"), folder.appending(path: "aside"))
        try FileManager.default.moveItem(at: file, to: aside)
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false) // There, but not readable.
        let library = Library(folder: folder)
        XCTAssertFalse(library.isRead)
        library.remember(Video(id: "new", title: "New"))
        try FileManager.default.removeItem(at: file)
        try FileManager.default.moveItem(at: aside, to: file)
        library.readAgain()
        XCTAssertEqual(library.watched.map(\.id), ["new", "old"])
        XCTAssertEqual(Library(folder: folder).watched.map(\.id), ["new", "old"], "saved too")
    }

    func testAsksInTheCarOnlyWhenItShould() async {
        let (old, before, car) = (Latest.load(), InTheCar.choice, InTheCar())
        defer { old?.save(); InTheCar.choice = before }
        Latest(kind: .song, title: "Test").save()
        var (asked, plays) = (0, true)
        car.show = { _ in asked += 1 }
        car.isPlaying = { plays }
        InTheCar.choice = .ask
        await car.connected()
        XCTAssertEqual(asked, 0, "music that plays just goes on")
        plays = false
        InTheCar.choice = .off
        await car.connected()
        XCTAssertEqual(asked, 0, "switched off")
        InTheCar.choice = .ask
        await car.connected()
        await car.connected()
        XCTAssertEqual(asked, 1, "the app and the automation together ask once")
        await car.connected(now: .now.addingTimeInterval(120))
        XCTAssertEqual(asked, 2)
    }

    func testPlaysByItselfInTheCarOrElseAsks() async {
        let (old, before, car) = (Latest.load(), InTheCar.choice, InTheCar())
        defer { old?.save(); InTheCar.choice = before }
        Latest(kind: .song, title: "Test").save()
        var (asked, started, works) = (0, 0, true)
        car.show = { _ in asked += 1 }
        car.goOn = { started += 1; return works }
        InTheCar.choice = .play
        await car.connected()
        XCTAssertEqual([asked, started], [0, 1], "no question when it can simply play")
        works = false
        await car.connected(now: .now.addingTimeInterval(120))
        XCTAssertEqual([asked, started], [1, 2])
    }

    func testTryingAgainKeepsTheMessageUntilThereIsSomethingBetter() async {
        let feed = Feed()
        var internet = false
        func load(keepOld: Bool = false) async {
            await feed.start(keepOld: keepOld) {
                guard internet else { throw URLError(.notConnectedToInternet) }
                return Page(items: [.video(Video(id: "a", title: "A"))])
            } more: { _ in Page() }
        }
        await load()
        XCTAssertNotNil(feed.problem)
        XCTAssertTrue(feed.isCutOff)
        let start = Date()
        let retry = Task { await load(keepOld: true) }
        try? await Task.sleep(for: .milliseconds(200))
        XCTAssertTrue(feed.isLoading, "you see that it tries, although it fails at once")
        XCTAssertNotNil(feed.problem, "and the message doesn't flicker")
        await retry.value
        XCTAssertGreaterThan(Date().timeIntervalSince(start), 0.5)
        internet = true
        await load()
        XCTAssertNil(feed.problem)
        XCTAssertEqual(feed.videos.map(\.id), ["a"])
        internet = false
        await load(keepOld: true)
        XCTAssertNil(feed.problem, "the old list stays")
        XCTAssertNotNil(feed.notice)
        XCTAssertEqual(feed.videos.count, 1)
    }

    func testOnlyMissingInternetIsCalledOffline() {
        XCTAssertTrue(isNoInternet(URLError(.notConnectedToInternet)))
        XCTAssertFalse(isNoInternet(URLError(.timedOut)))
        XCTAssertFalse(isNoInternet(URLError(.cannotFindHost)))
    }

    func testAnOlderNoteCanStillBeRead() throws {
        let note = try JSONDecoder().decode(Latest.self, from: Data(#"{"kind":"video","title":"Old","subtitle":""}"#.utf8))
        XCTAssertNil(note.isPlaying)
    }
}
