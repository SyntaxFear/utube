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

    static var isOn: Bool {
        get { UserDefaults.standard.bool(forKey: "asksInTheCar") }
        set { UserDefaults.standard.set(newValue, forKey: "asksInTheCar") }
    }

    func start() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        // They open the app: only then may the sound start, whatever played last.
        center.setNotificationCategories([UNNotificationCategory(identifier: "car", actions: [
            UNNotificationAction(identifier: Answer.goOn.rawValue, title: "Continue", options: .foreground, icon: .init(systemImageName: "play.fill")),
            UNNotificationAction(identifier: Answer.again.rawValue, title: "Start again", options: .foreground, icon: .init(systemImageName: "backward.end.fill")),
            UNNotificationAction(identifier: Answer.cancel.rawValue, title: "Not now", icon: .init(systemImageName: "xmark")),
        ], intentIdentifiers: [])])
        watcher = NotificationCenter.default.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { news in
            let reason = (news.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt).flatMap(AVAudioSession.RouteChangeReason.init)
            let isCar = AVAudioSession.sharedInstance().currentRoute.outputs.contains { $0.portType == .carAudio }
            guard reason == .newDeviceAvailable, isCar else { return }
            MainActor.assumeIsolated { InTheCar.shared.ask() }
        }
    }

