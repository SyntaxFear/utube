import SwiftUI

/// A list that loads its first part, and more when you reach the end.
@MainActor @Observable
final class Feed {
    private(set) var items: [FeedItem] = []
    private(set) var isLoading = false
    private(set) var problem: String?
    /// Whether it was the internet, for choosing the right picture.
    private(set) var isOffline = false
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
        problem = nil
        notice = nil
        partFailed = false
        isLoading = true
        self.loadMore = loadMore
        do {
            // A task of its own, so leaving the screen for a moment does not cancel it halfway.
            let page = try await Task { try await first() }.value
            guard mine == turn else { return }
            items = page.items
            more = page.more
            emptyParts = 0
            notice = page.notice
            isOffline = false
        } catch {
            guard mine == turn else { return }
            isOffline = error is URLError
            if items.isEmpty { problem = plainWords(error) } else { notice = plainWords(error) + " This is the list from before." }
        }
        isLoading = false
        // YouTube's first part can hold nothing but Shorts. The videos come right after it.
        if items.isEmpty && more != nil { await loadPart() }
    }

    /// Shows a first few while the rest is still being asked for.
    func showEarly(_ early: [FeedItem]) { if items.isEmpty && isLoading { items = early } }

    func remove(_ id: String) { items.removeAll { $0.id == id } }

    func use(_ page: Page, more loadMore: @escaping (String) async throws -> Page) {
        turn += 1
        items = page.items
        more = page.more
        isLoading = false
        partFailed = false
        self.loadMore = loadMore
    }

