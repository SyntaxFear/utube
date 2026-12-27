import SwiftUI

/// Everything you decided yourself, in one place.
struct RulesView: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var size
    @State private var typed = ""
    @FocusState private var isTyping: Bool

    var body: some View {
        let rules = library.rules
        NavigationStack {
            List {
                Section {
                    Toggle("Hide AI videos", isOn: Binding { rules.hidesAI } set: { on in library.change { $0.hidesAI = on } })
                } footer: { Text("Hides videos that YouTube labels as made with AI. YouTube labels only some of them, so others can still appear. Lists need about a second longer.") }
                Section {
                    HStack {
                        TextField("Word or phrase", text: $typed).focused($isTyping).submitLabel(.done).autocorrectionDisabled().textInputAutocapitalization(.never)
                            .onSubmit(addWords)
                        if !typed.isEmpty { Button("Add", action: addWords).fontWeight(.semibold) }
                    }
                    ForEach(rules.blockedWords, id: \.self) { word in
                        Text(word).swipeActions { Button("Remove", role: .destructive) { library.change { $0.blockedWords.removeAll { $0 == word } } } }
                    }
                } header: { Text("Blocked words") } footer: {
                    Text("Hides videos with this word in the title or the channel's name. Only whole words count: “art” doesn't hide “party”. With a star, “prank*” also hides “pranks”. Swipe a word to remove it.")
                }
                Section {
                    if rules.blockedChannels.isEmpty { Text("None yet. Hold a video and choose Block channel.").foregroundStyle(.secondary) }
                    ForEach(rules.blockedChannels) { channel in
                        let line = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
                        line { ChannelLine(channel: channel); FollowButton(channel: channel) }
                    }
                } header: { Text("Blocked channels") } footer: {
                    Text("Blocked videos disappear from Home, Following, Search and suggestions, and never play by themselves. Your playlists, history and queue stay as they are.")
                }
                Section { SkipToggles() } header: { Text("Skip parts of videos") } footer: { Text("The times come from SponsorBlock, where viewers note them. Not every video has them.") }
                if !rules.kept.isEmpty {
                    Section {
                        ForEach(rules.kept) { settings in
                            ChannelLine(channel: settings.channel, detail: settings.inWords)
                                .swipeActions { Button("Remove", role: .destructive) { library.change { $0.forgetSettings(of: settings.id) } } }
                        }
                    } header: { Text("Kept for a channel") } footer: { Text("Set in the player's settings. Swipe a channel to remove it.") }
                }
            }
            .animation(.snappy, value: rules)
            .navigationTitle("Your rules").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done", systemImage: "checkmark") { dismiss() } } }
        }
        .tint(.red)
        .onDisappear(perform: addWords) // Also when you swipe it down.
    }

    private func addWords() {
        library.change { $0.block(words: typed) }
        typed = ""
    }
}

/// Which parts are jumped over, for the player's menu and for your rules.
struct SkipToggles: View {
    @Environment(Player.self) private var player
    var body: some View {
        ForEach(Sponsors.Kind.allCases, id: \.self) { kind in
            Toggle(kind.title, isOn: Binding { player.skips.contains(kind) } set: { if $0 { player.skips.insert(kind) } else { player.skips.remove(kind) } })
        }
    }
}

extension KeptSettings {
    /// "1.5× · English captions · 1080p"
    var inWords: String {
        let language = Locale(identifier: "en").localizedString(forIdentifier: caption) ?? caption
        return [speed == 1 ? "Normal speed" : "\(speed.formatted())×", caption.isEmpty ? "" : "\(language) captions",
                quality == "auto" ? "" : qualityNames[quality] ?? quality].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}
