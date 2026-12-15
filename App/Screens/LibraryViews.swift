import SwiftUI

/// Followed channels and their newest videos. Following is kept on the phone, no account needed.
struct FollowingView: View {
    @Environment(Library.self) private var library
    @Environment(Account.self) private var account
    @Environment(Router.self) private var router
    @Environment(\.dynamicTypeSize) private var size
    @State private var feed = Feed()
    @State private var loaded: Set<String>?
    @State private var place = ScrollPosition(edge: .top)

    /// Channels followed on this phone only, so not among your subscriptions.
    private var onlyHere: [Channel] { library.following.filter { !account.channels.contains($0) } }
    private var channels: [Channel] { account.channels + onlyHere }

