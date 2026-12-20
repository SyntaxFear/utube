import Foundation
import Observation

/// Stops the sound by itself, after some minutes or when what plays now has ended.
@MainActor @Observable
final class SleepTimer {
    enum Choice: Hashable { case minutes(Int), end }
    private(set) var choice: Choice?
    private(set) var ends: Date?
    /// Both players have to know. The YouTube page also counts itself, in case iOS puts the app to sleep.
    @ObservationIgnored var changed: () -> Void = {}
    @ObservationIgnored var stop: () -> Void = {}
    @ObservationIgnored private var wait: Task<Void, Never>?

