import SwiftUI

struct ChannelView: View {
    let channel: Channel
    @State private var page: ChannelPage?
    @State private var tab = ChannelPage.Tab.videos
    /// Every tab keeps its own list, so going back to it is instant.
    @State private var feeds: [ChannelPage.Tab: Feed] = [.videos: Feed(sieve: nil), .streams: Feed(sieve: nil), .playlists: Feed(sieve: nil)]
    @Environment(\.dynamicTypeSize) private var size
    private var feed: Feed { feeds[tab]! }

    var body: some View {
        let shown = page?.channel ?? channel
        ScrollView {
            let tabs = ChannelPage.Tab.allCases.filter { page?.tabs[$0] != nil }
            let picker = Picker("Show", selection: $tab) { ForEach(tabs, id: \.self) { Text($0.rawValue) } }.pickerStyle(.segmented)
            VStack(spacing: 8) {
                HStack(spacing: 12) {
                    Avatar(url: shown.avatar, size: 34)
                    if tabs.count > 1 && !size.isAccessibilitySize { picker } else { Spacer() }
                    FollowButton(channel: shown, isSubscribed: page?.isSubscribed ?? false)
                }
                if tabs.count > 1 && size.isAccessibilitySize { picker }
            }
            .padding(.horizontal).padding(.vertical, 4)
            FeedList(feed: feed) { Task { await load() } }
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle(shown.name)
        .navigationSubtitle(shown.subscribers)
        .toolbar { Menu("More", systemImage: "ellipsis") { ChannelActions(channel: shown, isSubscribed: page?.isSubscribed ?? false) }.tint(.primary) }
        .refreshable { await load(keepOld: true) }
        .keepsAlive(feed) { await load() }
        .task { if page == nil { await load() } }
        .onChange(of: tab) { if feed.isEmpty { Task { await load() } } }
    }

    private func load(keepOld: Bool = false) async {
        let feed = feed
        let params = page?.tabs[tab] ?? YouTube.videosTab
        await feed.start(keepOld: keepOld) {
            let answer = try await YouTube.channel(page?.channel ?? channel, tab: params)
            if page == nil {
                page = answer
                // Some channels only have live streams or playlists.
                if answer.tabs[.videos] == nil, let other = ChannelPage.Tab.allCases.first(where: { answer.tabs[$0] != nil }) { tab = other }
            }
            return answer.page
        } more: { try await YouTube.moreBrowse($0) }
    }
}

struct PlaylistView: View {
    @Environment(Player.self) private var player
    @Environment(Account.self) private var account
    let playlist: Playlist
    @State private var feed = Feed(sieve: nil)
    /// Known once it is loaded.
    @State private var isMine: Bool?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Button { play(feed.videos) } label: { Label("Play", systemImage: "play.fill").frame(maxWidth: .infinity) }
                        .buttonStyle(.borderedProminent)
                    Button { play(feed.videos.shuffled(), shuffled: true) } label: { Label("Shuffle", systemImage: "shuffle").frame(maxWidth: .infinity) }
                        .buttonStyle(.bordered)
                }
                .disabled(feed.videos.isEmpty)
            }
            .padding(.horizontal)
            LazyVStack(spacing: 14) {
                ForEach(feed.videos) { video in
                    VideoRow(video: video, start: { play(from: video) }, remove: isMine == true ? { remove(video) } : nil,
                             removeTitle: playlist.id == "LL" ? "Remove like" : "Remove from \(playlist.title)").onAppear { feed.reached(.video(video)) }
                }
                FeedEnd(feed: feed, emptyText: "This playlist is empty", shapes: .rows) { Task { await load() } }
            }
            .padding()
        }
        .navigationTitle(playlist.title)
        .navigationSubtitle([playlist.channel, playlist.count].filter { !$0.isEmpty }.joined(separator: " · "))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // Your own playlists are always in your list, so only ones from others get the button.
            if account.isSignedIn && isMine == false {
                let isKept = account.keeps(playlist)
                Button(isKept ? "Remove playlist from You" : "Save playlist to You", systemImage: isKept ? "bookmark.fill" : "bookmark") { account.keep(playlist, !isKept) }
            }
        }
        .refreshable { await load(keepOld: true) }
        .task { if feed.isEmpty { await load() } }
        .keepsAlive(feed) { await load() }
    }

    private func load(keepOld: Bool = false) async {
        await feed.start(keepOld: keepOld) {
            let isYours = account.isSignedIn && (["LL", "WL"].contains(playlist.id) || account.playlists.contains { $0.id == playlist.id })
            let page = try await YouTube.playlist(playlist.id, isYours: isYours)
            isMine = page.isMine
            return page
        } more: { try await YouTube.moreBrowse($0) }
    }

    private func remove(_ video: Video) {
        withAnimation(.snappy) { feed.remove(video.id) }
        // If YouTube refuses, the list is loaded again, with the video in it.
        let undo = { _ = Task { await load(keepOld: true) } }
        if playlist.id == "LL" { account.rate(video.id, .none, known: .like, refused: undo) } else { account.put(video.id, in: playlist.id, false, refused: undo) }
    }
    private func play(from video: Video) {
        let videos = feed.videos
        let place = videos.firstIndex(of: video) ?? 0
        play(Array(videos[place...]), before: Array(videos[..<place]))
    }

    /// Starts at once with what is on screen, and adds the rest of a long playlist as it arrives.
    private func play(_ videos: [Video], before: [Video] = [], shuffled: Bool = false) {
        guard let first = videos.first else { return }
        let list = UUID()
        player.play(first, before: before, queue: Array(videos.dropFirst()), from: list)
        Task { await feed.loadRest { player.extendQueue(with: $0, from: list, shuffled: shuffled) } }
    }
}
