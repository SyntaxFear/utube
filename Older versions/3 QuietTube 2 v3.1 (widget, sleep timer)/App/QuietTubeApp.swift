import AVFoundation
import SwiftUI

@main
struct QuietTubeApp: App {
    @UIApplicationDelegateAdaptor private var delegate: AppDelegate
    @State private var library: Library
    @State private var player: Player
    @State private var router = Router()
    @State private var account = Account()
    @State private var store: SongStore
    @State private var songs: SongPlayer
    @State private var sleep: SleepTimer

    init() {
        Timings.start()
        TestSupport.markOpened()
        // "Playback" keeps sound on when the phone is locked or on silent.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        GaplessBackground.install()
        URLCache.shared = URLCache(memoryCapacity: 30_000_000, diskCapacity: 200_000_000)
        let library = Library()
        #if DEBUG
        ShapeCheck.run()
        #endif
        _library = State(initialValue: library)
        let player = Player(library: library)
        let store = SongStore()
        let songs = SongPlayer(store: store, equalizer: Equalizer())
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
        songs.playsNow = { LatestNote.write($0, picture: store.picture(of: $0)) }
        _sleep = State(initialValue: sleep)
        _player = State(initialValue: player)
        _store = State(initialValue: store)
        _songs = State(initialValue: songs)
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
                .environment(sleep)
                // Music opened from the Files app or another app.
                .onOpenURL { file in
                    if file.scheme == Latest.link.scheme { return goOn() }
                    guard file.isFileURL else { return }
                    router.tab = .offline
                    Task { await store.add([file]) }
                }
                .onChange(of: account.switches) { player.accountChanged() }
                .onReceive(NotificationCenter.default.publisher(for: .internetIsBack)) { _ in if account.listsProblem != nil { Task { await account.refresh() } } }
                .task { TestSupport.start(player: player, library: library, router: router) }
        }
    }
}

extension QuietTubeApp {
    /// From the widget: whatever is loaded plays on, or else the last thing you played.
    private func goOn() {
        if songs.song != nil {
            songs.isOpen = true
            if songs.isPaused { songs.resume() }
        } else if player.video != nil {
            player.isOpen = true
            if player.isPaused { player.togglePlay() }
        } else if Latest.load()?.kind == .song, let last = store.lastPlayed {
            songs.play(last, in: store.songs, open: true)
        } else if let last = library.watched.first { player.play(last.plain) }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        ScreenTurning.allowed
    }
}
