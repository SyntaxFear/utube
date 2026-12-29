import AppIntents

/// The buttons on the widget. iOS runs these inside the app itself, also while it is in the background,
/// so the music changes without the app opening.
@MainActor enum MusicButtons {
    enum Press: Sendable, Equatable { case previous, play, pause, next, back, ahead, sleep, speed, jump(String) }
    /// Set by the app. False: this can only go on with the app on screen.
    static var press: (Press) async -> Bool = { _ in true }
    static var open: () -> Void = {}
    /// iOS would not open the app.
    static var refused: (Error) -> Void = { _ in }
}

extension AudioPlaybackIntent {
    @MainActor func run(_ press: MusicButtons.Press) async throws -> some IntentResult {
        if await !MusicButtons.press(press) {
            do { try await continueInForeground(alwaysConfirm: false) } catch {
                MusicButtons.refused(error)
                throw error
            }
            MusicButtons.open()
        }
        return .result()
    }
}

// `supportedModes` is written out in each one on purpose: iOS reads it when the app is built, and
// doesn't find it in a shared extension.
struct PreviousButton: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Previous"
    static let isDiscoverable = false
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]
    @MainActor func perform() async throws -> some IntentResult { try await run(.previous) }
}
struct PlayPauseButton: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Play or pause"
    static let isDiscoverable = false
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]
    /// What the button showed. The widget can be behind, and Pause must never start the music.
    @Parameter(title: "Play") var plays: Bool
    init() {}
    init(plays: Bool) { self.plays = plays }
    @MainActor func perform() async throws -> some IntentResult { try await run(plays ? .play : .pause) }
}
struct NextButton: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Next"
    static let isDiscoverable = false
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]
    @MainActor func perform() async throws -> some IntentResult { try await run(.next) }
}
struct BackButton: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Back 15 seconds"
    static let isDiscoverable = false
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]
    @MainActor func perform() async throws -> some IntentResult { try await run(.back) }
}
struct AheadButton: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Ahead 15 seconds"
    static let isDiscoverable = false
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]
    @MainActor func perform() async throws -> some IntentResult { try await run(.ahead) }
}
struct SleepButton: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Sleep in 30 minutes"
    static let isDiscoverable = false
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]
    @MainActor func perform() async throws -> some IntentResult { try await run(.sleep) }
}
struct SpeedButton: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Speed"
    static let isDiscoverable = false
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]
    @MainActor func perform() async throws -> some IntentResult { try await run(.speed) }
}
/// Plays one from the "Up next" list.
struct JumpButton: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Play from up next"
    static let isDiscoverable = false
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]
    @Parameter(title: "Title") var name: String
    init() {}
    init(name: String) { self.name = name }
    @MainActor func perform() async throws -> some IntentResult { try await run(.jump(name)) }
}
/// MENU on the classic player opens the app.
struct MenuButton: AppIntent {
    static let title: LocalizedStringResource = "Open UTube"
    static let isDiscoverable = false
    static let supportedModes: IntentModes = .foreground(.immediate)
    @MainActor func perform() async throws -> some IntentResult { .result() }
}
