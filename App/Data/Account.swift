import CryptoKit
import WebKit

/// Your YouTube account, if you signed in. The password is only ever typed into Google's own page and the
/// app never sees it. What stays on the phone is the sign-in cookie, kept where every web view keeps it.
@MainActor @Observable
final class Account {
    private(set) var isSignedIn = false
    /// Counts signing in and out while the app is open. Finding out at the start doesn't count.
    private(set) var switches = 0
    private(set) var playlists: [Playlist] = []
    private(set) var channels: [Channel] = []
    /// Your playlists or channels couldn't be loaded.
    private(set) var listsProblem: String?
    /// The video whose playlists are being chosen.
    var saving: Video?
    /// A change that YouTube did not take, to tell you about.
    var problem: String?
    /// What you tapped. It counts more than what YouTube said before that.
    private var ratings: [String: Tap<Rating>] = [:]
    private var subscribed: [String: Tap<Bool>] = [:]
    private var kept: [String: Tap<Bool>] = [:]
    private var put: [String: Tap<Bool>] = [:]
    private struct Tap<Value: Equatable> {
        var value: Value
        /// What YouTube has for sure. Shown again when it refuses the change.
        var settled: Value
        var pending = 0
        var at = Date()
        var isRecent: Bool { pending > 0 || Date().timeIntervalSince(at) < 60 }
    }
    @ObservationIgnored private(set) var hasChecked = false
    @ObservationIgnored private var lastChange: Task<Void, Never>?
    @ObservationIgnored private let send: (YouTube.Change) async throws -> Void
    @ObservationIgnored private let store: WKWebsiteDataStore
    static let site = "https://m.youtube.com"
    /// What YouTube remembers about a phone without an account. Signing out leaves it alone.
    private static let anonymous: Set = ["VISITOR_INFO1_LIVE", "VISITOR_PRIVACY_METADATA", "PREF", "SOCS", "YSC"]

