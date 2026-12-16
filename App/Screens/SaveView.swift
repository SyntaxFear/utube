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
                        .accessibilityAddTraits(isIn ? .isSelected : [])
                    }
                    Button { name = ""; asksForName = true } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "plus.circle").font(.title3)
                            Text("New playlist")
                            if isCreating { Spacer(); ProgressView() }
                        }
                    }
                    .disabled(isCreating)
                }
            }
            .listStyle(.plain)
            .overlay {
                if let problem {
                    ContentUnavailableView { Label("Can't load your playlists", systemImage: "exclamationmark.triangle") }
                        description: { Text(problem) } actions: { Button("Try again") { Task { await load() } }.buttonStyle(.borderedProminent) }
                } else if options == nil { ProgressView().controlSize(.large) }
            }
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

