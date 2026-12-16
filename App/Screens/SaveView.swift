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

