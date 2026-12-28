import AVFoundation
import CallKit
import UIKit

/// Whether you are on the phone. Also with FaceTime, WhatsApp and others that use iOS's call screen, and a call that
/// only rings counts too.
@MainActor enum PhoneCalls {
    private static let observer = CXCallObserver()
    static var isOn: Bool {
        #if DEBUG
        if TestSupport.pretendsCall { return true }
        #endif
        return observer.calls.contains { !$0.hasEnded }
    }
}

/// Another app, a call or Siri took the sound. This finds out when that is over, and goes on with the music.
///
/// iOS says so only when the other app reports that it is done, and many never do. But measured on an iPhone, it does
/// wake this app for a moment when the other one is left. So being woken counts too, and that the other app went
/// quiet while this one is still awake, and that you come back to this app.
@MainActor final class SoundBreak {
    /// After a longer break nobody expects sound to start by itself any more. A call counts from its end.
    static let longest: TimeInterval = 900
    private var since = Date.distantPast
    private var isTooLate: Bool { Date().timeIntervalSince(since) > Self.longest }
    /// Gets when the break began. If the other app still holds the sound, `begin` with that waits on.
    var goOn: (Date) -> Void = { _ in }
    private(set) var began: Date?
    private var watch: Task<Void, Never>?
    private var observer: NSObjectProtocol?

    /// Exchanged in tests.
    var othersPlay: () -> Bool = { AVAudioSession.sharedInstance().isOtherAudioPlaying }
    var isCalling: () -> Bool = { PhoneCalls.isOn }
    var beat = Duration.milliseconds(500)
    var isAsleep: (Date) -> Bool = { Date().timeIntervalSince($0) > 3 }

    init() {
        observer = NotificationCenter.default.addObserver(forName: UIScene.didActivateNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.cameBack() }
        }
    }
    deinit { if let observer { NotificationCenter.default.removeObserver(observer) } }

    func begin(now: Date = .now) {
        guard began == nil else { return }
        (began, since) = (now, isCalling() ? .now : now)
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
        // Another call is on, or this one ends a moment later. This may be the only news, so it must not get lost.
        if isCalling() { return look(times: 56, quiet: 2, mustHearOne: true) }
        end()
        Timings.note("going on after a break of \(Int(Date().timeIntervalSince(began))) s: \(why)")
        goOn(began)
    }
    func cameBack() {
        guard began != nil else { return }
        // Opened much later, the music waits for you to press Play.
        guard isCalling() || !isTooLate else { return end() }
        // The other app needs a moment to become quiet after you leave it.
        look(times: 8, quiet: 1, mustHearOne: false)
    }

    /// The first half minute the app is awake. After that it sleeps in the middle of this, until iOS wakes it.
    private func look(times: Int, quiet needed: Int, mustHearOne: Bool) {
        watch?.cancel()
        let hearsOne = !mustHearOne || isCalling() // Asked now: the call can end before the first look.
        watch = Task {
            var (left, quiet, heardOne, wasAsleep) = (times, 0, hearsOne, false)
            var awake = Self.stayAwake()
            defer { UIApplication.shared.endBackgroundTask(awake) }
            while began != nil && !isTooLate {
                let (before, wasCalling) = (Date(), isCalling())
                try? await Task.sleep(for: beat)
                guard !Task.isCancelled, self.began != nil else { return }
                if isAsleep(before) {
                    // Asleep for longer than anyone waits for the music. A call counts from its end, which it slept through.
                    if wasCalling { since = .now }
                    if isTooLate { return end() }
                    // Awake again, and that lasts only a moment, unless it is asked for.
                    (left, wasAsleep, heardOne) = (times, true, true)
                    UIApplication.shared.endBackgroundTask(awake)
                    awake = Self.stayAwake()
                }
                if isCalling() {
                    since = .now
                    if !mustHearOne { left = times } // You opened the app during the call: it watches until the end.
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
            if !Task.isCancelled && isTooLate { end() }
        }
    }
    /// Asks iOS for about half a minute.
    static func stayAwake() -> UIBackgroundTaskIdentifier {
        var task = UIBackgroundTaskIdentifier.invalid
        task = UIApplication.shared.beginBackgroundTask { UIApplication.shared.endBackgroundTask(task) }
        return task
    }
}
