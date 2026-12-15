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

