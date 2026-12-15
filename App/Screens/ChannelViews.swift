import SwiftUI

struct ChannelView: View {
    let channel: Channel
    @State private var page: ChannelPage?
    @State private var tab = ChannelPage.Tab.videos
    /// Every tab keeps its own list, so going back to it is instant.
    @State private var feeds: [ChannelPage.Tab: Feed] = [.videos: Feed(), .streams: Feed(), .playlists: Feed()]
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
        .refreshable { await load(keepOld: true) }
        .keepsAlive(feed) { await load() }
        .task { if page == nil { await load() } }
        .onChange(of: tab) { if feed.isEmpty { Task { await load() } } }
    }

