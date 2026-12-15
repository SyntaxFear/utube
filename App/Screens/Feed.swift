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

