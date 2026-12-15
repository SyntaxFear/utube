import SwiftUI

/// Followed channels and their newest videos. Following is kept on the phone, no account needed.
struct FollowingView: View {
    @Environment(Library.self) private var library
    @Environment(Account.self) private var account
    @Environment(Router.self) private var router
    @Environment(\.dynamicTypeSize) private var size
    @State private var feed = Feed()
    @State private var loaded: Set<String>?
    @State private var place = ScrollPosition(edge: .top)

    /// Channels followed on this phone only, so not among your subscriptions.
    private var onlyHere: [Channel] { library.following.filter { !account.channels.contains($0) } }
    private var channels: [Channel] { account.channels + onlyHere }

    var body: some View {
        ScrollView {
            if channels.isEmpty && !account.isSignedIn {
                ContentUnavailableView("No channels yet", systemImage: "person.2",
                                       description: Text("Tap Follow on a channel or under a video. Its new videos appear here."))
                    .padding(.top, 120)
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 16) {
                        ForEach(channels) { channel in
                            Button { router.open(.channel(channel)) } label: {
                                VStack(spacing: 6) {
                                    Avatar(url: channel.avatar, size: 60)
                                    Text(channel.name).font(.caption).lineLimit(size.isAccessibilitySize ? 2 : 1)
                                }
                                .frame(width: size.isAccessibilitySize ? 130 : 70)
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                if onlyHere.contains(channel) { Button("Stop following", systemImage: "person.badge.minus") { library.toggleFollow(channel) }.tint(.primary) }
                            }
                        }
                    }
                    .padding(.horizontal).padding(.vertical, 8)
                }
                .scrollIndicators(.hidden)
                FeedList(feed: feed, emptyText: "No new videos") { Task { await load() } }
            }
        }
        .scrollPosition($place)
        .floatingTop()
        .refreshable { await account.refresh(); await load(keepOld: true) }
        .keepsAlive(feed, renews: true) { place.scrollTo(edge: .top); await load(keepOld: true) }
        .task(id: channels.map(\.id)) { if loaded != Set(channels.map(\.id)) { await load(keepOld: true) } }
    }

