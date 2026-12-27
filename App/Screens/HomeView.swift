import SwiftUI

struct HomeView: View {
    fileprivate static let topics = ["For you", "Music", "News", "Podcasts", "Football", "Gaming", "Documentaries", "Technology", "Cooking", "Comedy"]
    fileprivate static let forYou = topics[0]
    @State private var topic = forYou

    var body: some View {
        ChipPages(chips: Self.topics.map { .init(id: $0, title: $0) }, chosen: $topic) { TopicList(topic: $0, isShown: $1, showsTopics: $2) }
    }
}

private struct TopicList: View {
    let topic: String
    let isShown: Bool
    @Binding var showsTopics: Bool
    @Environment(Library.self) private var library
    @Environment(Account.self) private var account
    @State private var feed = Feed()
    @State private var isNew = false
    @State private var place = ScrollPosition(edge: .top)
    private var isForYou: Bool { topic == HomeView.forYou }

    var body: some View {
        ScrollView {
            if isNew {
                Label("Play a few videos and Home fills with ones you may like.", systemImage: "sparkles")
                    .font(.footnote).foregroundStyle(.secondary).padding(.horizontal).padding(.top, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            FeedList(feed: feed) { Task { await load() } }
        }
        .scrollPosition($place)
        .slidesTop($showsTopics, isActive: isShown)
        .refreshable { await load(keepOld: true) }
        .keepsAlive(feed, renews: true) { place.scrollTo(edge: .top); await load(keepOld: true) }
        .task { if feed.isEmpty { await load() } }
        .onChange(of: account.switches) { if isForYou { Task { await load() } } }
        // The first video ever played is what makes recommendations possible.
        .onChange(of: library.watched.count) { if isNew { Task { await load(keepOld: true) } } }
    }

    private func load(keepOld: Bool = false) async {
        await feed.start(keepOld: keepOld) {
            guard isForYou else { return try await YouTube.search(topic, videosOnly: true) }
            let page = try await YouTube.home()
            await MainActor.run { isNew = page.items.isEmpty }
            return page.items.isEmpty ? try await YouTube.search("music", videosOnly: true) : page
        } more: { key in
            isForYou && !isNew ? try await YouTube.moreBrowse(key) : try await YouTube.search("", more: key)
        }
    }
}
