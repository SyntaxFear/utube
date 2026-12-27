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
    /// False until they were loaded once. Before that, none only means "not known yet".
    private(set) var knowsChannels = false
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

    init(store: WKWebsiteDataStore? = nil, send: @escaping (YouTube.Change) async throws -> Void = YouTube.make) {
        self.store = store ?? .default()
        self.send = send
        // Lists are asked for outside the web page, so they need the same proof of who is asking.
        YouTube.accountHeaders = { [weak self] in await self?.headers() ?? [:] }
        Task { await check() }
    }

    func check() async {
        #if DEBUG
        if TestSupport.pretendsAccount { return pretend() }
        #endif
        let signedIn = Self.key(in: await cookies()) != nil
        defer { hasChecked = true }
        guard signedIn != isSignedIn else { return }
        isSignedIn = signedIn
        if hasChecked { switches += 1 }
        (playlists, channels, ratings, subscribed, kept, put, listsProblem, knowsChannels) = ([], [], [:], [:], [:], [:], nil, false)
        if signedIn { Task { await refresh() } }
    }

    /// Your playlists and channels. What was there before stays when YouTube can't be reached.
    func refresh() async {
        guard isSignedIn else { return }
        #if DEBUG
        if TestSupport.pretendsAccount { return }
        #endif
        await lastChange?.value
        let turn = switches
        async let newPlaylists = YouTube.myPlaylists()
        async let newChannels = YouTube.myChannels()
        var problem: String?
        do {
            let list = try await newPlaylists
            if turn == switches { playlists = update(\.kept, with: list, old: playlists) }
        } catch { problem = plainWords(error) }
        do {
            let list = try await newChannels
            if turn == switches { channels = update(\.subscribed, with: list, old: channels); knowsChannels = true }
        } catch { problem = plainWords(error) }
        if turn == switches { listsProblem = problem }
    }

    /// YouTube's lists follow a change with some delay, so what you tapped in the last minute counts more.
    /// After that the list knows best.
    private func update<Item: Identifiable>(_ taps: ReferenceWritableKeyPath<Account, [String: Tap<Bool>]>, with list: [Item], old: [Item]) -> [Item]
    where Item.ID == String {
        for (id, tap) in self[keyPath: taps] where !tap.isRecent { self[keyPath: taps][id]?.value = list.contains { $0.id == id } }
        let tapped = self[keyPath: taps]
        let missing = old.filter { item in tapped[item.id]?.value == true && !list.contains { $0.id == item.id } }
        return missing + list.filter { tapped[$0.id]?.value != false }
    }

    // MARK: Changes. Shown at once, and taken back if YouTube refuses.

    func rating(of video: String, known: Rating) -> Rating { ratings[video]?.value ?? known }
    func rate(_ video: String, _ rating: Rating, known: Rating, refused: @escaping () -> Void = {}) {
        change(.rate(video: video, rating), \.ratings, video, from: self.rating(of: video, known: known), to: rating, refused: refused)
    }

    func isSubscribed(to channel: Channel, known: Bool = false) -> Bool { subscribed[channel.id]?.value ?? (known || channels.contains(channel)) }
    func subscribe(to channel: Channel, _ on: Bool, done: @escaping () -> Void = {}) {
        change(.subscribe(channel: channel.id, on), \.subscribed, channel.id, from: !on, to: on, show: { on in
            self.channels.removeAll { $0 == channel }
            if on { self.channels.insert(channel, at: 0) }
        }, done: done)
    }

    func keeps(_ playlist: Playlist) -> Bool { kept[playlist.id]?.value ?? playlists.contains { $0.id == playlist.id } }
    func keep(_ playlist: Playlist, _ on: Bool) {
        change(.keep(playlist: playlist.id, on), \.kept, playlist.id, from: !on, to: on, show: { on in
            self.playlists.removeAll { $0.id == playlist.id }
            if on { self.playlists.insert(playlist, at: 0) }
        })
    }

    func isIn(_ video: String, _ option: SaveOption) -> Bool { put[video + option.id]?.value ?? option.isIn }
    func put(_ video: String, in playlist: String, _ on: Bool, refused: @escaping () -> Void = {}) {
        change(.put(video: video, playlist: playlist, on), \.put, video + playlist, from: !on, to: on, refused: refused)
    }
    /// The list was just loaded, so it knows better than older taps.
    func freshOptions() { put = put.filter { $0.value.isRecent } }

    /// One after another, so tapping twice quickly ends the way you left it.
    private func change<Value>(_ change: YouTube.Change, _ taps: ReferenceWritableKeyPath<Account, [String: Tap<Value>]>, _ id: String,
                               from now: Value, to value: Value, show: @escaping (Value) -> Void = { _ in },
                               done: @escaping () -> Void = {}, refused: @escaping () -> Void = {}) {
        let before = self[keyPath: taps][id]
        let isWaiting = (before?.pending ?? 0) > 0
        self[keyPath: taps][id] = Tap(value: value, settled: isWaiting ? before!.settled : now, pending: (before?.pending ?? 0) + 1)
        show(value)
        let turn = switches
        lastChange = Task { [lastChange] in
            await lastChange?.value
            var problem: Error?
            do { try await send(change) } catch { problem = error }
            Timings.note("account: \(change.question.what) \(problem.map { "failed, " + (($0 as? YouTube.Problem).map { "\($0)" } ?? "internet") } ?? "done")")
            // Signed out in the meantime: none of this belongs here any more.
            guard turn == switches, var tap = self[keyPath: taps][id] else { return }
            tap.pending -= 1
            tap.at = Date()
            if problem == nil { tap.settled = value } else if tap.pending == 0 && tap.value != tap.settled { tap.value = tap.settled; show(tap.settled) }
            self[keyPath: taps][id] = tap
            if let problem { self.problem = plainWords(problem); refused() } else { done() }
        }
    }
    /// For the tests.
    func changesDone() async { await lastChange?.value }

    #if DEBUG
    /// Looks signed in, for pictures in the simulator. Nothing is asked or changed.
    func pretend() {
        isSignedIn = true
        playlists = [("Morning", "24 videos"), ("Georgian songs", "61 videos"), ("Work focus", "12 videos")].enumerated()
            .map { Playlist(id: "PL\($0)", title: $1.0, channel: "Private", count: $1.1, picture: URL(string: "https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg")) }
        channels = [Channel(id: "UCuAXFkgsw1L7xaCfnd5JJOw", name: "Rick Astley")]
        knowsChannels = true
    }
    #endif

    func signOut() async {
        for cookie in await store.httpCookieStore.allCookies() {
            let isGoogle = cookie.domain.contains("google.")
            let isYouTube = cookie.domain.hasSuffix("youtube.com") && !Self.anonymous.contains(cookie.name)
            if isGoogle || isYouTube { await store.httpCookieStore.deleteCookie(cookie) }
        }
        await check()
    }

    private func headers() async -> [String: String] { Self.headers(for: await cookies(), at: Date()) }

    /// Only the cookies a browser would send to YouTube's mobile site.
    private func cookies() async -> [HTTPCookie] {
        await store.httpCookieStore.allCookies().filter {
            [".youtube.com", "m.youtube.com"].contains($0.domain) && $0.path == "/" && ($0.expiresDate ?? .distantFuture) > .now
        }
    }

    private static func key(in cookies: [HTTPCookie]) -> String? {
        (cookies.first { $0.name == "SAPISID" } ?? cookies.first { $0.name == "__Secure-3PAPISID" })?.value
    }

    /// Written the way YouTube's own site signs its questions.
    static func headers(for cookies: [HTTPCookie], at date: Date) -> [String: String] {
        guard let key = key(in: cookies) else { return [:] }
        let seconds = Int(date.timeIntervalSince1970)
        let proof = Insecure.SHA1.hash(data: Data("\(seconds) \(key) \(site)".utf8)).map { String(format: "%02x", $0) }.joined()
        return ["Authorization": "SAPISIDHASH \(seconds)_\(proof)", "Origin": site, "X-Origin": site, "X-Goog-AuthUser": "0",
                "Cookie": cookies.map { "\($0.name)=\($0.value)" }.joined(separator: "; ")]
    }

    /// Signing in happens on Google's pages, which end on YouTube. Nothing else opens there.
    static func isSignInPage(_ url: URL) -> Bool {
        if url.scheme == "about" { return true }
        guard url.scheme == "https", let host = url.host()?.lowercased() else { return false }
        return ["google.com", "youtube.com"].contains { host == $0 || host.hasSuffix("." + $0) }
            || host.wholeMatch(of: /accounts\.google\.(com?\.)?[a-z]{2}/) != nil
    }
}
