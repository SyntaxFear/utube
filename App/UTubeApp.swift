import AVFoundation
import SwiftUI

@main
struct UTubeApp: App {
    @UIApplicationDelegateAdaptor private var delegate: AppDelegate
    @State private var library: Library
    @State private var player: Player
    @State private var router = Router()
    @State private var account = Account()
    @State private var store: SongStore
    @State private var songs: SongPlayer
    @State private var youtubeOffline: YouTubeOffline
    @State private var sleep: SleepTimer
    private let remote: WidgetRemote

    init() {
        Timings.start()
        TestSupport.markOpened()
        // "Playback" keeps sound on when the phone is locked or on silent.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        GaplessBackground.install()
        URLCache.shared = URLCache(memoryCapacity: 30_000_000, diskCapacity: 200_000_000)
        TestSupport.writeLibrary()
        let library = Library()
        #if DEBUG
        ShapeCheck.run()
        #endif
        _library = State(initialValue: library)
        let sieve = Sieve(library: library, labels: AILabels())
        Feed.rules = sieve
        let player = Player(library: library, sieve: sieve)
        library.hidesChanged = { Feed.hidesChanged(); player.hidesChanged() }
        let store = SongStore()
        let songs = SongPlayer(store: store, equalizer: Equalizer())
        let youtubeOffline = YouTubeOffline()
        // Auto-download follows the watch history, and hears about every change to it.
        youtubeOffline.history = { [weak library] in library?.watched ?? [] }
        youtubeOffline.knowsHistory = { [weak library] in library?.isRead ?? false }
        if library.wasBroken { youtubeOffline.keepAll() } // Without the history, Auto-download would remove everything.
        youtubeOffline.autoChanged() // In case something watched before is not on the phone yet.
        youtubeOffline.goOn()
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak youtubeOffline, weak library] _ in
            MainActor.assumeIsolated {
                library?.readAgain()
                youtubeOffline?.autoChanged() // Opened again: Wi‑Fi or the internet may be back.
            }
        }
        // YouTube and your own music never play at the same time.
        player.takesOver = { songs.close() }
        songs.takesOver = { player.standAside() }
        songs.letsGo = { player.comeBack() }
        let sleep = SleepTimer()
        sleep.changed = { player.sleep(at: sleep.ends, atEnd: sleep.choice == .end); songs.stopsAtEnd = sleep.choice == .end }
        sleep.stop = {
            // Interrupted by a call or another app: it must not come back after that.
            player.soundBreak.end()
            songs.soundBreak.end()
            if player.video != nil && !player.isPaused { player.pause() }
            Task { await songs.fadeOut() }
        }
        player.slept = { sleep.finished() }
        songs.slept = { sleep.finished() }
        player.playsNow = { LatestNote.write($0) }
        songs.playsNow = { song in
            let isSaved = youtubeOffline.songs.contains { $0.id == song.id }
            LatestNote.write(song, picture: isSaved ? youtubeOffline.picture(of: song) : store.picture(of: song))
        }
        let remote = WidgetRemote(player: player, songs: songs, store: store, saved: youtubeOffline, library: library, sleep: sleep)
        MusicButtons.press = { await remote.press($0) }
        MusicButtons.open = { Timings.note("the widget opened the app"); remote.goOn() }
        MusicButtons.refused = { Timings.note("iOS did not open the app for the widget: \(($0 as NSError).domain) \(($0 as NSError).code)") }
        let card = PausedCard()
        card.pressed = {
            if $0 == .pause { InTheCar.shared.callOff(because: "Pause") }
            if player.video == nil { remote.pressedWithNothingLoaded($0) } else { player.pressed($0) }
        }
        player.card = card
        // iOS may have started the app only because Play was pressed in the car.
        if let last = Latest.load(), let place = remote.place(of: last) {
            card.standBy(.init(title: last.title, artist: last.subtitle, length: last.length ?? 0, position: place, picture: last.picture))
        }
        library.noted = { [weak library, weak youtubeOffline] in
            youtubeOffline?.noted($0)
            // Cleared: nothing is left to go on with.
            if $0 == nil, library?.watched.isEmpty == true, player.video == nil, Latest.load()?.kind == .video { LatestNote.forget() }
        }
        youtubeOffline.isPlaying = { songs.song?.id == $0 }
        youtubeOffline.removed = { songs.removed($0) }
        InTheCar.shared.isPlaying = { remote.plays }
        InTheCar.shared.goOn = { await remote.playLast() }
        InTheCar.shared.hold = { card.hold() }
        InTheCar.shared.letGo = { card.endHold(); player.offerCard() }
        InTheCar.shared.callOff = { if player.video != nil && !player.isPaused { player.pause() } }
        player.waitsForCall = { InTheCar.shared.pressedInACall() }
        songs.waitsForCall = { InTheCar.shared.pressedInACall() }
        player.pausedOutside = { InTheCar.shared.callOff(because: "Pause") }
        songs.pausedOutside = { InTheCar.shared.callOff(because: "Pause") }
        InTheCar.shared.answered = { if $0 != .cancel { remote.goOn(again: $0 == .again) } }
        InTheCar.shared.start()
        LatestNote.current = { remote.facts(for: $0) }
        remote.tell()
        remote.watch()
        self.remote = remote
        _sleep = State(initialValue: sleep)
        _player = State(initialValue: player)
        _store = State(initialValue: store)
        _songs = State(initialValue: songs)
        _youtubeOffline = State(initialValue: youtubeOffline)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(library)
                .environment(player)
                .environment(router)
                .environment(account)
                .environment(store)
                .environment(songs)
                .environment(youtubeOffline)
                .environment(sleep)
                // Music opened from the Files app or another app.
                .onOpenURL { file in
                    if file.scheme == Latest.link.scheme { return remote.goOn() }
                    guard file.isFileURL else { return }
                    router.tab = .offline
                    Task { await store.add([file]) }
                }
                .onChange(of: account.switches) { player.accountChanged() }
                .onReceive(NotificationCenter.default.publisher(for: .internetIsBack)) { _ in
                    if account.listsProblem != nil { Task { await account.refresh() } }
                    youtubeOffline.retryFailed() // And Auto-download tries again what it couldn't save.
                }
                .task { TestSupport.start(player: player, library: library, router: router) }
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func applicationWillTerminate(_ application: UIApplication) { LatestNote.set(.init()) }
    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        ScreenTurning.allowed
    }
}
