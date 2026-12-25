import SwiftUI

/// A list that loads its first part, and more when you reach the end.
@MainActor @Observable
final class Feed {
    private(set) var items: [FeedItem] = []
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
    private(set) var partFailed = false
    @ObservationIgnored private var loadMore: (String) async throws -> Page = { _ in Page() }

    var videos: [Video] { items.compactMap(\.video) }
    var isEmpty: Bool { items.isEmpty }
    var hasMore: Bool { more != nil }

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
            problem = nil
            items = page.items
            more = page.more
            emptyParts = 0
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
        // YouTube's first part can hold nothing but Shorts. The videos come right after it.
        if items.isEmpty && more != nil { await loadPart() }
    }

    /// Shows a first few while the rest is still being asked for.
    func showEarly(_ early: [FeedItem]) { if items.isEmpty && isLoading && !early.isEmpty { items = early; problem = nil } }

    func remove(_ id: String) { items.removeAll { $0.id == id } }

    func use(_ page: Page, more loadMore: @escaping (String) async throws -> Page) {
        turn += 1
        items = page.items
        more = page.more
        problem = nil
        isLoading = false
        partFailed = false
        self.loadMore = loadMore
    }

    func reached(_ item: FeedItem) {
        guard !isLoading, !partFailed, more != nil, items.suffix(6).contains(item) else { return }
        continueLoading()
    }

    func continueLoading() { Task { await loadPart() } }

    /// Loads the next part. False when there is none, or it failed.
    @discardableResult
    private func loadPart() async -> Bool {
        guard !isLoading, let key = more else { return false }
        isLoading = true
        partFailed = false
        let mine = turn
        let page = try? await loadMore(key)
        guard mine == turn else { return false }
        isLoading = false
        guard let page else { partFailed = true; return false }
        let known = Set(items.map(\.id))
        let new = page.items.filter { !known.contains($0.id) }
        items += new
        more = page.more == key ? nil : page.more
        // A part with nothing new would leave the end of the list waiting forever.
        emptyParts = new.isEmpty ? emptyParts + 1 : 0
        if new.isEmpty && emptyParts >= 3 { more = nil }
        return new.isEmpty ? await loadPart() : true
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
            ForEach(feed.items) { item in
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
        .animation(.smooth(duration: 0.25), value: feed.isEmpty)
    }
}

struct FeedEnd: View {
    let feed: Feed
    var emptyText = "Nothing here"
    var shapes = LoadingShapes.Kind.cards
    var retry: () -> Void

    var body: some View {
        if let problem = feed.problem {
            ScreenNote(title: feed.isCutOff ? "You're offline" : "Can't load this", icon: feed.warningIcon,
                       text: feed.isCutOff ? "This loads by itself when the internet is back." : problem) {
                RetryButton(isBusy: feed.isLoading, action: retry)
                if feed.isOffline { OfflineMusicButton() }
            }
        } else if feed.isLoading {
            if feed.isEmpty { LoadingShapes(kind: shapes).transition(.opacity) } else {
                ProgressView().controlSize(.large).frame(maxWidth: .infinity, minHeight: 80)
            }
        } else if feed.isEmpty {
            ScreenNote(title: emptyText, icon: "play.slash")
        } else if feed.partFailed {
            Button("Couldn't load more. Try again") { feed.continueLoading() }.frame(maxWidth: .infinity, minHeight: 80)
        } else if feed.hasMore {
            Color.clear.frame(height: 60).onAppear { feed.continueLoading() }
        }
    }
}
