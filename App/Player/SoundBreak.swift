import AVFoundation
import CallKit
import UIKit

/// Another app, a call or Siri took the sound. This finds out when that is over, and goes on with the music.
///
/// iOS says so only when the other app reports that it is done, and many never do. But measured on an iPhone, it does
/// wake this app for a moment when the other one is left. So being woken counts too, and that the other app went
/// quiet while this one is still awake, and that you come back to this app.
@MainActor final class SoundBreak {
    /// After a longer break nobody expects sound to start by itself any more.
    static let longest: TimeInterval = 900
    /// Gets when the break began. If the other app still holds the sound, `begin` with that waits on.
    var goOn: (Date) -> Void = { _ in }
    private(set) var began: Date?
    private var watch: Task<Void, Never>?
    private var observer: NSObjectProtocol?

    /// Exchanged in tests.
    var othersPlay: () -> Bool = { AVAudioSession.sharedInstance().isOtherAudioPlaying }
    var isCalling: () -> Bool = { calls.calls.contains { !$0.hasEnded } }
    var beat = Duration.milliseconds(500)
    var isAsleep: (Date) -> Bool = { Date().timeIntervalSince($0) > 3 }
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
        goOn(began)
    }
    func cameBack() {
        guard let began else { return }
        // Opened much later, the music waits for you to press Play.
        guard Date().timeIntervalSince(began) < Self.longest else { return end() }
        // The other app needs a moment to become quiet after you leave it.
        look(times: 8, quiet: 1, mustHearOne: false)
    }

    /// The first half minute the app is awake. After that it sleeps in the middle of this, until iOS wakes it.
    private func look(times: Int, quiet needed: Int, mustHearOne: Bool) {
        watch?.cancel()
        watch = Task {
            var (left, quiet, heardOne, wasAsleep) = (times, 0, !mustHearOne, false)
            var awake = stayAwake()
            defer { UIApplication.shared.endBackgroundTask(awake) }
            while let began, Date().timeIntervalSince(began) < Self.longest {
                let before = Date()
                try? await Task.sleep(for: beat)
                guard !Task.isCancelled, self.began != nil else { return }
                if isAsleep(before) {
                    // Awake again, and that lasts only a moment, unless it is asked for.
                    (left, wasAsleep, heardOne) = (times, true, true)
                    UIApplication.shared.endBackgroundTask(awake)
                    awake = stayAwake()
                }
                if othersPlay() || isCalling() { (quiet, heardOne) = (0, true) } else { quiet += 1 }
                // Without having heard anyone, it may be Siri listening. Then iOS says when it is over.
                // A short clip is often followed by another one, so it has to stay quiet for a while.
                if heardOne && quiet >= (wasAsleep ? 1 : needed) {
                    return isOver(!mustHearOne ? "you came back" : wasAsleep ? "iOS woke the app" : "the other app is quiet")
                }
                left -= 1
                if left == 0 {
                    guard mustHearOne else { return }
                    UIApplication.shared.endBackgroundTask(awake) // From here on it may sleep.
                    awake = .invalid
                }
            }
        }
    }
    private func stayAwake() -> UIBackgroundTaskIdentifier {
        var task = UIBackgroundTaskIdentifier.invalid
        task = UIApplication.shared.beginBackgroundTask { UIApplication.shared.endBackgroundTask(task) }
        return task
    }
}
