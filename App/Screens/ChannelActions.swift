import SwiftUI

/// What you can do with a channel. The same items in every menu that is about one.
struct ChannelActions: View {
    @Environment(Library.self) private var library
    @Environment(Account.self) private var account
    @Environment(Router.self) private var router
    let channel: Channel
    /// What YouTube said about this channel, where it is known.
    var isSubscribed = false

    var body: some View {
        if library.rules.blocks(channel) {
            Button("Unblock channel", systemImage: "eye") { withAnimation(.snappy) { library.change { $0.unblock(channel) } } }
        } else {
            // Whether you are subscribed is only sure once your channels are loaded; the channel's page always knows.
            let isSubscribed = account.isSignedIn && account.isSubscribed(to: channel, known: isSubscribed)
            let isFollowed = library.follows(channel)
            if account.isSignedIn && !isSubscribed { Button("Subscribe", systemImage: "person.badge.plus") { account.subscribe(to: channel, true) } }
            if isFollowed && !isSubscribed {
                Button("Stop following", systemImage: "person.badge.minus") { library.toggleFollow(channel) }
            } else if !account.isSignedIn {
                Button("Follow channel", systemImage: "person.badge.plus") { library.toggleFollow(channel) }
            }
            if isFollowed || isSubscribed { groups }
            Button("Block channel", systemImage: "nosign", action: block)
        }
    }

    private var groups: some View {
        Menu("Groups", systemImage: "folder") {
            ForEach(library.rules.groups) { group in
                Toggle(group.name, isOn: Binding { group.has(channel) } set: { _ in library.change { $0.toggle(channel, in: group) } })
            }
            .menuActionDismissBehavior(.disabled)
            Divider()
            Button("New group", systemImage: "plus") { router.editsGroup = ChannelGroup(channels: [channel.id]) }
        }
    }

    private func block() {
        withAnimation(.snappy) { library.change { $0.block(channel) } }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        router.offerUndo("Blocked \(channel.name.isEmpty ? "this channel" : channel.name)") { [library, channel] in
            withAnimation(.snappy) { library.change { $0.unblock(channel) } }
        }
    }
}

/// Says what was done and takes it back.
struct UndoPill: View {
    let text: String
    let undo: () -> Void
    /// Tells VoiceOver, and waits as long as it stays. Finding it with VoiceOver takes longer.
    static func stay(_ text: String) async {
        UIAccessibility.post(notification: .announcement, argument: text)
        try? await Task.sleep(for: .seconds(UIAccessibility.isVoiceOverRunning ? 15 : 5))
    }
    var body: some View {
        Button(action: undo) {
            HStack(spacing: 8) { Text(text).foregroundStyle(.white).lineLimit(1); Text("Undo").foregroundStyle(.red).fixedSize() }.font(.footnote.weight(.semibold))
                .padding(.horizontal, 14).frame(minHeight: 36).background(Color(white: 0.11).opacity(0.94), in: .capsule)
                .overlay { Capsule().strokeBorder(.white.opacity(0.14)) } // Its edge on a black screen.
                .frame(minHeight: 44).contentShape(.rect)
        }
        .buttonStyle(.plain).accessibilityLabel("\(text). Undo")
        .transition(.opacity)
    }
}

extension View {
    /// Your rules, the group editor and Undo. Only the screen in front may show them.
    func showsRules(isInFront: Bool, undoAbove space: CGFloat) -> some View { modifier(ShowsRules(isInFront: isInFront, space: space)) }
}

private struct ShowsRules: ViewModifier {
    @Environment(Router.self) private var router
    let isInFront: Bool
    let space: CGFloat

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if isInFront, let undo = router.undo { UndoPill(text: undo.text) { router.takeBack() }.padding(.horizontal, 20).padding(.bottom, space).id(undo.id) }
            }
            .animation(.easeOut(duration: 0.18), value: router.undo?.id)
            .sheet(isPresented: Binding { isInFront && router.showsRules } set: { if !$0 && isInFront { router.showsRules = false } }) { RulesView() }
            .sheet(item: Binding { isInFront ? router.editsGroup : nil } set: { if $0 == nil && isInFront { router.editsGroup = nil } }) { GroupEditor(group: $0) }
    }
}

/// A channel as one line of a list.
struct ChannelLine: View {
    let channel: Channel
    var detail = ""
    var body: some View {
        HStack(spacing: 12) {
            Avatar(url: channel.avatar, size: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text(channel.name.isEmpty ? "Unknown channel" : channel.name).foregroundStyle(Color.primary).lineLimit(2)
                if !detail.isEmpty { Text(detail).font(.footnote).foregroundStyle(.secondary) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// A line with a round tick, for choosing several.
struct TickRow<Label: View>: View {
    let isOn: Bool
    let toggle: () -> Void
    @ViewBuilder let label: Label
    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 12) {
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(isOn ? Color.red : .secondary)
                label
            }
            .contentShape(.rect)
        }
        .accessibilityAddTraits(isOn ? .isSelected : []).sensoryFeedback(.selection, trigger: isOn)
    }
}
