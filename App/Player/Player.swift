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

