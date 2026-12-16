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

