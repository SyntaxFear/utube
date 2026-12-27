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
        if let last = store.lastPlayed { songs.play(last, in: store.songs); return true }
        let id = UserDefaults.standard.string(forKey: "lastSong")
        guard let last = saved.songs.first(where: { $0.id == id }) else { return false }
        songs.play(last, in: saved.songs, from: saved)
        return true
    }

    /// A button on the widget. Answers only when the music really changed: right after the answer, iOS may
    /// put an app that makes no sound to sleep. False when only the open app can go on.
    func press(_ button: MusicButtons.Press) async -> Bool {
        let start = Date()
        let worked = await act(on: button)
        await LatestNote.finished()
        tell()
        Timings.note("widget \(Self.name(button)): \(worked ? "done" : "needs the app") after \(Timings.milliseconds(since: start)) ms")
        LatestNote.drawAgain()
        return worked
    }
    private static func name(_ button: MusicButtons.Press) -> String { if case .jump = button { "jump" } else { "\(button)" } }

    private func act(on button: MusicButtons.Press) async -> Bool {
        if songs.song == nil && player.video == nil {
            // iOS closed the app since then.
            if button == .sleep || button == .speed { return true }
            guard await playLast() else { return false }
            if button == .playPause { return true }
        }
        switch button {
        case .sleep: sleep.set(sleep.choice == nil ? .minutes(30) : nil); return true
        case .speed: changeSpeed(); return true
        default: break
        }
        if songs.song != nil {
            switch button {
            case .previous: songs.previous()
            case .playPause: songs.togglePlay()
            case .next: songs.next()
            case .back: songs.seek(to: songs.place(after: -15))
            case .ahead: songs.seek(to: songs.place(after: 15))
            case .jump(let name): if let song = songs.order.dropFirst(songs.place + 1).first(where: { $0.title == name }) { songs.jump(to: song) }
            case .sleep, .speed: break
            }
            return true
        }
        let (old, time, played) = (player.video?.id, player.time, plays)
        var changed: () -> Bool = { true }
        switch button {
        case .previous:
            player.previous()
            changed = { [player] in player.video?.id != old || player.time < time || time < 1 }
        case .playPause:
            if player.isPaused { player.pressed(.play) } else { player.togglePlay() }
            if player.isPaused { return true }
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
        case .sleep, .speed: return true
        }
        let start = Task { await starts(changed) }
        // While it plays the app is awake anyway. The widget is drawn only after the answer, so answer at once.
        if played {
            Task { _ = await start.value; tell() } // Previous may only have gone back to the start.
            return true
        }
        if await start.value { return true }
        // It didn't start in the background. Paused, so that opening the app starts it. Unless a call came first.
        if player.soundBreak.began == nil { player.pause() }
        return false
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
            _ = (plays, next, player.length, player.hasStarted, songs.song, songs.speed, player.options.speed, sleep.choice)
        } onChange: {
            Task { @MainActor in self.tell(); self.watch() }
        }
    }
    private var next: [String]? {
        if songs.song != nil { return songs.order.dropFirst(songs.place + 1).prefix(5).map(\.title) }
        return player.video == nil ? nil : player.upcoming.prefix(5).map(\.title)
    }
    private func tell() { LatestNote.set(facts) }
    /// Something that was only just asked for has no place in time yet.
    func facts(for title: String) -> LatestNote.Facts {
        var facts = facts
        if (songs.song?.title ?? player.video?.title) != title { (facts.position, facts.length) = (0, 0) }
        return facts
    }
    private var facts: LatestNote.Facts {
        var facts = LatestNote.Facts(isPlaying: plays, sleeps: sleep.choice != nil)
        facts.next = next
        if let song = songs.song {
            (facts.position, facts.length, facts.speed) = (songs.place(after: 0), song.length, songs.speed)
        } else if player.video != nil, !player.isLive {
            (facts.position, facts.length, facts.speed) = (player.time, player.length, player.options.speed)
        }
        return facts
    }
}
