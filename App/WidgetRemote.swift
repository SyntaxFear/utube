import UIKit

/// The app's side of the widget: does what its buttons say, and tells it what plays.
@MainActor final class WidgetRemote {
    static let speeds = [1, 1.25, 1.5, 2]
    private let player: Player, songs: SongPlayer, store: SongStore, saved: YouTubeOffline, library: Library, sleep: SleepTimer

    init(player: Player, songs: SongPlayer, store: SongStore, saved: YouTubeOffline, library: Library, sleep: SleepTimer) {
        (self.player, self.songs, self.store, self.saved, self.library, self.sleep) = (player, songs, store, saved, library, sleep)
    }

    /// Whatever is loaded plays on, or else the last thing you played. With the app on screen.
    func goOn(again: Bool = false) {
        if songs.song != nil {
            songs.isOpen = true
            if again { songs.seek(to: 0) }
            if songs.isPaused { songs.resume() }
        } else if player.video != nil {
            player.isOpen = true
            if again { player.seek(to: 0) }
            if player.isPaused { player.togglePlay() }
        } else if playLastSong() {
            songs.isOpen = true
            if again { songs.seek(to: 0) }
        } else if let last = library.watched.first { player.play(last.plain, at: again ? 0 : nil) }
    }

    /// Play in the car, on the lock screen or on headphones, after iOS had closed the app.
    func pressedWithNothingLoaded(_ press: PausedCard.Press) {
        if case .seek = press { return } // Moving the place is not Play.
        guard press != .pause, !player.waitsForCall() else { return }
        Timings.note("play pressed outside the app, nothing loaded")
        Task { if await !playLast(), player.soundBreak.began == nil { player.pause() } }
    }
    /// The last song or video, without the app on screen. False when that didn't work.
    func playLast() async -> Bool {
        if plays { return songs.song != nil ? true : await starts({ true }) }
        if songs.song != nil { songs.resume(); return !songs.isPaused }
        if player.video != nil {
            let time = player.time
            player.pressed(.play)
            return await starts({ [player] in player.time != time })
        }
        if playLastSong() { return !songs.isPaused }
        guard let last = library.watched.first else { return false }
        player.playFromOutside(last.plain)
        return await starts({ true }, within: 20)
    }

    private func playLastSong() -> Bool {
        guard Latest.load()?.kind == .song else { return false }
        if let last = store.lastPlayed { songs.play(last, in: store.songs) } else if let last = lastSaved { songs.play(last, in: saved.songs, from: saved) }
        return songs.song != nil // Its file may be gone.
    }
    private var lastSaved: Song? {
        let id = UserDefaults.standard.string(forKey: "lastSong")
        return saved.songs.first { $0.id == id }
    }
    /// Where Play goes on after iOS closed the app. Nil when what the note says can't be played any more.
    func place(of note: Latest) -> Double? {
        if note.kind == .song { return (store.lastPlayed ?? lastSaved).map { songs.resumePoint(for: $0) } }
        guard let last = library.watched.first, last.video.title == note.title else { return nil }
        return library.resumePoint(for: last.id)
    }

    /// iOS opens the app for a press only for a short while. Measured in the simulator: after 3.2 s it still did, after
    /// 4.2 s it refused (NSUserCancelledError), and then nothing at all happened.
    static let patience = 2.5

    /// A button on the widget. Answers only when the music really changed: right after the answer, iOS may
    /// put an app that makes no sound to sleep. False when only the open app can go on.
    func press(_ button: MusicButtons.Press) async -> Bool {
        let start = Date()
        let worked = await act(on: button)
        if worked { await LatestNote.finished() } // It may still load a picture, and opening the app can't wait for that.
        tell()
        Timings.note("widget \(Self.name(button)): \(worked ? "done" : "needs the app") after \(Timings.milliseconds(since: start)) ms")
        LatestNote.drawAgain()
        return worked
    }
    private static func name(_ button: MusicButtons.Press) -> String { if case .jump = button { "jump" } else { "\(button)" } }

    private func act(on button: MusicButtons.Press) async -> Bool {
        let giveUp = Date().addingTimeInterval(Self.patience)
        if songs.song == nil && player.video == nil {
            // iOS closed the app since then.
            if button == .sleep || button == .speed || button == .pause { return true }
            // Your own music the app can start by itself. A video needs the app on screen: on an iPhone, YouTube's page
            // never began one in an app that iOS had started only for the button.
            guard playLastSong() else { return false }
            if button == .play { return true }
        }
        switch button {
        case .sleep: sleep.set(sleep.choice == nil ? .minutes(30) : nil); return true
        case .speed: changeSpeed(); return true
        case .pause: pause(); return true
        default: break
        }
        if songs.song != nil {
            switch button {
            case .previous: songs.previous()
            case .play: if songs.isPaused || !songs.isRunning { songs.resume() }
            case .next: songs.next()
            case .back: songs.seek(to: songs.place(after: -15))
            case .ahead: songs.seek(to: songs.place(after: 15))
            case .jump(let name): if let song = songs.order.dropFirst(songs.place + 1).first(where: { $0.title == name }) { songs.jump(to: song) }
            case .sleep, .speed, .pause: break
            }
            return true
        }
        let (old, time, played) = (player.video?.id, player.time, plays && button != .play)
        var changed: () -> Bool = { true }
        switch button {
        case .previous:
            player.previous()
            changed = { [player] in player.video?.id != old || player.time < time || time < 1 }
        case .play:
            // The app can believe that it plays while nothing is heard: iOS put it to sleep while the video was
            // loading, or in the middle. Only a moving video counts.
            if plays, player.hasStarted, await moves() { return true }
            if player.waitsForCall() { return true }
            player.startOver()
            changed = { [player] in player.time != time }
        case .next:
            guard let new = player.upcoming.first else { return true }
            LatestNote.write(new) // At once; the video itself needs about a second.
            player.next()
            changed = { [player] in player.video?.id != old }
        case .jump(let name):
            guard let index = player.upcoming.firstIndex(where: { $0.title == name }) else { return true }
            LatestNote.write(player.upcoming[index])
            let new = player.upcoming[index]
            // Yours are in the queue; the others are YouTube's suggestions.
            if let place = player.queue.firstIndex(where: { $0.id == new.id }) { player.jump(to: place) } else { player.play(new, open: false) }
            changed = { [player] in player.video?.id != old }
        case .back: player.seek(to: time - 15); return true
        case .ahead: player.seek(to: time + 15); return true
        case .sleep, .speed, .pause: return true
        }
        let start = Task { await starts(changed, within: played ? 7 : giveUp.timeIntervalSinceNow) }
        // While it plays the app is awake anyway. The widget is drawn only after the answer, so answer at once.
        if played {
            Task {
                // It didn't come: the widget already shows its title, so it is told what is really there.
                if await !start.value, let video = player.video { LatestNote.write(video) }
                tell() // Previous may only have gone back to the start.
            }
            return true
        }
        if await start.value { return true }
        // It didn't start in the background. Paused, so that opening the app starts it. Unless a call came first.
        if player.soundBreak.began == nil { player.pause() }
        return false
    }

    /// Whether the video really goes on. The page says where it is a few times a second.
    private func moves() async -> Bool {
        let (time, end) = (player.time, Date().addingTimeInterval(0.8))
        while Date() < end {
            if player.time != time { return player.isHeard }
            try? await Task.sleep(for: .milliseconds(60))
        }
        return false
    }

    private func pause() {
        InTheCar.shared.callOff(because: "Pause on the widget")
        if songs.song != nil { return songs.pause() }
        if !player.isPaused || player.soundBreak.began != nil { player.pause() }
    }

    /// Keeps the app awake until the video plays.
    private func starts(_ changed: () -> Bool, within seconds: Double = 7) async -> Bool {
        let awake = UIApplication.shared.beginBackgroundTask()
        defer { UIApplication.shared.endBackgroundTask(awake) }
        let (end, old) = (Date().addingTimeInterval(seconds), player.soundBreak.began)
        while Date() < end {
            if changed() && player.hasStarted && !player.isPaused && !player.isWaiting { return true }
            // A call or another app came first.
            let new = player.soundBreak.began
            if player.problem != nil || (new != nil && new != old) { return false }
            try? await Task.sleep(for: .milliseconds(60))
        }
        return false
    }

    private func changeSpeed() {
        let now = songs.song != nil ? songs.speed : player.options.speed
        let new = Self.speeds.first { $0 > now + 0.01 } ?? 1
        if songs.song != nil { songs.speed = new } else { player.setSpeed(new) }
    }

    var plays: Bool {
        songs.song != nil ? !songs.isPaused : player.video != nil && !player.isPaused && !player.isFinished && player.problem == nil
    }

    /// Whoever changes it, here, on the lock screen or on the headphones: the widget shows it.
    func watch() {
        withObservationTracking {
            _ = (plays, next, player.length, player.hasStarted, player.isWaiting, player.jumps, songs.jumps, songs.song, songs.speed, player.options.speed, sleep.choice)
        } onChange: {
            Task { @MainActor in self.tell(); self.watch() }
        }
    }
    private var next: [String]? {
        if songs.song != nil { return songs.order.dropFirst(songs.place + 1).prefix(5).map(\.title) }
        return player.video == nil ? nil : player.upcoming.prefix(5).map(\.title)
    }
    func tell() {
        // A video that never started, so its title was never noted.
        if songs.song == nil, let video = player.video, !plays, !video.title.isEmpty, Latest.load()?.title != video.title { return LatestNote.write(video) }
        LatestNote.set(facts)
    }
    /// Something that was only just asked for has no place in time yet.
    func facts(for title: String) -> LatestNote.Facts {
        var facts = facts
        if facts.title != title { (facts.position, facts.length) = (0, 0) }
        return facts
    }
    private var facts: LatestNote.Facts {
        var facts = LatestNote.Facts(isPlaying: plays, sleeps: sleep.choice != nil)
        facts.next = next
        facts.title = songs.song?.title ?? player.video?.title
        if let song = songs.song {
            (facts.position, facts.length, facts.speed) = (songs.place(after: 0), song.length, songs.speed)
        } else if player.video != nil {
            facts.isLive = player.isLive
            facts.speed = player.options.speed
            // Before it is heard, its bar would already move.
            if !player.isLive && player.hasStarted { (facts.position, facts.length) = (player.time, player.length) }
        } else { facts.goesOnAt = Latest.load().flatMap { place(of: $0) } }
        return facts
    }
}
