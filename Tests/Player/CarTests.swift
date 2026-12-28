import AVFoundation
import XCTest
@testable import UTube

/// Buttons outside the app (car, lock screen, headphones), and going on after another app had the sound.
@MainActor private final class SilentPage: PlayerPage {
    var asked: [String] = []
    override func run(_ code: String) { asked.append(code) }
    override func open(_ id: String) { isReady = false; hasFailed = false }
    override func warmUp(with id: String) {}
    override func tellPage(_ code: String) {}
    override func stayAwake() {}
    override func wakeUp(then run: @escaping () -> Void) { run() }
    func plays(_ id: String, at time: Double, paused: Bool = false) {
        received(["state": ["id": id, "time": time, "length": 200.0, "buffered": time, "paused": paused, "waiting": false, "wide": 16.0, "high": 9.0]])
    }
    func count(_ code: String) -> Int { asked.filter { $0.contains(code) }.count }
}
@MainActor private final class FakeCard: PausedCard {
    var has: Facts?
    var silences = 0
    override func take(_ facts: Facts) { has = facts }
    var steps: [String] = []
    override func playSilence() -> Bool { silences += 1; steps.append("silence"); return true }
    override func give() { if has != nil { steps.append("give") }; has = nil }
    override func share() { steps.append("share") }
    override func forget() { has = nil }
    var mayHold = true, holds = 0
    override func hold() -> Bool { if mayHold { holds += 1 }; return mayHold }
}

@MainActor final class CarTests: XCTestCase {
    private var page: SilentPage!
    private var card: FakeCard!
    private var player: Player!
    private var isAway = true
    private var othersPlay = false

    override func setUp() async throws {
        (page, card, isAway, othersPlay) = (SilentPage(), FakeCard(), true, false)
        page.isReady = true
        let library = Library(folder: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString))
        player = Player(library: library, page: page) { _ in WatchInfo() } askSponsors: { _ in [] }
        player.card = card
        player.isAway = { [unowned self] in isAway }
        prepare(player.soundBreak)
        player.play(Video(id: "a", title: "Song", channel: "Band", length: "3:20"))
        page.plays("a", at: 50)
    }
    private func prepare(_ pause: SoundBreak) {
        pause.othersPlay = { [unowned self] in othersPlay }
        pause.isCalling = { false }
        pause.beat = .milliseconds(10)
    }
    private func settle(_ seconds: Double = 0.2) async { try? await Task.sleep(for: .seconds(seconds)) }

    func testPlayOutsideTheAppWakesThePage() {
        page.received(["pressed": "pause"])
        XCTAssertEqual(card.has?.title, "Song")
        XCTAssertEqual(card.has?.artist, "Band")
        XCTAssertEqual(card.has?.position, 50)
        player.pressed(.play)
        XCTAssertFalse(player.isPaused)
        XCTAssertEqual(card.silences, 1, "sound at once, so iOS keeps the app awake")
        XCTAssertEqual(page.count("quietPlayer.resume()"), 1)
        XCTAssertNil(card.has, "the page has its buttons back before it plays")
        XCTAssertEqual(card.steps.suffix(3), ["silence", "give", "share"], "the sound is the page's own before it plays")
        page.plays("a", at: 50.4)
        XCTAssertFalse(player.isPaused)
    }

    // MARK: Play on the widget, as an iPhone's log showed it fail

    private func remote() -> WidgetRemote {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let store = SongStore(folder: folder.appending(path: "Music"), support: folder)
        return WidgetRemote(player: player, songs: SongPlayer(store: store, equalizer: Equalizer()), store: store,
                            saved: YouTubeOffline(folder: folder.appending(path: "YouTube")), library: Library(folder: folder), sleep: SleepTimer())
    }
    func testPlayOnTheWidgetStartsWhatOnlySeemsToPlay() async {
        XCTAssertFalse(player.isPaused)
        let press = Task { await remote().press(.play) }
        await settle(2)
        XCTAssertEqual(page.count("quietPlayer.resume()"), 1, "it stood still, so Play really plays")
        page.plays("a", at: 51)
        let worked = await press.value
        XCTAssertTrue(worked)
    }
    func testPlayOnTheWidgetLoadsAgainWhatNeverStarted() async {
        player.play(Video(id: "b", title: "Next", length: "3:00"), open: false)
        let loads = page.count("load(\"b\"")
        let press = Task { await remote().press(.play) }
        await settle()
        XCTAssertEqual(page.count("load(\"b\""), loads + 1)
        page.plays("b", at: 1)
        let worked = await press.value
        XCTAssertTrue(worked)
    }
    func testPlayOnTheWidgetSaysWhenNothingStarts() async {
        player.pause()
        let start = Date()
        let worked = await remote().press(.play)
        XCTAssertFalse(worked, "so that the app opens")
        XCTAssertLessThan(Date().timeIntervalSince(start), 3.2, "later than that, iOS refuses to open it")
        XCTAssertTrue(player.isPaused, "and the widget doesn't say that it plays")
    }
    func testPlayOnTheWidgetOpensTheAppAtOnceWhenItWasClosed() async {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let library = Library(folder: folder)
        library.remember(Video(id: "a", title: "Song", channel: "Band", length: "3:20"))
        library.note("a", seconds: 50, length: 200)
        XCTAssertFalse(library.watched.isEmpty)
        let player = Player(library: library, page: page) { _ in WatchInfo() } askSponsors: { _ in [] }
        let store = SongStore(folder: folder.appending(path: "Music"), support: folder)
        let remote = WidgetRemote(player: player, songs: SongPlayer(store: store, equalizer: Equalizer()), store: store,
                                  saved: YouTubeOffline(folder: folder.appending(path: "YouTube")), library: library, sleep: SleepTimer())
        let start = Date()
        let worked = await remote.press(.play)
        XCTAssertFalse(worked, "so that the app opens")
        XCTAssertLessThan(Date().timeIntervalSince(start), 0.5)
        XCTAssertNil(player.video, "nothing seems to play meanwhile")
        remote.goOn()
        XCTAssertEqual(player.video?.id, "a", "and once it is open, the last video plays")
    }
    func testPlayOnTheWidgetLeavesAMovingVideoAlone() async {
        let press = Task { await remote().press(.play) }
        await settle()
        page.plays("a", at: 50.4)
        let worked = await press.value
        XCTAssertTrue(worked)
        XCTAssertEqual(page.count("quietPlayer.resume()"), 0)
    }

    func testTheButtonsStayWithThePageWhileTheAppIsOpen() {
        isAway = false
        player.pause()
        XCTAssertNil(card.has)
        NotificationCenter.default.post(name: UIScene.didEnterBackgroundNotification, object: nil)
        XCTAssertNotNil(card.has, "leaving a paused video hands them over")
    }

    func testNewsFromBeforeThePauseChangesNothing() async {
        player.pause()
        page.plays("a", at: 50.2)
        XCTAssertTrue(player.isPaused)
        XCTAssertNotNil(card.has)
        player.resume()
        page.plays("a", at: 50.4)
        XCTAssertFalse(player.isPaused, "your own Play counts at once")
    }

    func testNextAndPreviousWorkWhilePaused() {
        player.playNext(Video(id: "b", title: "Next", length: "3:00"))
        page.received(["pressed": "pause"])
        player.pressed(.next)
        XCTAssertEqual(page.count("quietPlayer.goNext()"), 1)
        player.pressed(.previous)
        XCTAssertEqual(page.count("quietPlayer.goBack()"), 1)
        XCTAssertFalse(player.isPaused)
        player.pressed(.pause)
        XCTAssertFalse(player.isPaused, "the page hears a pause itself")
    }

    func testPlayTriesAgainAfterAProblem() {
        page.received(["offline": "No internet"])
        XCTAssertNotNil(player.problem)
        XCTAssertNotNil(card.has, "the card stays, so that Play can be pressed")
        player.pressed(.play)
        XCTAssertNil(player.problem)
    }

    func testNextWithNothingAfterItStaysQuiet() {
        page.received(["pressed": "pause"])
        player.pressed(.next)
        XCTAssertEqual(card.silences, 0)
        XCTAssertTrue(player.isPaused)
    }

    func testAnotherAppKeepsItsSoundAndButtons() async {
        othersPlay = true
        page.received(["interrupted": true])
        XCTAssertTrue(player.isPaused)
        XCTAssertNil(card.has, "taking the buttons would stop the other app")
        await settle()
        XCTAssertTrue(player.isPaused)
        othersPlay = false
        await settle()
        XCTAssertFalse(player.isPaused, "goes on when the other app is quiet")
        XCTAssertEqual(page.count("quietPlayer.resume()"), 1)
    }

    func testGoesOnWhenYouComeBack() async {
        (othersPlay, isAway) = (true, false)
        page.received(["interrupted": true])
        await settle(0.8) // iOS lets the app watch for half a minute only.
        othersPlay = false
        player.soundBreak.cameBack()
        await settle()
        XCTAssertFalse(player.isPaused)
        XCTAssertEqual(card.silences, 0, "the open app needs no silence")
    }

    func testDoesNotGoOnDuringSiriOrACallOrAfterYourOwnPause() async {
        page.received(["interrupted": true])
        await settle(0.8)
        XCTAssertTrue(player.isPaused, "nobody was heard: Siri may be listening")
        player.soundBreak.isCalling = { true }
        player.soundBreak.cameBack()
        await settle()
        XCTAssertTrue(player.isPaused, "still on the phone")
        player.pause()
        player.soundBreak.isCalling = { false }
        player.soundBreak.cameBack()
        await settle()
        XCTAssertTrue(player.isPaused, "you paused it yourself")
    }

    func testASongThatWasStillLoadingWhenTheCallCame() async {
        var isCalling = false
        player.soundBreak.isCalling = { isCalling }
        player.play(Video(id: "b", title: "Loading", length: "3:00"))
        isCalling = true
        page.asked = []
        page.plays("b", at: 0.3)
        XCTAssertTrue(player.isPaused, "you asked for it before the call")
        XCTAssertEqual(page.count("quietPlayer.pause()"), 1)
        await settle()
        XCTAssertTrue(player.isPaused)
        isCalling = false
        await settle()
        XCTAssertFalse(player.isPaused, "and it goes on after the call")
    }
    func testTheCallEndsAMomentAfterIOSSaysSo() async {
        var isCalling = true
        player.soundBreak.isCalling = { isCalling }
        player.soundBreak.beat = .milliseconds(30)
        page.received(["interrupted": true])
        await settle(0.05)
        player.soundBreak.isOver()
        isCalling = false // Before the next look.
        await settle(0.3)
        XCTAssertFalse(player.isPaused)
    }
    func testOpeningTheAppDuringTheCallKeepsWaiting() async {
        var isCalling = true
        player.soundBreak.isCalling = { isCalling }
        page.received(["interrupted": true])
        player.soundBreak.cameBack()
        await settle(0.5) // Much longer than the eight looks.
        XCTAssertTrue(player.isPaused)
        isCalling = false
        await settle()
        XCTAssertFalse(player.isPaused)
    }
    func testButtonsInTheCarDuringACallWait() {
        page.received(["pressed": "pause"])
        var waits = 0
        player.waitsForCall = { waits += 1; return true }
        player.playNext(Video(id: "b", title: "Next", length: "3:00"))
        page.asked = []
        for press in [PausedCard.Press.play, .next, .previous] { player.pressed(press) }
        XCTAssertEqual(waits, 3)
        XCTAssertTrue(player.isPaused)
        XCTAssertEqual(page.count("resume()") + page.count("goNext()") + page.count("goBack()"), 0)
        page.received(["pressed": "play"])
        XCTAssertTrue(player.isPaused, "the page had the button and started by itself")
        XCTAssertEqual(page.count("quietPlayer.pause()"), 1)
    }
    func testNextPressedInTheAppDuringACallPlays() {
        player.soundBreak.isCalling = { true }
        player.playNext(Video(id: "b", title: "Next", length: "3:00"))
        player.next()
        page.received(["moved": "b"])
        page.plays("b", at: 0.4)
        XCTAssertFalse(player.isPaused)
    }
    func testPlayPressedDuringACallPlays() {
        player.soundBreak.isCalling = { true }
        player.play(Video(id: "b", title: "In the call", length: "3:00"))
        page.plays("b", at: 0.3)
        XCTAssertFalse(player.isPaused, "you want to hear it now")
    }
    func testIOSSaysOverWhileAnotherCallIsOn() async {
        var isCalling = true
        player.soundBreak.isCalling = { isCalling }
        page.received(["interrupted": true])
        player.soundBreak.isOver()
        await settle(0.05)
        XCTAssertTrue(player.isPaused)
        isCalling = false
        await settle()
        XCTAssertFalse(player.isPaused, "the only news from iOS is not thrown away")
    }
    func testALongCallInTheCar() async {
        var isCalling = true
        player.soundBreak.isCalling = { isCalling }
        player.pause(); player.resume(); page.plays("a", at: 60)
        page.received(["interrupted": true])
        player.soundBreak.end(); player.soundBreak.begin(now: .now.addingTimeInterval(-2400))
        await settle(0.1)
        isCalling = false
        await settle()
        XCTAssertFalse(player.isPaused, "40 minutes on the phone while driving")
    }

    func testStaysQuietAfterALongBreak() async {
        player.soundBreak.begin(now: .now.addingTimeInterval(-1000))
        player.pause()
        player.soundBreak.begin(now: .now.addingTimeInterval(-1000))
        player.soundBreak.cameBack()
        await settle()
        XCTAssertTrue(player.isPaused)
        XCTAssertNil(player.soundBreak.began)
    }

    func testStaysQuietWhenItSleptThroughTheLimit() async {
        var asleep = false
        player.soundBreak.isAsleep = { _ in asleep }
        othersPlay = true
        page.received(["interrupted": true])
        player.soundBreak.end()
        player.soundBreak.begin(now: .now.addingTimeInterval(-899.9))
        await settle(0.02)
        (asleep, othersPlay) = (true, false)
        Thread.sleep(forTimeInterval: 0.15) // Nothing runs meanwhile, as when iOS puts the app to sleep.
        await settle(0.4)
        XCTAssertTrue(player.isPaused, "nobody expects music after that long")
        XCTAssertNil(player.soundBreak.began)
    }

    func testTheInternetComingBackDoesNotStopAnotherApp() {
        page.received(["offline": "No internet"])
        othersPlay = true
        player.loadInfo()
        let done = expectation(description: "answered")
        Task { await settle(); done.fulfill() }
        wait(for: [done], timeout: 2)
        XCTAssertNil(player.problem)
        XCTAssertTrue(player.isPaused)
    }

    func testThePageGoingOnByItselfEndsTheBreak() {
        page.received(["interrupted": true])
        XCTAssertNotNil(player.soundBreak.began)
        page.plays("a", at: 51)
        XCTAssertFalse(player.isPaused)
        XCTAssertNil(player.soundBreak.began)
    }

    func testOwnMusicGoesOnAfterAnotherApp() async throws {
        let place = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!
        do {
            let file = try AVAudioFile(forWriting: place.appending(path: "silence.wav"), settings: format.settings)
            let nothing = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 441000)!
            nothing.frameLength = 441000
            try file.write(from: nothing)
        }
        let store = SongStore(folder: place, support: place.appending(path: "Support"))
        await store.look()
        let songs = SongPlayer(store: store, equalizer: Equalizer(store: UserDefaults(suiteName: "test-car")!))
        defer { songs.close() }
        prepare(songs.soundBreak)
        songs.play(try XCTUnwrap(store.songs.first), in: store.songs)
        XCTAssertFalse(songs.isPaused)
        func iOSSays(_ info: [AnyHashable: Any]) { NotificationCenter.default.post(name: AVAudioSession.interruptionNotification, object: nil, userInfo: info) }
        othersPlay = true
        iOSSays([AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.began.rawValue])
        await settle(0.05)
        XCTAssertTrue(songs.isPaused)
        iOSSays([AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.ended.rawValue])
        await settle(0.05)
        XCTAssertTrue(songs.isPaused, "iOS did not say to go on")
        othersPlay = false
        await settle()
        XCTAssertFalse(songs.isPaused, "but the other app is quiet")
        songs.pause()
        iOSSays([AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.ended.rawValue, AVAudioSessionInterruptionOptionKey: AVAudioSession.InterruptionOptions.shouldResume.rawValue])
        await settle(0.05)
        XCTAssertTrue(songs.isPaused, "you paused it yourself")
    }
}

/// The car connects while something else has the sound.
@MainActor final class CarAndCallTests: XCTestCase {
    private var car: InTheCar!
    private var isCalling = false, othersPlay = false, plays = false, mayHold = true, works = true
    private var places: Set<String> = ["My car"]
    private var started = 0, asked = 0, held = false

    override func setUp() async throws {
        (isCalling, othersPlay, plays, mayHold, works, places, started, asked, held) = (false, false, false, true, true, ["My car"], 0, 0, false)
        InTheCar.choice = .play
        Latest(kind: .video, title: "Song", subtitle: "Band").save()
        car = InTheCar()
        car.beat = .milliseconds(10)
        car.isCalling = { [unowned self] in isCalling }
        car.othersPlay = { [unowned self] in othersPlay }
        car.isPlaying = { [unowned self] in plays }
        car.places = { [unowned self] in places }
        car.hold = { [unowned self] in held = mayHold; return mayHold }
        car.letGo = { [unowned self] in held = false }
        car.goOn = { [unowned self] in started += 1; if works { plays = true }; return works }
        car.show = { [unowned self] _ in asked += 1 }
    }
    override func tearDown() async throws { InTheCar.choice = .off }
    private func settle(_ seconds: Double = 0.25) async { try? await Task.sleep(for: .seconds(seconds)) }

    func testMusicWaitsForTheEndOfTheCall() async {
        isCalling = true
        await car.connected()
        await settle()
        XCTAssertEqual([started, asked], [0, 0], "not a sound during the call")
        XCTAssertTrue(held, "the app stays awake, or it would miss the end of the call")
        isCalling = false
        await settle()
        XCTAssertEqual([started, asked], [1, 0])
        XCTAssertFalse(held)
    }
    func testTheQuestionWaitsToo() async {
        InTheCar.choice = .ask
        isCalling = true
        await car.connected()
        await settle()
        XCTAssertEqual(asked, 0)
        isCalling = false
        await settle()
        XCTAssertEqual([started, asked], [0, 1])
    }
    func testASecondCallRightAfterTheFirst() async {
        car.beat = .milliseconds(40)
        isCalling = true
        await car.connected()
        await settle(0.1)
        isCalling = false; await settle(0.06)
        isCalling = true; await settle(0.4)
        XCTAssertEqual(started, 0, "a short gap between two calls is not the end")
        isCalling = false; await settle(0.5)
        XCTAssertEqual(started, 1)
    }
    func testACallThatComesWhileItStarts() async {
        car.goOn = { [unowned self] in
            started += 1
            if started == 1 { isCalling = true; return false } // The song was still loading.
            plays = true
            return true
        }
        await car.connected()
        await settle()
        XCTAssertEqual([started, asked], [1, 0], "no question in the middle of the call")
        isCalling = false
        await settle()
        XCTAssertEqual([started, asked], [2, 0])
    }
    func testACallWhileIOSRefusesTheStart() async {
        var calledOff = 0
        car.callOff = { [unowned self] in calledOff += 1; plays = false }
        car.goOn = { [unowned self] in
            started += 1
            plays = true // The player counts as playing while it still tries.
            if started == 1 { isCalling = true; return false }
            return true
        }
        await car.connected()
        await settle()
        XCTAssertEqual([started, calledOff], [1, 1], "it must not start in the middle of the call")
        isCalling = false
        await settle()
        XCTAssertEqual(started, 2)
    }
    func testIOSRefusesTheFirstStartAfterTheCall() async {
        car.goOn = { [unowned self] in started += 1; plays = started == 3; return plays }
        isCalling = true
        await car.connected()
        isCalling = false
        await settle(0.6)
        XCTAssertEqual([started, asked], [3, 0], "tries again before it asks")
    }
    func testAsksWhenNothingHelpsAfterTheCall() async {
        works = false
        isCalling = true
        await car.connected()
        isCalling = false
        await settle(0.6)
        XCTAssertEqual([started, asked], [3, 1])
        XCTAssertFalse(held)
    }
    func testWithoutACallItTriesOnceAndAsks() async {
        works = false
        await car.connected()
        XCTAssertEqual([started, asked], [1, 1])
        XCTAssertFalse(held)
    }
    func testAShortVoiceIsNotOtherMusic() async {
        othersPlay = true
        Task { try? await Task.sleep(for: .milliseconds(25)); othersPlay = false } // "Turn left in 200 metres."
        await car.connected()
        await settle(0.1)
        XCTAssertEqual(started, 1)
    }
    func testTheQuestionLetsInterruptedMusicGoFirst() async {
        InTheCar.choice = .ask
        car.beat = .milliseconds(40)
        isCalling = true
        await car.connected()
        isCalling = false
        await settle(0.25)
        plays = true // The music that the call had interrupted goes on by itself.
        await settle(0.3)
        XCTAssertEqual(asked, 0)
    }
    func testPlayInTheCarDuringTheCallWaits() async {
        InTheCar.choice = .off
        isCalling = true
        XCTAssertTrue(car.pressedInACall())
        await settle()
        XCTAssertEqual(started, 0)
        isCalling = false
        await settle()
        XCTAssertEqual(started, 1, "you pressed Play, whatever is chosen for the car")
        plays = false
        XCTAssertFalse(car.pressedInACall(), "no call, so it plays at once")
    }
    func testPauseTakesBackThePlayDuringTheCall() async {
        InTheCar.choice = .off
        isCalling = true
        XCTAssertTrue(car.pressedInACall())
        await settle(0.05)
        car.callOff(because: "test")
        await settle(0.05)
        isCalling = false
        await settle()
        XCTAssertEqual(started, 0)
        XCTAssertFalse(held, "and the app may sleep")
    }

    func testPlayOnThePhoneItselfDuringACallPlays() {
        isCalling = true
        places = []
        XCTAssertFalse(car.pressedInACall())
    }
    func testLeavingTheCarDuringTheCall() async {
        isCalling = true
        await car.connected()
        await settle()
        places = [] // Only the phone itself is left.
        isCalling = false
        await settle(0.6)
        XCTAssertEqual([started, asked], [0, 0], "never out of the phone's speaker")
        XCTAssertFalse(held)
    }
    func testLeavingTheCarWithHeadphones() async {
        isCalling = true
        await car.connected()
        await settle(0.4)
        places = ["AirPods"]
        isCalling = false
        await settle(0.6)
        XCTAssertEqual(started, 0)
    }
    func testTheCarTakesAMomentToTakeOverTheSound() async {
        isCalling = true
        await car.connected()
        await settle()
        places = []
        isCalling = false
        await settle(0.08)
        places = ["My car"]
        await settle()
        XCTAssertEqual(started, 1)
    }
    func testCarPlayCountsWhateverItIsCalled() async {
        isCalling = true
        await car.connected()
        await settle(0.4)
        places = [InTheCar.carPlay]
        isCalling = false
        await settle()
        XCTAssertEqual(started, 1)
    }
    func testOtherMusicIsLeftAlone() async {
        othersPlay = true
        await car.connected()
        await settle()
        XCTAssertEqual([started, asked], [0, 0])
    }
    func testOtherMusicThatComesBackAfterTheCall() async {
        isCalling = true
        await car.connected()
        await settle()
        (isCalling, othersPlay) = (false, true)
        await settle(0.9)
        XCTAssertEqual([started, asked], [0, 0])
        XCTAssertFalse(held)
    }
    func testYouPressPlayDuringTheCall() async {
        isCalling = true
        await car.connected()
        await settle()
        plays = true
        await settle()
        XCTAssertFalse(held, "nothing to wait for any more")
        (plays, isCalling) = (false, false)
        await settle()
        XCTAssertEqual(started, 0, "and it doesn't start again after your own pause")
    }
    func testSwitchedOffDuringTheCall() async {
        isCalling = true
        await car.connected()
        await settle()
        InTheCar.choice = .off
        isCalling = false
        await settle()
        XCTAssertEqual([started, asked], [0, 0])
        XCTAssertFalse(held)
    }
    func testTheCarConnectsAgainDuringTheCall() async {
        isCalling = true
        await car.connected()
        await car.connected(now: .now.addingTimeInterval(120))
        isCalling = false
        await settle(0.5)
        XCTAssertEqual(started, 1, "only once")
    }
    func testWhenIOSDoesNotLetTheAppStayAwake() async {
        mayHold = false
        car.asksAfter = 0.1
        isCalling = true
        await car.connected()
        await settle(0.4)
        XCTAssertEqual([started, asked], [0, 1], "the question is there for after the call, once")
        isCalling = false
        await settle()
        XCTAssertEqual(started, 1, "and if the app is awake then, it goes on by itself")
    }
    func testAVeryLongCallIsNotWaitedForForever() async {
        car.longest = 0.2
        isCalling = true
        await car.connected()
        await settle(0.5)
        XCTAssertFalse(held)
        isCalling = false
        await settle()
        XCTAssertEqual(started, 0)
    }
}
