import AppIntents
import AVFoundation
import UIKit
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
    /// Keeps the app awake without a sound. False when iOS doesn't allow it.
    var hold: () -> Bool = { false }
    var letGo: () -> Void = {}
    /// A start that a call came before is called off, so it doesn't happen in the middle of the call.
    var callOff: () -> Void = {}
    private(set) var lastAsked = Date.distantPast
    private var watcher: NSObjectProtocol?
    private var waiting: Task<Void, Never>?
    /// You pressed Play, so it plays after the call, whatever you chose for the car.
    private var isPressed = false
    private var isCalledOff = false

    // Exchanged in tests.
    var isCalling: () -> Bool = { PhoneCalls.isOn }
    /// Music or a podcast of another app. The first alone is also true for a short voice, such as directions.
    var othersPlay: () -> Bool = { AVAudioSession.sharedInstance().isOtherAudioPlaying && AVAudioSession.sharedInstance().secondaryAudioShouldBeSilencedHint }
    /// Where the sound goes, apart from the phone itself.
    var places: () -> Set<String> = InTheCar.placesNow
    var show: (Latest) -> Void = InTheCar.notify
    var beat = Duration.milliseconds(500)
    /// When the app can't stay awake, it asks before iOS puts it to sleep.
    var asksAfter: TimeInterval = 20
    var longest: TimeInterval = 7200

    static var choice: Choice {
        // Before there was a choice, it was only on or off.
        get { UserDefaults.standard.string(forKey: "inTheCar").flatMap(Choice.init) ?? (UserDefaults.standard.bool(forKey: "asksInTheCar") ? .ask : .off) }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "inTheCar") }
    }

    func start() {
        _ = PhoneCalls.isOn // From now on iOS tells about calls.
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
        guard Self.choice != .off, waiting == nil, !isPlaying(), now.timeIntervalSince(lastAsked) > 60, Latest.load() != nil else { return }
        lastAsked = now
        // If iOS started the app only for this, it hears about a call a moment later.
        try? await Task.sleep(for: beat)
        var others = 0
        while others < 4, !isCalling(), othersPlay() { others += 1; try? await Task.sleep(for: beat) }
        if isCalling() { return waitForTheCall() }
        if others == 4 { return Timings.note("in the car: another app plays") }
        if await !begin(tries: 1) { waitForTheCall() }
    }

    /// Play, Next or Previous was pressed outside the app while you are on the phone. Many cars press Play by themselves when they connect.
    /// True when the music waits for the end of the call.
    func pressedInACall() -> Bool {
        guard isCalling(), !places().isEmpty else { return false }
        (isPressed, isCalledOff) = (true, false)
        waitForTheCall()
        return true
    }
    /// Pause takes back the Play that you pressed during the call.
    func callOff(because why: String) {
        guard waiting != nil, isPressed else { return }
        Timings.note("in the car: nothing plays after the call (\(why))")
        isCalledOff = true
    }

    /// False when a call came in between. Right after a call, iOS can refuse the first start.
    private func begin(tries: Int) async -> Bool {
        if isPressed || Self.choice == .play {
            for turn in 1...tries {
                let worked = await goOn()
                Timings.note("in the car: \(worked ? "goes on" : "could not start"), try \(turn)")
                if worked { return true }
                if isCalling() { callOff(); return false }
                if turn == tries { break }
                for _ in 0..<6 { _ = hold(); try? await Task.sleep(for: beat) }
            }
        }
        if let last = Latest.load() { show(last) }
        return true
    }

    private func waitForTheCall() {
        guard waiting == nil else { return }
        Timings.note("in the car: waits for the end of a call")
        waiting = Task {
            let awake = SoundBreak.stayAwake()
            repeat { guard await callIsOver() else { break } } while await !begin(tries: 3)
            letGo()
            UIApplication.shared.endBackgroundTask(awake)
            (waiting, isPressed, isCalledOff) = (nil, false, false)
        }
    }

    /// Waits until nobody is on the phone and the sound goes to the car again. False when nothing is to play any more.
    private func callIsOver() async -> Bool {
        let began = Date()
        var (car, beats, quiet, others, hasAsked) = (Set<String>(), 0, 0, 0, false)
        while Date().timeIntervalSince(began) < longest {
            if !hold(), !hasAsked, Date().timeIntervalSince(began) > asksAfter, let last = Latest.load() { hasAsked = true; show(last) }
            // The car can take a few seconds to take over the call.
            if beats < 20 { car.formUnion(places()) }
            try? await Task.sleep(for: beat)
            beats += 1
            if isPlaying() || isCalledOff || (Self.choice == .off && !isPressed) { return false }
            if isCalling() { quiet = 0; continue }
            quiet += 1
            // Another call can follow at once, and the sound needs a moment to come back to the car. Music that the call
            // interrupted goes on by itself in that time, so the question waits longer.
            if quiet < (isPressed || Self.choice == .play ? 4 : 8) { continue }
            if othersPlay() {
                others += 1
                if others < 40 { continue }
                Timings.note("in the car: another app plays after the call")
                return false
            }
            let here = places()
            if here.contains(Self.carPlay) || !(car.isEmpty ? here : here.intersection(car)).isEmpty { return true }
            if quiet - others > 16 { Timings.note("the call is over, but not in the car any more"); return false }
        }
        return false
    }

    static let carPlay = "CarPlay"
    static func placesNow() -> Set<String> {
        #if DEBUG
        if TestSupport.pretendsCar { return [carPlay] }
        #endif
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs.filter { ![.builtInSpeaker, .builtInReceiver].contains($0.portType) }
        return Set(outputs.map { $0.portType == .carAudio ? carPlay : $0.portName })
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
