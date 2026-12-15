import SwiftUI

struct HomeView: View {
    fileprivate static let topics = ["For you", "Music", "News", "Podcasts", "Football", "Gaming", "Documentaries", "Technology", "Cooking", "Comedy"]
    fileprivate static let forYou = topics[0]
    @State private var topic = forYou
    /// Topics opened so far. They stay as they are, so going back to one is instant and at the same place.
    @State private var opened = [forYou]
    @State private var showsTopics = true

    var body: some View {
        ZStack {
            ForEach(opened, id: \.self) { name in
                TopicList(topic: name, isShown: name == topic, showsTopics: $showsTopics)
                    .opacity(name == topic ? 1 : 0).allowsHitTesting(name == topic).accessibilityHidden(name != topic)
            }
        }
        .floatingTop(isShown: showsTopics) { topics }
    }

    private var topics: some View {
        ScrollView(.horizontal) {
            GlassEffectContainer(spacing: 0) {
                HStack(spacing: 8) {
                    ForEach(Self.topics, id: \.self) { name in
                        let isChosen = name == topic
                        Button {
                            if !opened.contains(name) { opened.append(name) }
                            topic = name
                        } label: {
                            Text(name).font(.subheadline.weight(.medium))
                                .foregroundStyle(isChosen ? Color(.systemBackground) : .primary)
                                .padding(.horizontal, 13).padding(.vertical, 7)
                                .glassEffect(isChosen ? .regular.tint(.primary).interactive() : .regular.interactive(), in: .capsule)
                                .padding(.vertical, 5).contentShape(.rect) // Easy to hit, though it looks small.
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isChosen ? .isSelected : [])
                    }
                }
                .padding(.horizontal)
            }
        }
        .scrollIndicators(.hidden)
    }
}

