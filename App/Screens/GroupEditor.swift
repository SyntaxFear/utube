import SwiftUI

/// Makes a group of channels, or changes one.
struct GroupEditor: View {
    @Environment(Library.self) private var library
    @Environment(Account.self) private var account
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss
    @State private var group: ChannelGroup
    /// As it was. Every group that exists has a name.
    private let old: ChannelGroup
    private var isNew: Bool { old.name.isEmpty }
    @State private var words = ""
    @State private var asksToDelete = false
    @FocusState private var isNaming: Bool

    private var name: String { group.name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var problem: String? { library.rules.problem(with: name, for: group) }
    private var channels: [Channel] {
        library.following(with: account.channels).filter { words.isEmpty || $0.name.localizedStandardContains(words) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    init(group: ChannelGroup) {
        _group = State(initialValue: group)
        old = group
    }

    var body: some View {
        NavigationStack {
            List {
                Section { TextField("Name, for example Music", text: $group.name).focused($isNaming).submitLabel(.done) } footer: { if let problem { Text(problem).foregroundStyle(.red) } }
                Section("Channels") {
                    ForEach(channels) { channel in
                        TickRow(isOn: group.has(channel)) { group.toggle(channel) } label: { ChannelLine(channel: channel) }
                    }
                    if account.isSignedIn && !account.knowsChannels {
                        Text(account.listsProblem ?? "Your subscriptions are still loading.").foregroundStyle(.secondary)
                    } else if channels.isEmpty { Text(words.isEmpty ? "You don't follow any channels yet." : "No channel with this name.").foregroundStyle(.secondary) }
                }
                if !isNew {
                    Button("Delete group", role: .destructive) { asksToDelete = true }
                        .confirmationDialog("Delete “\(group.name)”?", isPresented: $asksToDelete, titleVisibility: .visible) {
                            Button("Delete group", role: .destructive) { library.change { $0.groups.removeAll { $0.id == group.id } }; dismiss() }
                        } message: { Text("You still follow its channels.") }
                }
            }
            .modifier(FindsChannels(words: $words, isNeeded: library.following(with: account.channels).count > 12))
            .navigationTitle(isNew ? "New group" : "Edit group").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", systemImage: "xmark") { dismiss() }.tint(.primary) }
                ToolbarItem(placement: .confirmationAction) { Button("Done", systemImage: "checkmark", action: save).disabled(name.isEmpty || problem != nil) }
            }
        }
        .tint(.red)
        .interactiveDismissDisabled(group != old) // A swipe would throw your choice away.
        .onAppear { if isNew { isNaming = true } }
    }

    private func save() {
        group.name = name
        library.change { $0.save(group) }
        router.group = group.id
        dismiss()
    }
}

/// A search field, but only for lists where scrolling takes long.
private struct FindsChannels: ViewModifier {
    @Binding var words: String
    let isNeeded: Bool
    func body(content: Content) -> some View { if isNeeded { content.searchable(text: $words, prompt: "Find a channel") } else { content } }
}
