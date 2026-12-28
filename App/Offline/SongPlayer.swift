import AVFoundation
import MediaPlayer
import Observation
import UIKit

/// Plays your own music, without internet and with the phone locked.
@MainActor @Observable
final class SongPlayer {
    enum Repeats: String, CaseIterable { case off, all, one }

    private(set) var song: Song?
    private(set) var isPaused = true
    private(set) var time = 0.0
    /// Counts up when the place changes by more than playing, for the widget's bar.
    private(set) var jumps = 0
    var isOpen = false
    var problem: String?
    private(set) var shuffles = false
    var repeats: Repeats { didSet { UserDefaults.standard.set(repeats.rawValue, forKey: "songRepeats") } }
    var speed = 1.0 { didSet { useSpeed(); tellLockScreen() } }
    /// The songs in the order they play, and where in it we are.
    private(set) var order: [Song] = []
    private(set) var place = 0

    let equalizer: Equalizer
    /// Made with the first song: making it takes a moment, and opening the app must stay fast.
    @ObservationIgnored private lazy var chain: SoundChain = {
        let chain = SoundChain()
        #if targetEnvironment(simulator)
        chain.engine.mainMixerNode.outputVolume = 0 // The simulator plays through the Mac's speakers.
        #endif
        return chain
    }()
    /// Called when a song takes over, so nothing else plays at the same time, and when it is closed.
    @ObservationIgnored var takesOver: () -> Void = {}
    @ObservationIgnored var letsGo: () -> Void = {}
    /// The sleep timer waits for the end of this song.
    @ObservationIgnored var stopsAtEnd = false
    @ObservationIgnored var slept: () -> Void = {}
    @ObservationIgnored var playsNow: (Song) -> Void = { _ in }
    @ObservationIgnored private let music: SongStore
    @ObservationIgnored private var store: SongSource
    @ObservationIgnored private var source: [Song] = []
    @ObservationIgnored private var file: AVAudioFile?
    /// Where in the file the sound that plays now began.
    @ObservationIgnored private var begin = 0.0
    /// The last known place, also while the app is not on screen. The engine can't say it once it stopped.
    @ObservationIgnored private var lastNow = 0.0
    /// Every start gets a new number, so the end of an older one is not mistaken for this one's.
    @ObservationIgnored private var turn = 0
    @ObservationIgnored private var clock: Task<Void, Never>?
    @ObservationIgnored let soundBreak = SoundBreak()
    /// A button in the car during a call. True when the music waits for the end.
    @ObservationIgnored var waitsForCall: () -> Bool = { false }
    /// Pause was pressed outside the app.
    @ObservationIgnored var pausedOutside: () -> Void = {}
    @ObservationIgnored private var buttons: [(MPRemoteCommand, Any)] = []
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    init(store: SongStore, equalizer: Equalizer) {
        music = store
        self.store = store
        self.equalizer = equalizer
        repeats = UserDefaults.standard.string(forKey: "songRepeats").flatMap(Repeats.init) ?? .off
        equalizer.changed = { [weak self] in self?.useEqualizer() }
        listen()
    }
    private func useEqualizer() { if song != nil { chain.use(gains: equalizer.gains, isOn: equalizer.isOn) } }
    private func useSpeed() {
        guard song != nil else { return }
        chain.speed.rate = Float(speed)
        chain.speed.bypass = speed == 1
    }

    // MARK: What you can do

    func play(_ song: Song, in list: [Song], open: Bool = false, from origin: SongSource? = nil) {
        store = origin ?? music
        source = list
        order = shuffles ? [song] + list.filter { $0.id != song.id }.shuffled() : list
        place = order.firstIndex { $0.id == song.id } ?? 0
        if open { isOpen = true }
        start(tries: order.count)
    }
    func shuffle(_ list: [Song], from origin: SongSource? = nil) {
        guard let first = list.randomElement() else { return }
        shuffles = true
        play(first, in: list, from: origin)
    }

    func togglePlay() { isPaused ? resume() : pause() }
    func resume() {
        guard song != nil else { return }
        soundBreak.end()
        play(from: time)
    }
    func pause() {
        soundBreak.end()
        guard !isPaused else { return }
        time = now
        isPaused = true
        turn += 1
        chain.song.stop()
        chain.engine.pause()
        remember()
        tellLockScreen()
    }
    /// Slowly quieter, then silent. For falling asleep.
    func fadeOut() async {
        guard !isPaused else { return }
        let mixer = chain.engine.mainMixerNode
        let full = mixer.outputVolume
        for step in 1...30 where !isPaused {
            mixer.outputVolume = full * Float(30 - step) / 30
            try? await Task.sleep(for: .milliseconds(200))
        }
        pause()
        mixer.outputVolume = full
    }
    func seek(to seconds: Double) {
        guard let song else { return }
        time = min(max(0, seconds), max(0, song.length - 0.2))
        if isPaused { jumps += 1; tellLockScreen() } else { play(from: time) }
    }

    /// Exact also while the app is not on screen.
    func place(after seconds: Double) -> Double { now + seconds }

    /// The sound really goes on, not only as far as the app knows.
    var isRunning: Bool { song != nil && !isPaused && chain.engine.isRunning }
    var hasNext: Bool { place + 1 < order.count || repeats != .off }
    func next() { move(by: 1) }
    func previous() { if now > 5 || (place == 0 && repeats != .all) { seek(to: 0) } else { move(by: -1) } }
    private func move(by step: Int) {
        guard !order.isEmpty else { return }
        remember()
        let old = place
        place += step
        if !order.indices.contains(place) {
            guard repeats != .off else { place = order.count - 1; return }
            place = step > 0 ? 0 : order.count - 1
        }
        if !start(tries: order.count, forward: step > 0, stopsAtEdge: repeats == .off) { place = old }
    }
    /// Plays one from the list of what comes next.
    func jump(to song: Song) {
        guard let new = order.firstIndex(where: { $0.id == song.id }) else { return }
        remember()
        place = new
        start(tries: order.count)
    }

    func toggleShuffle() {
        shuffles.toggle()
        guard let song else { return }
        order = shuffles ? [song] + source.filter { $0.id != song.id }.shuffled() : source
        place = order.firstIndex { $0.id == song.id } ?? 0
    }

    func close() {
        guard song != nil else { return }
        soundBreak.end()
        remember()
        turn += 1
        chain.song.stop()
        chain.engine.stop()
        clock?.cancel()
        (song, file, order, source, place, time, isPaused, isOpen) = (nil, nil, [], [], 0, 0, true, false)
        dropButtons()
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        letsGo()
    }

    /// A deleted file can't play on.
    func removed(_ gone: Song) {
        source.removeAll { $0.id == gone.id }
        if song?.id == gone.id {
            if !isPaused && order.count > 1 && hasNext { next() }
            if song?.id == gone.id { close() } // Paused, or nothing else can be played.
        }
        order.removeAll { $0.id == gone.id }
        place = order.firstIndex { $0.id == song?.id } ?? 0
    }

    // MARK: Inside

    /// Opens the song at `place`. One that can't be opened is passed over.
    /// False when the list ended before one was found, and nothing changed.
    @discardableResult
    private func start(tries: Int, forward: Bool = true, stopsAtEdge: Bool = false) -> Bool {
        guard order.indices.contains(place) else { return false }
        let new = order[place]
        do { file = try AVAudioFile(forReading: store.file(of: new)) } catch {
            if tries > 1 {
                let new = place + (forward ? 1 : -1)
                if stopsAtEdge && !order.indices.contains(new) { return false }
                place = (new + order.count) % order.count
                return start(tries: tries - 1, forward: forward, stopsAtEdge: stopsAtEdge)
            }
            problem = "This file can't be played. It may have been moved or deleted."
            close()
            return true
        }
        if song == nil { takesOver(); takeButtons(); takeButtonsAgain() }
        song = new
        useEqualizer()
        useSpeed()
        play(from: resumePoint(for: new))
        playsNow(new)
        return true
    }

    private func play(from seconds: Double) {
        guard let file else { return }
        turn += 1
        let mine = turn
        chain.song.stop()
        chain.fit(file.processingFormat)
        let rate = file.processingFormat.sampleRate
        let first = AVAudioFramePosition(min(max(0, seconds), Double(file.length) / rate - 0.05) * rate)
        // Known also when iOS refuses the sound, so that it goes on from here later.
        begin = Double(max(0, first)) / rate
        (time, lastNow) = (begin, begin)
        jumps += 1
        do {
            // Said again each time, because the YouTube player's page has settings of its own.
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            if !chain.engine.isRunning { try chain.engine.start() }
        } catch {
            isPaused = true
            Timings.note("own music could not start: \((error as NSError).code)")
            soundBreak.begin() // Usually a call or another app. It goes on when that is over.
            return tellLockScreen()
        }
        chain.song.scheduleSegment(file, startingFrame: max(0, first), frameCount: AVAudioFrameCount(file.length - max(0, first)), at: nil,
                                   completionCallbackType: .dataPlayedBack) { [weak self] _ in
            Task { @MainActor in self?.ended(mine) }
        }
        chain.song.play()
        isPaused = false
        soundBreak.end()
        tick()
        tellLockScreen()
    }

    private func ended(_ which: Int) {
        guard which == turn, !isPaused else { return }
        time = 0 // Heard to the end: next time it begins again.
        remember()
        if stopsAtEnd {
            isPaused = true
            chain.engine.pause()
            tellLockScreen()
            return slept()
        }
        if repeats == .one { return play(from: 0) }
        if place + 1 < order.count || repeats == .all {
            next()
            if turn != which { return } // Else the files after it are gone, and it ends here.
        }
        isPaused = true
        chain.engine.pause()
        tellLockScreen()
    }

    /// Exact, also while the app is not on screen and `time` is not kept up to date.
    private var now: Double {
        guard !isPaused, let last = chain.song.lastRenderTime, let played = chain.song.playerTime(forNodeTime: last) else { return isPaused ? time : lastNow }
        return min(begin + max(0, Double(played.sampleTime) / played.sampleRate), song?.length ?? .infinity)
    }

    private func tick() {
        clock?.cancel()
        clock = Task { [weak self] in
            var beats = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                guard let self, !self.isPaused, !Task.isCancelled else { return }
                self.lastNow = self.now
                beats += 1
                if beats % 60 == 0 { self.remember() } // Every 15 seconds, in case iOS closes the app.
                // Nobody sees it in the background, and redrawing costs battery.
                if UIApplication.shared.applicationState != .background { self.time = self.lastNow }
            }
        }
    }

    // MARK: Long recordings go on where you stopped

    func resumePoint(for song: Song) -> Double {
        let old = (UserDefaults.standard.dictionary(forKey: "songPlaces") as? [String: Double])?[song.id] ?? 0
        return song.length > 420 && old > 15 && old < song.length * 0.95 ? old : 0
    }
    private func remember() {
        guard let song, song.length > 420 else { return }
        var places = UserDefaults.standard.dictionary(forKey: "songPlaces") as? [String: Double] ?? [:]
        places[song.id] = now
        UserDefaults.standard.set(places, forKey: "songPlaces")
    }

    // MARK: Lock screen, calls and headphones

    private func tellLockScreen() {
        guard let song else { return }
        var facts: [String: Any] = [
            MPMediaItemPropertyTitle: song.title, MPMediaItemPropertyArtist: song.artist, MPMediaItemPropertyAlbumTitle: song.album,
            MPMediaItemPropertyPlaybackDuration: song.length, MPNowPlayingInfoPropertyElapsedPlaybackTime: now,
            MPNowPlayingInfoPropertyPlaybackRate: isPaused ? 0 : speed, MPNowPlayingInfoPropertyDefaultPlaybackRate: speed,
        ]
        if let image = UIImage(contentsOfFile: store.picture(of: song).path(percentEncoded: false)) {
            facts[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { @Sendable _ in image }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = facts
        MPNowPlayingInfoCenter.default().playbackState = isPaused ? .paused : .playing
    }

    private func dropButtons() {
        buttons.forEach { $0.0.removeTarget($0.1) }
        buttons = []
    }

    /// YouTube's page has lock-screen buttons of its own, and may clear them only a moment after a song took
    /// over. So ours are offered once more.
    private func takeButtonsAgain() {
        Task {
            for wait in [0.7, 2.5] {
                try? await Task.sleep(for: .seconds(wait))
                if song != nil { takeButtons(); tellLockScreen() }
            }
        }
    }

    private func takeButtons() {
        dropButtons()
        let center = MPRemoteCommandCenter.shared()
        func on(_ command: MPRemoteCommand, _ run: @escaping @MainActor (SongPlayer, MPRemoteCommandEvent) -> Void) {
            command.isEnabled = true
            buttons.append((command, command.addTarget { [weak self] event in
                MainActor.assumeIsolated {
                    guard let self, self.song != nil else { return .noActionableNowPlayingItem }
                    run(self, event)
                    return .success
                }
            }))
        }
        /// Only what would start the sound can have to wait.
        func waits(_ player: SongPlayer) -> Bool { player.isPaused && player.waitsForCall() }
        on(center.playCommand) { player, _ in if !waits(player) { player.resume() } }
        on(center.pauseCommand) { player, _ in player.pausedOutside(); player.pause() }
        on(center.togglePlayPauseCommand) { player, _ in if !waits(player) { player.togglePlay() } }
        on(center.nextTrackCommand) { player, _ in if !waits(player) { player.next() } }
        on(center.previousTrackCommand) { player, _ in if !waits(player) { player.previous() } }
        on(center.changePlaybackPositionCommand) { player, event in
            if let place = (event as? MPChangePlaybackPositionCommandEvent)?.positionTime { player.seek(to: place) }
        }
    }

    private func soundWasTaken() {
        guard !isPaused else { return }
        Timings.note("another app took the sound from your own music")
        pause()
        soundBreak.begin()
    }

    private func listen() {
        func on(_ name: Notification.Name, _ run: @escaping @MainActor (SongPlayer, [AnyHashable: Any]) -> Void) {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] news in
                MainActor.assumeIsolated { if let self { run(self, news.userInfo ?? [:]) } }
            })
        }
        soundBreak.goOn = { [weak self] _ in self?.resume() }
        // Since iOS 27 it says by itself when to go on. Before, it only passed on what the other app reported.
        if #available(iOS 27.0, *) {
            on(AVAudioSession.didBecomeInactiveNotification) { player, info in
                let news = info[AVAudioSession.deactivationContextKey] as? AVAudioSession.DeactivationContext
                if news?.source == .system { player.soundWasTaken() }
            }
            on(AVAudioSession.resumptionRecommendationNotification) { player, info in
                let news = info[AVAudioSession.resumptionContextKey] as? AVAudioSession.ResumptionContext
                if news?.recommendation == .shouldResume { player.soundBreak.isOver() }
            }
        }
        on(AVAudioSession.interruptionNotification) { player, info in
            let kind = (info[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init)
            if kind == .began { player.soundWasTaken() } else if kind == .ended {
                let options = AVAudioSession.InterruptionOptions(rawValue: info[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0)
                if options.contains(.shouldResume) { player.soundBreak.isOver() }
            }
        }
        // Headphones taken off: always silent, never on through the speaker.
        on(AVAudioSession.routeChangeNotification) { player, info in
            if info[AVAudioSessionRouteChangeReasonKey] as? UInt == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue { player.pause() }
        }
        // Other headphones can work at another rate; the engine stops for that and has to be started again.
        on(.AVAudioEngineConfigurationChange) { player, _ in
            if !player.isPaused && !player.chain.engine.isRunning { player.play(from: player.lastNow) }
        }
        on(UIApplication.willEnterForegroundNotification) { player, _ in player.time = player.now }
        on(UIApplication.didEnterBackgroundNotification) { player, _ in player.time = player.now; player.remember() }
    }
}
