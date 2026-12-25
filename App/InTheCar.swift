import AppIntents
import AVFoundation
import UserNotifications

/// Goes on with the music when the iPhone connects to the car, or asks first.
/// iOS doesn't wake an app for that. So the app notices CarPlay by itself only while it runs; otherwise a Shortcuts
/// automation ("When CarPlay connects", or the car's Bluetooth) runs `AskInTheCar`.
@MainActor final class InTheCar: NSObject, UNUserNotificationCenterDelegate {
    enum Answer: String, CaseIterable { case goOn, again, cancel }
    enum Choice: String, CaseIterable { case off, ask, play }
    static let shared = InTheCar()

    var isPlaying: () -> Bool = { false }
    var answered: (Answer) -> Void = { _ in }
    /// Plays the last thing without the app on screen. False when that didn't work.
    var goOn: () async -> Bool = { false }
    private(set) var lastAsked = Date.distantPast
    private var watcher: NSObjectProtocol?
    /// The question itself, exchanged in tests.
    var show: (Latest) -> Void = InTheCar.notify

    static var choice: Choice {
        // Before there was a choice, it was only on or off.
        get { UserDefaults.standard.string(forKey: "inTheCar").flatMap(Choice.init) ?? (UserDefaults.standard.bool(forKey: "asksInTheCar") ? .ask : .off) }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "inTheCar") }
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
            Task { @MainActor in await InTheCar.shared.connected() }
        }
    }

    /// Not while something plays, because that simply goes on in the car, and only once per drive off.
    func connected(now: Date = .now) async {
        guard Self.choice != .off, !isPlaying(), now.timeIntervalSince(lastAsked) > 60, let last = Latest.load() else { return }
        lastAsked = now
        if Self.choice == .play {
            let worked = await goOn()
            Timings.note("in the car: \(worked ? "goes on" : "could not start, so it asks")")
            if worked { return }
        }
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
struct AskInTheCar: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Continue in the Car"
    static let description = IntentDescription("Goes on with your last video or song, or asks first, as chosen in UTube. For an automation that runs when CarPlay or the car's Bluetooth connects.")
    static let supportedModes: IntentModes = .background
    @MainActor func perform() async throws -> some IntentResult {
        await InTheCar.shared.connected()
        return .result()
    }
}
