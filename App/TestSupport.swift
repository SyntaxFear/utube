import SwiftUI
import WebKit

/// Helpers for test builds, switched on by launch settings. The installed (Release) app has none of this.
@MainActor
enum TestSupport {
    #if DEBUG
    private static let env = ProcessInfo.processInfo.environment
    /// "lineup" in QT_DO queues the videos in QT_NEXT.
    /// "offline" and "online" in QT_DO: every list fails as if there were no internet.
    /// QT_ACCOUNT=1 looks signed in, for pictures. Nothing reaches a real account.
    static var pretendsAccount: Bool { env["QT_ACCOUNT"] == "1" }
    /// QT_SONG=1 plays the first song of your own music when Offline opens (QT_SHOW=offline).
    static var startsASong: Bool { env["QT_SONG"] == "1" }
    nonisolated(unsafe) static var listsAreOffline = false

