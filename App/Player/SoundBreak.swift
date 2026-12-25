import AVFoundation
import CallKit
import UIKit

/// Another app, a call or Siri took the sound. This finds out when that is over, and goes on with the music.
///
/// iOS says so only when the other app reports that it is done, and many never do. So besides iOS's word it also
/// counts that the other app went quiet, for as long as iOS lets this app watch, and that you come back to this app.
@MainActor final class SoundBreak {
    /// After a longer break nobody expects sound to start by itself any more.
    static let longest: TimeInterval = 900
    var goOn: () -> Void = {}
    private(set) var began: Date?
    private var watch: Task<Void, Never>?
    private var observer: NSObjectProtocol?

    /// Exchanged in tests.
    var othersPlay: () -> Bool = { AVAudioSession.sharedInstance().isOtherAudioPlaying }
    var isCalling: () -> Bool = { calls.calls.contains { !$0.hasEnded } }
    var beat = Duration.milliseconds(500)
    private static let calls = CXCallObserver()

    init() {
        observer = NotificationCenter.default.addObserver(forName: UIScene.didActivateNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.cameBack() }
        }
    }
    deinit { if let observer { NotificationCenter.default.removeObserver(observer) } }

    func begin(now: Date = .now) {
        guard began == nil else { return }
        began = now
        look(times: 56, quiet: 6, mustHearOne: true) // Just under the half minute iOS gives.
    }
    /// The music plays again, or you decided yourself.
    func end() {
        began = nil
        watch?.cancel()
    }
    /// iOS says that the other one is done.
    func isOver(_ why: String = "iOS says so") {
        guard let began else { return }
        end()
        Timings.note("going on after a break of \(Int(Date().timeIntervalSince(began))) s: \(why)")
        goOn()
    }
    func cameBack() {
        guard let began else { return }
        // Opened much later, the music waits for you to press Play.
        guard Date().timeIntervalSince(began) < Self.longest else { return end() }
        // The other app needs a moment to become quiet after you leave it.
        look(times: 8, quiet: 1, mustHearOne: false)
    }

    /// Goes on once the others were quiet a few times in a row. A short clip is often followed by another one.
    private func look(times: Int, quiet needed: Int, mustHearOne: Bool) {
        watch?.cancel()
        watch = Task {
            let awake = UIApplication.shared.beginBackgroundTask { self.watch?.cancel() }
            defer { UIApplication.shared.endBackgroundTask(awake) }
            var (quiet, heardOne) = (0, !mustHearOne)
            for _ in 0..<times {
                try? await Task.sleep(for: beat)
                guard !Task.isCancelled, began != nil else { return }
                if othersPlay() || isCalling() { (quiet, heardOne) = (0, true) } else { quiet += 1 }
                // Without having heard anyone, it may be Siri listening. Then iOS says when it is over.
                if heardOne && quiet >= needed { return isOver(mustHearOne ? "the other app is quiet" : "you came back") }
            }
        }
    }
}
