import AVFoundation
import MediaPlayer
import UIKit

/// The music buttons in the car, on the lock screen, on headphones and in Control Center while YouTube is paused.
///
/// While a video plays, they belong to YouTube's page. But soon after a pause iOS puts that page to sleep, and never
/// wakes it for a button: Play then did nothing until the app was opened. An app of its own it does wake. So after a
/// pause away from the app, the app takes the buttons over, and gives them back when the page plays again.
@MainActor class PausedCard {
    enum Press: Equatable { case play, pause, next, previous, seek(Double) }
    struct Facts: Equatable { var title = "", artist = "", length = 0.0, position = 0.0, speed = 1.0; var picture: Data? }

    var pressed: (Press) -> Void = { _ in }
    private(set) var isOurs = false
    private var buttons: [(MPRemoteCommand, Any)] = []
    private var pause: Task<Void, Never>?
    private var last = Facts()

    /// iOS gives the buttons to who made the last sound, so half a second of silence is played.
    func take(_ facts: Facts) {
        if !isOurs { takeButtons() }
        isOurs = true
        last = facts
        let isOn = playSilence()
        Timings.note("the app has the buttons\(isOn ? "" : ", but no sound")")
        show(facts, isPlaying: true)
        endSilence(after: 0.5)
    }
    private func endSilence(after seconds: Double) {
        pause?.cancel()
        pause = Task {
            let awake = UIApplication.shared.beginBackgroundTask()
            defer { UIApplication.shared.endBackgroundTask(awake) }
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            silence?.pause()
            if isOurs { show(last, isPlaying: false) }
        }
    }

    /// Only the buttons, for an app that iOS started again because of one of them.
    func standBy(_ facts: Facts) {
        guard !isOurs else { return }
        takeButtons()
        isOurs = true
        last = facts
        show(facts, isPlaying: false)
    }

    /// Play was pressed: sound from the first moment on, so that iOS keeps the app awake until the video plays.
    @discardableResult func playSilence() -> Bool {
        pause?.cancel()
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            Timings.note("iOS refused the sound: \((error as NSError).code)")
            return false
        }
        guard silence?.play() == true else { return false }
        endSilence(after: 45) // Nothing came: don't keep the phone awake for nothing.
        return true
    }

    func give() {
        pause?.cancel()
        silence?.pause()
        guard isOurs else { return }
        isOurs = false
        buttons.forEach { $0.0.removeTarget($0.1) }
        buttons = []
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    private func show(_ facts: Facts, isPlaying: Bool) {
        var card: [String: Any] = [
            MPMediaItemPropertyTitle: facts.title, MPMediaItemPropertyArtist: facts.artist, MPMediaItemPropertyPlaybackDuration: facts.length,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: facts.position, MPNowPlayingInfoPropertyDefaultPlaybackRate: facts.speed,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? facts.speed : 0,
        ]
        if let data = facts.picture, let image = UIImage(data: data) {
            card[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { @Sendable _ in image }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = card
        MPNowPlayingInfoCenter.default().playbackState = isPlaying ? .playing : .paused
    }

    private func takeButtons() {
        let center = MPRemoteCommandCenter.shared()
        func on(_ command: MPRemoteCommand, _ press: @escaping (MPRemoteCommandEvent) -> Press) {
            command.isEnabled = true
            buttons.append((command, command.addTarget { [weak self] event in
                let press = press(event)
                MainActor.assumeIsolated { self?.pressed(press) }
                return .success
            }))
        }
        on(center.playCommand) { _ in .play }
        on(center.pauseCommand) { _ in .pause }
        on(center.togglePlayPauseCommand) { _ in .play }
        on(center.nextTrackCommand) { _ in .next }
        on(center.previousTrackCommand) { _ in .previous }
        on(center.changePlaybackPositionCommand) { .seek(($0 as? MPChangePlaybackPositionCommandEvent)?.positionTime ?? 0) }
    }

    /// One second of nothing, again and again.
    private lazy var silence: AVAudioPlayer? = {
        let bytes: UInt32 = 88200
        var wav = Data("RIFF".utf8)
        func add(_ value: UInt32, _ size: Int) { withUnsafeBytes(of: value.littleEndian) { wav.append(contentsOf: $0.prefix(size)) } }
        add(36 + bytes, 4)
        wav.append(Data("WAVEfmt ".utf8))
        add(16, 4); add(1, 2); add(1, 2); add(44100, 4); add(bytes, 4); add(2, 2); add(16, 2)
        wav.append(Data("data".utf8))
        add(bytes, 4)
        wav.append(Data(count: Int(bytes)))
        let player = try? AVAudioPlayer(data: wav)
        player?.numberOfLoops = -1
        return player
    }()
}
