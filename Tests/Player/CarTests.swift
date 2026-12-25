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

    func testStaysQuietAfterALongBreak() async {
        player.soundBreak.begin(now: .now.addingTimeInterval(-1000))
        player.pause()
        player.soundBreak.begin(now: .now.addingTimeInterval(-1000))
        player.soundBreak.cameBack()
        await settle()
        XCTAssertTrue(player.isPaused)
        XCTAssertNil(player.soundBreak.began)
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
