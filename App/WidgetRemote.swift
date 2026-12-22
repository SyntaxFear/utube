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
