import SwiftUI

/// The channels you follow: all of them, and your groups.
struct FollowingView: View {
    @Environment(Library.self) private var library
    @Environment(Account.self) private var account
    @Environment(Router.self) private var router

    var body: some View {
        @Bindable var router = router
        let groups = library.rules.groups
        ChipPages(chips: [.init(id: nil, title: ChannelGroup.all)] + groups.map { .init(id: $0.id, title: $0.name) }, chosen: $router.group,
                  showsChips: !groups.isEmpty || !library.following(with: account.channels).isEmpty) { id, isShown, showsChips in
            FollowedList(group: groups.first { $0.id == id }, isShown: isShown, showsChips: showsChips)
        } extra: {
            Button { router.editsGroup = ChannelGroup() } label: { ChipLabel(title: groups.isEmpty ? "New group" : "", icon: "plus") }
                .buttonStyle(.plain).accessibilityLabel("New group")
        }
    }
}

/// Followed channels and their newest videos. Following is kept on the phone, no account needed.
private struct FollowedList: View {
    /// Nothing means all channels.
    let group: ChannelGroup?
    let isShown: Bool
    @Binding var showsChips: Bool
    @Environment(Library.self) private var library
    @Environment(Account.self) private var account
    @Environment(Router.self) private var router
    @Environment(\.dynamicTypeSize) private var size
    @State private var feed = Feed()
    @State private var loaded: Set<String>?
    @State private var place = ScrollPosition(edge: .top)

    /// Also the blocked ones, so that taking a block back needs no loading: the list itself hides their videos.
    private var followed: [Channel] { library.following(with: account.channels).filter { group?.channels.contains($0.id) ?? true } }
    private var channels: [Channel] { followed.filter { !library.rules.blocks($0) } }

    var body: some View {
        ScrollView {
            if let group, followed.isEmpty {
                if group.channels.isEmpty || !account.isSignedIn || account.knowsChannels {
                    ScreenNote(title: "No channels in this group", icon: "folder", share: 0.8) { Button("Add channels") { router.editsGroup = group }.buttonStyle(.borderedProminent) }
                } else if let problem = account.listsProblem {
                    ScreenNote(title: "Can't load your channels", icon: "exclamationmark.triangle", text: problem, share: 0.8) { RetryButton(isBusy: false) { Task { await account.refresh() } } }
                } else { LoadingShapes(kind: .cards).padding(.top, 8) }
            } else if followed.isEmpty && !account.isSignedIn {
                ScreenNote(title: "No channels yet", icon: "person.2", text: "Tap Follow on a channel or under a video. Its new videos appear here.", share: 0.8)
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 16) {
                        if let group {
                            tile("Edit") { Image(systemName: "pencil").font(.title3).frame(width: 60, height: 60).background(Color(.secondarySystemFill), in: .circle) } action: { router.editsGroup = group }
                                .accessibilityLabel("Edit group")
                        }
                        ForEach(channels) { channel in
                            tile(channel.name) { Avatar(url: channel.avatar, size: 60) } action: { router.open(.channel(channel)) }
                                .contextMenu { ChannelActions(channel: channel).tint(.primary) }
                        }
                    }
                    .padding(.horizontal).padding(.vertical, 8)
                }
                .scrollIndicators(.hidden)
                FeedList(feed: feed, emptyText: "No new videos") { Task { await load() } }
            }
        }
        .scrollPosition($place)
        .slidesTop($showsChips, isActive: isShown)
        .refreshable { await account.refresh(); await load(keepOld: true) }
        .keepsAlive(feed, renews: true) { place.scrollTo(edge: .top); await load(keepOld: true) }
        .task(id: followed.map(\.id)) { if loaded != Set(followed.map(\.id)) { await load(keepOld: true) } }
    }

    private func tile(_ name: String, @ViewBuilder picture: () -> some View, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) { picture(); Text(name).font(.caption).lineLimit(size.isAccessibilitySize ? 2 : 1, reservesSpace: true) }
                .frame(width: size.isAccessibilitySize ? 130 : 70)
        }
        .buttonStyle(.plain)
    }

    private func load(keepOld: Bool = false) async {
        loaded = Set(followed.map(\.id))
        // Channels that left the group take their videos along at once.
        if group != nil, let loaded { feed.remove { $0.video?.channelID.map { !loaded.contains($0) } ?? false } }
        if account.isSignedIn && group == nil { return await loadSubscriptions(keepOld: keepOld) }
        let channels = followed
        guard !channels.isEmpty else { return }
        await feed.start(keepOld: keepOld) {
            var seen = Set<String>()
            let (videos, missing) = try await YouTube.latest(from: channels) { early in
                var seen = Set<String>()
                feed.showEarly(early.filter { seen.insert($0.id).inserted }.map(FeedItem.video))
            }
            var page = Page(items: videos.filter { seen.insert($0.id).inserted }.map(FeedItem.video))
            if missing > 0 { page.notice = missing == 1 ? "One channel couldn't be loaded." : "\(missing) channels couldn't be loaded." }
            return page
        } more: { _ in Page() }
    }

    /// YouTube already puts your subscriptions together. Channels followed only here are added in between.
    private func loadSubscriptions(keepOld: Bool) async {
        let others = followed.filter { !account.channels.contains($0) }
        await feed.start(keepOld: keepOld) {
            async let extra = others.isEmpty ? [] : (try? await YouTube.latest(from: others))?.videos ?? []
            var page = try await YouTube.newFromMyChannels()
            // This list comes without the channels' pictures, but your channels have them.
            page.items = withPictures(page.items)
            if others.isEmpty { return page }
            feed.showEarly(page.items)
            return YouTube.mix(await extra, into: page)
        } more: {
            var page = try await YouTube.moreBrowse($0)
            page.items = withPictures(page.items)
            return page
        }
    }

    private func withPictures(_ items: [FeedItem]) -> [FeedItem] {
        items.map { item in
            guard var video = item.video, video.avatar == nil,
                  let channel = followed.first(where: { $0.id == video.channelID }) ?? followed.first(where: { $0.name == video.channel }) else { return item }
            video.avatar = channel.avatar
            video.channelID = channel.id
            return .video(video)
        }
    }
}

/// Your account, your playlists, and what you watched on this phone.
struct YouView: View {
    /// Watched videos are already newest first, so equal days sit together.
    private var days: [(title: String, items: [Library.Watched])] {
        var days: [(title: String, items: [Library.Watched])] = []
        for item in library.watched {
            let title = Self.title(of: item.day)
            if days.last?.title == title { days[days.count - 1].items.append(item) } else { days.append((title, [item])) }
        }
        return days
    }
    private static func title(of day: Date?) -> String {
        guard let day else { return "Watched earlier" }
        if Calendar.current.isDateInToday(day) { return "Watched today" }
        if Calendar.current.isDateInYesterday(day) { return "Watched yesterday" }
        return day.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }

    @Environment(Library.self) private var library
    @Environment(Account.self) private var account
    @Environment(Router.self) private var router
    @State private var asksToClear = false
    @State private var opensAccount = false
    @State private var opensCar = false

    var body: some View {
        List {
            title.listRowSeparator(.hidden).listRowInsets(.init(top: 2, leading: 16, bottom: 6, trailing: 16))
            if !account.isSignedIn {
                Button { opensAccount = true } label: {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Sign in to YouTube").font(.headline).foregroundStyle(Color.primary)
                            Text("For your playlists, likes and subscriptions").font(.subheadline).foregroundStyle(.secondary)
                        }
                    } icon: { Image(systemName: "person.crop.circle").foregroundStyle(.red) }
                }
                .padding(.vertical, 6).listRowSeparator(.hidden)
            } else {
                MyPlaylists().listRowSeparator(.hidden).listRowInsets(.init(top: 6, leading: 0, bottom: 10, trailing: 0))
                if let problem = account.listsProblem {
                    Button { Task { await account.refresh() } } label: {
                        Label("Your playlists couldn't be loaded. \(problem) Tap to try again.", systemImage: "exclamationmark.triangle")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    .listRowSeparator(.hidden)
                }
            }
            if library.watched.isEmpty {
                ScreenNote(title: "Nothing watched yet", icon: "clock", text: "Videos you play appear here, so you find them again.", share: 0.6).noteRow()
            }
            ForEach(days, id: \.title) { day in
                // A plain row: real section headers leave a wide empty band at the top.
                Text(day.title).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                    .accessibilityAddTraits(.isHeader)
                    .listRowSeparator(.hidden).listRowInsets(.init(top: 6, leading: 16, bottom: 2, trailing: 16))
                ForEach(day.items) { item in
                    VideoRow(video: item.plain)
                        .listRowSeparator(.hidden).listRowInsets(.init(top: 7, leading: 16, bottom: 7, trailing: 16))
                        .swipeActions { Button("Remove", role: .destructive) { library.forget(item.id) } }
                }
            }
        }
        .listStyle(.plain).environment(\.defaultMinListRowHeight, 0).measuresNotes()
        .refreshable { await account.refresh() }
        .floatingTop()
        .sheet(isPresented: $opensAccount) { AccountView() }
        .sheet(isPresented: $opensCar) { CarView() }
    }

    /// Part of the list, so it scrolls away with it.
    private var title: some View {
        HStack {
            Text("You").font(.title2.bold()).accessibilityAddTraits(.isHeader)
            Spacer()
            Menu {
                Group {
                    Button(account.isSignedIn ? "YouTube account" : "Sign in to YouTube", systemImage: "person.crop.circle") { opensAccount = true }
                    Button("Your rules", systemImage: "line.3.horizontal.decrease.circle") { router.showsRules = true }
                    Button("In the car", systemImage: "car") { opensCar = true }
                    if !library.watched.isEmpty { Button("Clear history", systemImage: "trash", role: .destructive) { asksToClear = true } }
                }
                .tint(.primary)
            } label: { Image(systemName: "ellipsis").font(.body.weight(.medium)).frame(width: 22, height: 26) }
                .buttonStyle(.glass).buttonBorderShape(.circle).tint(.primary).accessibilityLabel("More")
                .confirmationDialog("Clear the history on this iPhone?", isPresented: $asksToClear, titleVisibility: .visible) {
                    Button("Clear history", role: .destructive) { library.forgetAllWatched() }
                }
        }
    }
}
