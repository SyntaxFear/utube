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

    /// Not while something plays, because that simply goes on in the car, and only once per drive off.
    func ask(now: Date = .now) {
        guard Self.isOn, !isPlaying(), now.timeIntervalSince(lastAsked) > 60, let last = Latest.load() else { return }
        lastAsked = now
        show(last)
    }

    static func allow() async -> Bool { (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false }

    private static func notify(_ last: Latest) {
        let question = UNMutableNotificationContent()
        question.title = "Continue in the car?"
        question.body = [last.title, last.subtitle].filter { !$0.isEmpty }.joined(separator: " · ")
        question.categoryIdentifier = "car"
        question.interruptionLevel = .active
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "car", content: question, trigger: nil))
    }

    // With completion handlers on purpose: the async forms answer iOS from another thread, and iOS then stops the app.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) { done([.banner, .list]) }
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler done: @escaping () -> Void) {
        let choice = response.actionIdentifier
        MainActor.assumeIsolated {
            // A tap on the question itself means Continue.
            if choice != UNNotificationDismissActionIdentifier { answered(Answer(rawValue: choice) ?? .goOn) }
        }
        done()
    }
}

/// For the automation in Shortcuts.
struct AskInTheCar: AppIntent {
    static let title: LocalizedStringResource = "Ask to Continue in the Car"
    static let description = IntentDescription("Asks if your last video or song should go on. For an automation that runs when CarPlay connects.")
    @MainActor func perform() async throws -> some IntentResult {
        InTheCar.shared.ask()
        return .result()
    }
}
