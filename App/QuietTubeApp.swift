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
        _player = State(initialValue: player)
        _store = State(initialValue: store)
        _songs = State(initialValue: songs)
    }

