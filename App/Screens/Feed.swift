import SwiftUI

/// A list that loads its first part, and more when you reach the end.
@MainActor @Observable
final class Feed {
    /// Your rules, for every list that YouTube puts together. Set once when the app starts.
    @ObservationIgnored static var rules: Sieve?
    @ObservationIgnored private static let all = NSHashTable<Feed>.weakObjects()
    @ObservationIgnored private let sieve: Sieve?
    /// Everything that was loaded, also what your rules hide.
    private(set) var items: [FeedItem] = []
    /// The first so many may be shown. While AI videos are hidden, the others wait until you come near them and they were looked at.
    private var ready = 0
    /// What this list found out about its AI videos. A later answer changes nothing here, so nothing disappears while you look at it.
    private var ai: Set<String> = []
    @ObservationIgnored private var hidesAI = false
    private(set) var isLoading = false
    private(set) var problem: String?
    /// Whether it was the internet, for choosing the right picture.
    private(set) var isOffline = false
    /// There is no internet at all, so it isn't YouTube's fault, and it goes on by itself later.
    private(set) var isCutOff = false
    var warningIcon: String { isOffline ? "wifi.slash" : "exclamationmark.triangle" }
    /// Refreshing failed, but the old list is still there.
    private(set) var notice: String?
    private var more: String?
    private var turn = 0
    private var emptyParts = 0
    /// Three parts in a row had nothing to show. It goes on when your rules change.
    private var gaveUp = false
    private(set) var partFailed = false
    @ObservationIgnored private var loadMore: (String) async throws -> Page = { _ in Page() }

    convenience init() { self.init(sieve: Feed.rules) }
    /// Lists that you open yourself, such as a playlist, are complete: `Feed(sieve: nil)`.
    init(sieve: Sieve?) {
        self.sieve = sieve
        hidesAI = sieve?.hidesAI ?? false
        if sieve != nil { Self.all.add(self) }
    }

    /// What you see of it.
    var shown: [FeedItem] {
        guard let sieve else { return items }
        let hidesAI = sieve.hidesAI
        return items.prefix(hidesAI ? ready : items.count).filter { sieve.allows($0) && !(hidesAI && ai.contains($0.id)) }
    }
    var videos: [Video] { items.compactMap(\.video) }
    var isEmpty: Bool { items.isEmpty }
    var hasMore: Bool { (more != nil && !gaveUp) || isWaiting }
    private var isWaiting: Bool { sieve?.hidesAI == true && ready < items.count }
    var mayHideAI: Bool { sieve?.hidesAI == true && !ai.isEmpty }

    /// Looks at the next few videos before they are shown. Says how many that were.
    private func look(at new: some Collection<FeedItem>) async -> Int {
        guard let sieve, sieve.hidesAI else { return new.count }
        let few = new.prefix(30)
        ai.formUnion(await sieve.look(at: few.compactMap(\.video)))
        return few.count
    }

    /// Other videos may be seen now. What is on the screen stays until it is known what has to go.
    static func hidesChanged() { all.allObjects.forEach { $0.hidesChanged() } }
    private func hidesChanged() {
        (gaveUp, emptyParts) = (false, 0)
        guard let sieve, sieve.hidesAI != hidesAI else { return }
        hidesAI = sieve.hidesAI
        guard hidesAI else { ready = items.count; return }
        ready = min(ready, 300) // Very long lists go on from there when you come near.
        let mine = turn
        Task {
            // From the top, so that what you see first is done first.
            for start in stride(from: 0, to: ready, by: 30) {
                let found = await sieve.look(at: items.prefix(ready).dropFirst(start).prefix(30).compactMap(\.video))
                guard mine == turn, hidesAI else { return }
                if !found.isSubset(of: ai) { withAnimation(.smooth(duration: 0.3)) { ai.formUnion(found) } }
            }
        }
    }

    func start(keepOld: Bool = false, first: @escaping () async throws -> Page, more loadMore: @escaping (String) async throws -> Page) async {
        turn += 1
        let mine = turn
        // On pull to refresh the old list stays, complete, until the new one is there.
        if !keepOld { items = []; more = nil }
        // A message stays until there is something better to show, so trying again doesn't flicker.
        let (began, isRetry) = (Date(), problem != nil && items.isEmpty)
        if !isRetry { problem = nil }
        notice = nil
        partFailed = false
        isLoading = true
        self.loadMore = loadMore
        do {
            // A task of its own, so leaving the screen for a moment does not cancel it halfway.
            let page = try await Task { try await first() }.value
            guard mine == turn else { return }
            let next = await look(at: page.items)
            guard mine == turn else { return }
            problem = nil
            items = page.items
            ready = next
            more = page.more
            (gaveUp, emptyParts) = (false, 0)
            notice = page.notice
            isOffline = false
        } catch {
            // Without internet it fails at once. Then nobody would see that it did try.
            if isRetry { try? await Task.sleep(for: .seconds(0.6 - Date().timeIntervalSince(began))) }
            guard mine == turn else { return }
            isOffline = error is URLError
            isCutOff = isNoInternet(error)
            if items.isEmpty { problem = plainWords(error) } else { notice = plainWords(error) + " This is the list from before." }
        }
        isLoading = false
        // YouTube's first part can hold nothing but Shorts, or only what your rules hide. The videos come right after it.
        if shown.isEmpty && hasMore { await loadPart() }
    }

    /// Shows a first few while the rest is still being asked for.
    func showEarly(_ early: [FeedItem]) {
        guard items.isEmpty && isLoading && !early.isEmpty else { return }
        let mine = turn
        Task {
            let next = await look(at: early)
            guard mine == turn, items.isEmpty, isLoading else { return }
            (items, ready, problem) = (early, next, nil)
        }
    }

    func remove(_ id: String) { remove { $0.id == id } }
    func remove(where isGone: (FeedItem) -> Bool) {
        ready = items.prefix(ready).filter { !isGone($0) }.count
        items.removeAll(where: isGone)
    }

    func use(_ page: Page, more loadMore: @escaping (String) async throws -> Page) {
        turn += 1
        items = page.items
        ready = sieve?.hidesAI == true ? 0 : items.count
        (gaveUp, emptyParts) = (false, 0)
        more = page.more
        problem = nil
        isLoading = false
        partFailed = false
        self.loadMore = loadMore
    }

    func reached(_ item: FeedItem) {
        guard !isLoading, !partFailed, hasMore, shown.suffix(6).contains(item) else { return }
        continueLoading()
    }

    func continueLoading() { Task { await loadPart() } }

    /// Loads the next part. False when there is none, or it failed.
    @discardableResult
    private func loadPart() async -> Bool {
        guard !isLoading, hasMore else { return false }
        isLoading = true
        partFailed = false
        let mine = turn
        let before = shown.count
        if isWaiting {
            let next = await look(at: items[ready...])
            guard mine == turn else { return false }
            ready = min(items.count, ready + next)
        } else if let key = more {
            let page = try? await loadMore(key)
            guard mine == turn else { return false }
            guard let page else { isLoading = false; partFailed = true; return false }
            let known = Set(items.map(\.id))
            let new = page.items.filter { !known.contains($0.id) }
            let next = await look(at: new)
            guard mine == turn else { return false }
            if ready == items.count { ready += next }
            items += new
            more = page.more == key ? nil : page.more
            // Parts with nothing to show would leave the end of the list waiting forever.
            emptyParts = shown.count > before ? 0 : emptyParts + 1
            gaveUp = emptyParts >= 3
        }
        isLoading = false
        return shown.count > before ? true : await loadPart()
    }

    /// Loads all that is left, for playing a whole playlist. Reports the videos of each part.
    func loadRest(_ part: ([Video]) -> Void) async {
        var known = Set(videos.map(\.id))
        var tries = 0
        while more != nil && items.count < 1000 {
            if isLoading { try? await Task.sleep(for: .milliseconds(100)) } else if !(await loadPart()) {
                // A short internet problem must not end the playlist early.
                tries += 1
                guard partFailed, tries < 20 else { break }
                try? await Task.sleep(for: .seconds(min(30, 3 * tries)))
            } else { tries = 0 }
            let new = videos.filter { !known.contains($0.id) }
            if !new.isEmpty { known.formUnion(new.map(\.id)); part(new) }
        }
    }
}

extension View {
    /// Keeps a list alive: it comes back by itself after an internet problem, and with `renews`
    /// it is fresh again when you return after half an hour or more.
    func keepsAlive(_ feed: Feed, renews: Bool = false, _ load: @escaping () async -> Void) -> some View {
        modifier(KeepsAlive(feed: feed, renews: renews, load: load))
    }
}

private struct KeepsAlive: ViewModifier {
    let feed: Feed
    let renews: Bool
    let load: () async -> Void
    @State private var isVisible = false
    /// Time counts from when you last saw the list, not from when it was loaded.
    @State private var leftAt: Date?

    func body(content: Content) -> some View {
        let center = NotificationCenter.default
        content
            .onAppear { isVisible = true; look() }
            .onDisappear { isVisible = false; leftAt = Date() }
            .onReceive(center.publisher(for: UIScene.didEnterBackgroundNotification)) { _ in if isVisible { leftAt = Date() } }
            .onReceive(center.publisher(for: UIScene.willEnterForegroundNotification)) { _ in if isVisible { look() } }
            .onReceive(center.publisher(for: .internetIsBack)) { _ in
                if feed.problem != nil { Task { await load() } } else if feed.partFailed { feed.continueLoading() }
            }
    }

    private func look() {
        let isOld = renews && !feed.isEmpty && (leftAt.map { Date().timeIntervalSince($0) > 1800 } ?? false)
        if !feed.isLoading && (feed.problem != nil || isOld) { Task { await load() } }
    }
}

func isNoInternet(_ error: Error) -> Bool {
    [.notConnectedToInternet, .dataNotAllowed, .networkConnectionLost].contains((error as? URLError)?.code)
}

/// Internet problems in plain words.
func plainWords(_ error: Error) -> String {
    switch (error as? URLError)?.code {
    case .notConnectedToInternet, .dataNotAllowed, .networkConnectionLost: "There is no internet connection."
    case .timedOut: "The internet connection is too slow right now."
    case .some: "YouTube can't be reached right now."
    case nil: error.localizedDescription
    }
}

/// Shows a feed in the big YouTube style, with loading and error messages.
struct FeedList: View {
    let feed: Feed
    var emptyText = "Nothing here"
    var retry: () -> Void

    var body: some View {
        LazyVStack(spacing: 24) {
            if let notice = feed.notice {
                Label(notice, systemImage: feed.warningIcon)
                    .font(.footnote).foregroundStyle(.secondary).padding(.horizontal)
            }
            ForEach(feed.shown) { item in
                Group {
                    switch item {
                    case .video(let video): VideoCard(video: video)
                    case .channel(let channel): ChannelRow(channel: channel).padding(.horizontal)
                    case .playlist(let playlist): PlaylistRow(playlist: playlist).padding(.horizontal)
                    }
                }
                .onAppear { feed.reached(item) }
            }
            FeedEnd(feed: feed, emptyText: emptyText, retry: retry)
        }
        .padding(.vertical, 8)
        .animation(.smooth(duration: 0.25), value: feed.shown.isEmpty)
    }
}

struct FeedEnd: View {
    let feed: Feed
    var emptyText = "Nothing here"
    var shapes = LoadingShapes.Kind.cards
    var retry: () -> Void
    @Environment(Router.self) private var router

    var body: some View {
        if let problem = feed.problem {
            ScreenNote(title: feed.isCutOff ? "You're offline" : "Can't load this", icon: feed.warningIcon,
                       text: feed.isCutOff ? "This loads by itself when the internet is back." : problem) {
                RetryButton(isBusy: feed.isLoading, action: retry)
                if feed.isOffline { OfflineMusicButton() }
            }
        } else if feed.isLoading {
            if feed.shown.isEmpty { LoadingShapes(kind: shapes).transition(.opacity) } else {
                ProgressView().controlSize(.large).frame(maxWidth: .infinity, minHeight: 80)
            }
        } else if feed.partFailed {
            Button("Couldn't load more. Try again") { feed.continueLoading() }.frame(maxWidth: .infinity, minHeight: 80)
        } else if feed.hasMore {
            Color.clear.frame(height: 60).onAppear { feed.continueLoading() }
        } else if feed.isEmpty {
            ScreenNote(title: emptyText, icon: "play.slash")
        } else if feed.shown.isEmpty {
            ScreenNote(title: "Hidden by your rules", icon: "eye.slash", text: feed.mayHideAI ? "Everything here is blocked, or labelled as made with AI." : "Everything here is from a channel, or has a word, that you blocked.") {
                Button("Your rules") { router.showsRules = true }.buttonStyle(.bordered)
            }
        }
    }
}
