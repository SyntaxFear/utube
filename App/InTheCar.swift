import AppIntents
import AVFoundation
import UserNotifications

/// Asks whether to go on with the music when the iPhone connects to CarPlay.
/// iOS doesn't wake an app for that. So the app notices it by itself only while it runs; otherwise a
/// Shortcuts automation ("When CarPlay connects") runs `AskInTheCar`.
@MainActor final class InTheCar: NSObject, UNUserNotificationCenterDelegate {
    enum Answer: String, CaseIterable { case goOn, again, cancel }
    static let shared = InTheCar()

    var isPlaying: () -> Bool = { false }
    var answered: (Answer) -> Void = { _ in }
    private(set) var lastAsked = Date.distantPast
    private var watcher: NSObjectProtocol?
    /// The question itself, exchanged in tests.
    var show: (Latest) -> Void = InTheCar.notify

