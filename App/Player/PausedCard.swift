import AVFoundation
import MediaPlayer
import UIKit

/// The music buttons in the car, on the lock screen, on headphones and in Control Center while YouTube is paused.
///
/// While a video plays, they belong to YouTube's page. But soon after a pause iOS puts that page to sleep, and never
/// wakes it for a button: Play then did nothing until the app was opened. An app of its own it does wake. So after a
/// pause away from the app, the app takes the buttons over, and gives them back when the page is to play again.
///
/// What iOS allows was measured on an iPhone (iOS 27):
/// - It gives the buttons to who made the last sound. So half a second of silence is played.
/// - Away from the app it refuses a first sound of the app's own (560557684). It allows one if the app already shared
///   the page's sound before (`share`), and right after a press on a button.
/// - As long as the app has the sound for itself, the page can't start another video. So it is only shared then.
@MainActor class PausedCard {
    enum Press: Equatable { case play, pause, next, previous, seek(Double) }
    struct Facts: Equatable { var title = "", artist = "", length = 0.0, position = 0.0, speed = 1.0; var picture: Data? }

    var pressed: (Press) -> Void = { _ in }
    /// Exchanged in tests.
    var othersPlay: () -> Bool = { AVAudioSession.sharedInstance().isOtherAudioPlaying }
    private(set) var isOurs = false
    private var isShared = false
    private var isSilencing = false
    private var isHolding = false
    private var hasBeenRefused = false
    private var buttons: [(MPRemoteCommand, Any)] = []
    private var task: Task<Void, Never>?
    private var last = Facts()

    /// Paused away from the app.
    func take(_ facts: Facts) {
        guard !isHolding else { return } // On the phone: the app must not take the sound for itself.
        if !isOurs { takeButtons() }
        isOurs = true
        last = facts
        show(facts, isPlaying: false)
        task?.cancel()
        task = Task {
            let awake = UIApplication.shared.beginBackgroundTask()
            defer { UIApplication.shared.endBackgroundTask(awake) }
            // The page may need a moment to let go of the sound.
            for wait in [0.2, 0.5, 1, 2, 3, 4] {
                try? await Task.sleep(for: .seconds(wait))
                guard !Task.isCancelled, isOurs, !isHolding else { return }
                if othersPlay() { continue } // Its sound and its buttons stay with it.
                guard haveSound(), silence?.play() == true else { continue }
                Timings.note("the app has the buttons")
                show(last, isPlaying: true)
                try? await Task.sleep(for: .milliseconds(500))
                if !isSilencing && !isHolding { silence?.pause() }
                guard !Task.isCancelled, isOurs else { return } // The page plays again meanwhile.
                return show(last, isPlaying: false)
            }
            Timings.note("the page kept the buttons")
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

    /// The page is to play. Said before it does: news from here that comes later would tell iOS that nothing plays.
    func give() {
        guard isOurs else { return }
        isOurs = false
        buttons.forEach { $0.0.removeTarget($0.1) }
        buttons = []
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        MPNowPlayingInfoCenter.default().playbackState = .unknown
    }

    /// Play was pressed: sound at once, so that iOS lets the app and its page wake up.
    @discardableResult func playSilence() -> Bool {
        task?.cancel()
        guard haveSound(), silence?.play() == true else { return false }
        isSilencing = true
        return true
    }

    /// The page is awake, or it plays: the sound is its own again, and the app only stays beside it.
    func share() {
        endSilence()
        guard !isShared else { return }
        isShared = true
        do { try mix() } catch { Timings.note("the sound could not be shared: \((error as NSError).code)") }
    }
    private func mix() throws {
        try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: .mixWithOthers)
        try AVAudioSession.sharedInstance().setActive(true)
    }

    /// The music waits for the end of a call. A silence beside the call keeps the app awake until then, and takes
    /// nothing away from it. Said again and again, because a second call can stop the silence.
    func hold() -> Bool {
        if isHolding && silence?.isPlaying == true { return true }
        do {
            try mix()
            isShared = true
            isHolding = silence?.play() == true
        } catch {
            if !hasBeenRefused { Timings.note("the app can't stay awake during the call: \((error as NSError).code)") }
            (hasBeenRefused, isHolding) = (true, false)
        }
        return isHolding
    }
    func endHold() {
        hasBeenRefused = false
        guard isHolding else { return }
        (isHolding, isShared) = (false, false)
        if !isSilencing { silence?.pause() }
    }

    /// Your own music takes over and has its own way with the sound.
    func forget() {
        task?.cancel()
        endSilence()
        (isShared, isHolding) = (false, false)
        give()
    }
    private func endSilence() {
        guard isSilencing else { return }
        isSilencing = false
        silence?.pause()
    }

    private func haveSound() -> Bool {
        isShared = false
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            return true
        } catch {
            Timings.note("iOS refused the sound: \((error as NSError).code)")
            return false
        }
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
