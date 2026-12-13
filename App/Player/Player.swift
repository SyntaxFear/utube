import AVFoundation
import Network
import Observation
import SwiftUI
import UIKit

extension Notification.Name { static let internetIsBack = Notification.Name("internetIsBack") }

/// What is playing now, what comes next, and the buttons for it.
@MainActor @Observable
final class Player {
    struct Problem: Equatable {
        var title: String
        var detail: String
        /// Goes away by itself, so the app keeps trying.
        var isOffline = false
        /// YouTube said no to this video (private, removed, age limit). Trying again won't help.
        var isRefused = false
    }

    private(set) var video: Video?
    private(set) var info: WatchInfo?
    /// Asking for it failed a few times. The app keeps asking, but says so.
    private(set) var infoFailed = false
    private(set) var time = 0.0
    private(set) var length = 0.0
    private(set) var buffered = 0.0
    private(set) var isPaused = false { didSet { keepScreenOn() } }
    private(set) var isWaiting = false { didSet { if isWaiting && !oldValue { watchStall() } } }
    /// False until this video's own picture is there. Its thumbnail is shown until then.
    private(set) var hasStarted = false
    private(set) var isFinished = false
    private(set) var isUpright = false
    private(set) var isLive = false
    /// A live video that was paused and now runs behind.
    private(set) var isBehind = false
    private(set) var problem: Problem? { didSet { keepScreenOn() } }
    private(set) var queue: [Video] = []
    /// What plays next, in order: your list first, then YouTube's suggestions.
    private(set) var upcoming: [Video] = []
    private(set) var hasEarlier = false
    /// Your speed stays for the next videos too, as in YouTube's own app.
    @ObservationIgnored private var speed = 1.0

