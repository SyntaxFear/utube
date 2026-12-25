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

    private var field: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search YouTube", text: $words)
                    .focused($isTyping).submitLabel(.search).autocorrectionDisabled()
                    .onSubmit { search(words) }
                if !words.isEmpty {
                    Button { words = ""; isTyping = true } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary).frame(width: 44, height: 40).contentShape(.rect) }
                        .buttonStyle(.plain).accessibilityLabel("Clear")
                }
            }
            .padding(.leading, 12).padding(.trailing, words.isEmpty ? 12 : 4).frame(minHeight: 40)
            .glassEffect(.regular.interactive(), in: .capsule)
            if showsIdeas && (isTyping || !asked.isEmpty) {
                Button("Cancel") { words = asked; isTyping = false; showsIdeas = asked.isEmpty }.frame(minHeight: 44)
            }
        }
        .padding(.horizontal).padding(.vertical, 4)
        .animation(.snappy(duration: 0.2), value: showsIdeas)
    }

    private var ideas: some View {
        List {
            if words.isEmpty && library.searches.isEmpty {
                ScreenNote(title: "Search YouTube", icon: "magnifyingglass", text: "Songs, videos, channels and playlists.", share: 0.9).noteRow()
            } else if words.isEmpty {
                ForEach(library.searches, id: \.self) { old in
                    row(old, "clock.arrow.circlepath").listRowSeparator(old == library.searches.first ? .hidden : .automatic, edges: .top).swipeActions { Button("Remove", role: .destructive) { library.forgetSearch(old) } }
                }
            } else {
                ForEach(suggestions, id: \.self) { row($0, "magnifyingglass").listRowSeparator($0 == suggestions.first ? .hidden : .automatic, edges: .top) }
            }
        }
        .listStyle(.plain).measuresNotes()
        .scrollDismissesKeyboard(.immediately)
    }

    private func row(_ text: String, _ icon: String) -> some View {
        Button { search(text) } label: {
            Label { Text(text).foregroundStyle(.primary) } icon: { Image(systemName: icon).foregroundStyle(.secondary) }
                .frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func search(_ text: String) {
        let text = text.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        words = text
        asked = text
        isTyping = false
        showsIdeas = false
        showsField = true
        library.rememberSearch(text)
        Task { await load() }
    }

    private func load() async {
        let text = asked
        await feed.start { try await YouTube.search(text) } more: { try await YouTube.search("", more: $0) }
    }
}
