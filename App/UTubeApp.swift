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
        library.noted = { [weak youtubeOffline] in youtubeOffline?.noted($0) }
        youtubeOffline.autoChanged() // In case something watched before is not on the phone yet.
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak youtubeOffline] _ in
            MainActor.assumeIsolated { youtubeOffline?.autoChanged() } // Opened again: Wi‑Fi or the internet may be back.
        }
        // YouTube and your own music never play at the same time.
        player.takesOver = { songs.close() }
        songs.takesOver = { player.standAside() }
        songs.letsGo = { player.comeBack() }
        let sleep = SleepTimer()
        sleep.changed = { player.sleep(at: sleep.ends, atEnd: sleep.choice == .end); songs.stopsAtEnd = sleep.choice == .end }
        sleep.stop = { if player.video != nil && !player.isPaused { player.pause() }; Task { await songs.fadeOut() } }
        player.slept = { sleep.finished() }
        songs.slept = { sleep.finished() }
        player.playsNow = { LatestNote.write($0) }
        songs.playsNow = { song in
            let isSaved = youtubeOffline.songs.contains { $0.id == song.id }
            LatestNote.write(song, picture: isSaved ? youtubeOffline.picture(of: song) : store.picture(of: song))
        }
        let remote = WidgetRemote(player: player, songs: songs, store: store, saved: youtubeOffline, library: library, sleep: sleep)
        MusicButtons.press = { await remote.press($0) }
        MusicButtons.open = { remote.goOn() }
        let card = PausedCard()
        card.pressed = { if player.video == nil { remote.pressedWithNothingLoaded($0) } else { player.pressed($0) } }
        player.card = card
        // iOS may have started the app only because Play was pressed in the car.
        if let last = Latest.load() { card.standBy(.init(title: last.title, artist: last.subtitle, length: last.length ?? 0, position: last.position ?? 0, picture: last.picture)) }
        InTheCar.shared.isPlaying = { remote.plays }
        InTheCar.shared.goOn = { await remote.playLast() }
        InTheCar.shared.hold = { card.hold() }
        InTheCar.shared.letGo = { card.endHold(); player.offerCard() }
        InTheCar.shared.callOff = { if player.video != nil && !player.isPaused { player.pause() } }
        player.waitsForCall = { InTheCar.shared.pressedInACall() }
        songs.waitsForCall = { InTheCar.shared.pressedInACall() }
        InTheCar.shared.answered = { if $0 != .cancel { remote.goOn(again: $0 == .again) } }
        InTheCar.shared.start()
        LatestNote.current = { remote.facts(for: $0) }
        LatestNote.set(.init())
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
