import SwiftUI

struct SearchView: View {
    @Environment(Library.self) private var library
    @State private var words = ""
    @State private var asked = ""
    @State private var suggestions: [String] = []
    @State private var feed = Feed()
    @State private var showsField = true
    /// Past searches and suggestions stay until you search or cancel, also when scrolling hides the keyboard.
    @State private var showsIdeas = true
    @FocusState private var isTyping: Bool

    var body: some View {
        // One field for both lists. A field of their own each would drop the keyboard when they switch.
        ZStack {
            ScrollView { FeedList(feed: feed, emptyText: "No videos found") { search(asked) } }.accessibilityHidden(showsIdeas)
            if showsIdeas { ideas.background(Color(.systemBackground).ignoresSafeArea()) }
        }
        .floatingTop(isShown: Binding { showsField || showsIdeas } set: { showsField = $0 }) { field }
        .keepsAlive(feed) { if !asked.isEmpty { await load() } }
        .onChange(of: isTyping) { if isTyping { showsIdeas = true } }
        .task { if asked.isEmpty { try? await Task.sleep(for: .milliseconds(350)); isTyping = true } }
        .task(id: showsIdeas ? words : nil) {
            let typed = words.trimmingCharacters(in: .whitespaces)
            guard showsIdeas, !typed.isEmpty else { suggestions = []; return }
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled, let found = try? await YouTube.suggestions(typed), !Task.isCancelled else { return }
            suggestions = found
        }
    }

