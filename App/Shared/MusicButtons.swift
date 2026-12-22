import AppIntents

/// The buttons on the widget. iOS runs these inside the app itself, also while it is in the background,
/// so the music changes without the app opening.
@MainActor enum MusicButtons {
    enum Press: Sendable, Equatable { case previous, playPause, next, back, ahead, sleep, speed, jump(String) }
    /// Set by the app. False: this can only go on with the app on screen.
    static var press: (Press) async -> Bool = { _ in true }
    static var open: () -> Void = {}
}

extension AudioPlaybackIntent {
    @MainActor func run(_ press: MusicButtons.Press) async throws -> some IntentResult {
        if await !MusicButtons.press(press) {
            try await continueInForeground(alwaysConfirm: false)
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
    @MainActor func perform() async throws -> some IntentResult { try await run(.playPause) }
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
