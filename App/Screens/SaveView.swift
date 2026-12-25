import SwiftUI

/// Like, Dislike and Save under a video, when you are signed in.
struct AccountPills: View {
    @Environment(Account.self) private var account
    let video: Video
    /// Missing until YouTube has said it.
    let known: Rating?

    var body: some View {
        Group { ratings(known ?? .none) }.disabled(known == nil)
        Button { account.saving = video } label: { PillLabel(title: "Save", icon: "text.badge.plus") }
            .accessibilityLabel("Save to a playlist")
    }

    @ViewBuilder private func ratings(_ known: Rating) -> some View {
        let rating = account.rating(of: video.id, known: known)
        Button { account.rate(video.id, rating == .like ? .none : .like, known: known) } label: {
            PillLabel(title: rating == .like ? "Liked" : "Like", icon: rating == .like ? "hand.thumbsup.fill" : "hand.thumbsup")
        }
        .accessibilityLabel("Like").accessibilityAddTraits(rating == .like ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: rating)
        Button { account.rate(video.id, rating == .dislike ? .none : .dislike, known: known) } label: {
            PillLabel(title: "", icon: rating == .dislike ? "hand.thumbsdown.fill" : "hand.thumbsdown")
        }
        .accessibilityLabel("Dislike").accessibilityAddTraits(rating == .dislike ? .isSelected : [])
    }
}

/// Your playlists, with a tick at the ones that have this video.
private struct SaveView: View {
    @Environment(Account.self) private var account
    @Environment(\.dismiss) private var dismiss
    let video: Video
    @State private var options: [SaveOption]?
    @State private var problem: String?
    @State private var isLoading = false
    @State private var asksForName = false
    @State private var name = ""
    @State private var isCreating = false

    var body: some View {
        NavigationStack {
            List {
                if let options {
                    ForEach(options) { option in
                        let isIn = account.isIn(video.id, option)
                        Button { account.put(video.id, in: option.id, !isIn) } label: {
                            HStack(spacing: 12) {
                                Image(systemName: isIn ? "checkmark.circle.fill" : "circle").font(.title3)
                                    .foregroundStyle(isIn ? Color.red : .secondary)
                                Text(option.title).foregroundStyle(Color.primary)
                                Spacer()
                                if option.isPrivate { Image(systemName: "lock").font(.footnote).foregroundStyle(.secondary).accessibilityLabel("Private") }
                            }
                            .contentShape(.rect)
                        }
                        .accessibilityAddTraits(isIn ? .isSelected : []).sensoryFeedback(.selection, trigger: isIn)
                    }
                    Button { name = ""; asksForName = true } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "plus.circle").font(.title3)
                            Text("New playlist")
                            if isCreating { Spacer(); ProgressView() }
                        }
                    }
                    .disabled(isCreating)
                } else if let problem {
                    ScreenNote(title: "Can't load your playlists", icon: "exclamationmark.triangle", text: problem, share: 0.85) {
                        RetryButton(isBusy: isLoading) { Task { await load() } }
                    }
                    .noteRow()
                } else { InTheMiddle(share: 0.85) { ProgressView().controlSize(.large) }.noteRow() }
            }
            .listStyle(.plain).measuresNotes()
            .navigationTitle("Save to").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .alert("New playlist", isPresented: $asksForName) {
                TextField("Name", text: $name)
                Button("Create") { create() }.disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                Button("Cancel", role: .cancel) {}
            } message: { Text("It will be private, with this video in it.") }
        }
        .tint(.red)
        .accountProblems()
        .task { if options == nil { await load() } }
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        #if DEBUG
        if TestSupport.pretendsAccount { options = [SaveOption(id: "WL", title: "Watch later", isPrivate: true)] + account.playlists.map { SaveOption(id: $0.id, title: $0.title, isPrivate: true, isIn: $0.id == "PL1") }; return }
        #endif
        do { options = try await YouTube.saveOptions(for: video.id); account.freshOptions() } catch {
            if problem != nil { try? await Task.sleep(for: .seconds(0.6)) } // Seen to have tried.
            problem = plainWords(error)
        }
    }

    private func create() {
        let title = name.trimmingCharacters(in: .whitespaces)
        isCreating = true
        Task {
            do {
                let id = try await YouTube.newPlaylist(title, with: video.id)
                options?.append(SaveOption(id: id, title: title, isPrivate: true, isIn: true))
                await account.refresh()
            } catch { account.problem = plainWords(error) }
            isCreating = false
        }
    }
}

extension View {
    /// The sheet for saving. Only the screen in front may show it.
    func savesVideos(isInFront: Bool) -> some View { modifier(SavesVideos(isInFront: isInFront)) }
    /// Says when YouTube refused a change.
    func accountProblems(isInFront: Bool = true) -> some View { modifier(AccountProblems(isInFront: isInFront)) }
}

private struct SavesVideos: ViewModifier {
    @Environment(Account.self) private var account
    let isInFront: Bool
    func body(content: Content) -> some View {
        content
            .sheet(item: Binding { isInFront ? account.saving : nil } set: { if $0 == nil && isInFront { account.saving = nil } }) {
                SaveView(video: $0).presentationDetents([.medium, .large]).presentationBackground(Color(.systemBackground))
            }
            .accountProblems(isInFront: isInFront && account.saving == nil)
    }
}

private struct AccountProblems: ViewModifier {
    @Environment(Account.self) private var account
    let isInFront: Bool
    func body(content: Content) -> some View {
        content.alert("That didn't work", isPresented: Binding { isInFront && account.problem != nil } set: { if !$0 && isInFront { account.problem = nil } }) {
            Button("OK") {}
        } message: { Text(account.problem ?? "") }
    }
}

/// Liked videos, Watch later and your playlists, at the top of You.
struct MyPlaylists: View {
    @Environment(Account.self) private var account
    @Environment(Router.self) private var router

    @Environment(\.dynamicTypeSize) private var size
    private var width: CGFloat { size.isAccessibilitySize ? 240 : 142 }

    static let liked = Playlist(id: "LL", title: "Liked videos")
    static let later = Playlist(id: "WL", title: "Watch later")

    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 12) {
                card(Self.liked, icon: "hand.thumbsup.fill")
                card(Self.later, icon: "clock.fill")
                ForEach(account.playlists.prefix(12)) { card($0) }
                if account.playlists.count > 12 { card(Playlist(id: "", title: "Show all", count: "\(account.playlists.count) playlists"), icon: "square.grid.2x2.fill", place: .playlists) }
            }
            .padding(.horizontal)
        }
        .scrollIndicators(.hidden)
    }

    private func card(_ playlist: Playlist, icon: String? = nil, place: Router.Place? = nil) -> some View {
        Button { router.open(place ?? .playlist(playlist)) } label: {
            VStack(alignment: .leading, spacing: 6) {
                ZStack {
                    if let icon {
                        Color(.secondarySystemFill)
                        Image(systemName: icon).font(.title2).foregroundStyle(.red)
                    } else { RemoteImage(url: playlist.picture, width: 160) }
                }
                .frame(width: width, height: width * 9 / 16).clipShape(.rect(cornerRadius: 10))
                Text(playlist.title).font(.subheadline.weight(.semibold)).lineLimit(2).multilineTextAlignment(.leading)
                if !playlist.count.isEmpty { Text(playlist.count).font(.caption).foregroundStyle(.secondary) }
            }
            .frame(width: width, alignment: .topLeading).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

struct AllPlaylistsView: View {
    @Environment(Account.self) private var account
    var body: some View {
        ScrollView {
            if account.playlists.isEmpty { ScreenNote(title: "No playlists yet", icon: "square.grid.2x2", text: "Playlists you save or make on YouTube appear here.") }
            LazyVStack(spacing: 14) { ForEach(account.playlists) { PlaylistRow(playlist: $0) } }.padding()
        }
        .navigationTitle("Playlists").navigationBarTitleDisplayMode(.inline)
        .refreshable { await account.refresh() }
    }
}
