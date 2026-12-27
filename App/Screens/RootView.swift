import SwiftUI

/// Which tab is open, and which channel or playlist is open inside it.
@MainActor @Observable
final class Router {
    enum Tab: Hashable, CaseIterable { case home, following, offline, you, search }
    enum Place: Hashable { case channel(Channel), playlist(Playlist), playlists }

    var tab = Tab.home
    var paths: [Tab: [Place]] = [:]
    /// The group that is open in Following. Nothing means all channels.
    var group: ChannelGroup.ID?
    var showsRules = false
    /// The group that is being made or changed.
    var editsGroup: ChannelGroup?

    struct Undo {
        let id = UUID()
        let text: String
        let action: () -> Void
    }
    /// What was just done and can be taken back, for a few seconds.
    private(set) var undo: Undo?
    func offerUndo(_ text: String, _ action: @escaping () -> Void) {
        let new = Undo(text: text, action: action)
        undo = new
        Task {
            await UndoPill.stay(text)
            if undo?.id == new.id { undo = nil }
        }
    }
    func takeBack() { undo?.action(); undo = nil }

    func open(_ place: Place) {
        if paths[tab]?.last != place { paths[tab, default: []].append(place) }
    }
    func path(_ tab: Tab) -> Binding<[Place]> {
        Binding { self.paths[tab] ?? [] } set: { self.paths[tab] = $0 }
    }
}

struct RootView: View {
    @Environment(Player.self) private var player
    @Environment(Router.self) private var router
    @Environment(SongPlayer.self) private var songs
    @Namespace private var space

    var body: some View {
        @Bindable var player = player
        @Bindable var router = router
        @Bindable var songs = songs
        TabView(selection: $router.tab) {
            Tab("Home", systemImage: "house", value: .home) { stack(.home) { HomeView() } }
            Tab("Following", systemImage: "person.2", value: .following) { stack(.following) { FollowingView() } }
            Tab("Offline", systemImage: "arrow.down.circle", value: .offline) { stack(.offline) { OfflineView() } }
            Tab("You", systemImage: "person.crop.circle", value: .you) { stack(.you) { YouView() } }
            Tab("Search", systemImage: "magnifyingglass", value: .search, role: .search) { stack(.search) { SearchView() } }
        }
        .tint(.red)
        .tabBarMinimizeBehavior(.onScrollDown)
        .tabViewBottomAccessory(isEnabled: player.video != nil || songs.song != nil) {
            // Only one of them ever plays.
            Group { if songs.song != nil { SongMiniPlayer() } else { MiniPlayer() } }.matchedTransitionSource(id: "player", in: space)
        }
        // Opening and closing the big player, by a tap or a swipe.
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.6), trigger: player.isOpen || songs.isOpen)
        .savesVideos(isInFront: !player.isOpen)
        .showsRules(isInFront: !player.isOpen && !songs.isOpen, undoAbove: player.video != nil || songs.song != nil ? 124 : 66)
        .fullScreenCover(isPresented: $player.isOpen) {
            PlayerView().navigationTransition(.zoom(sourceID: "player", in: space))
        }
        .fullScreenCover(isPresented: $songs.isOpen) {
            SongPlayerView().navigationTransition(.zoom(sourceID: "player", in: space))
        }
    }

    private func stack(_ tab: Router.Tab, @ViewBuilder root: () -> some View) -> some View {
        NavigationStack(path: router.path(tab)) {
            root().navigationDestination(for: Router.Place.self) { place in
                switch place {
                case .channel(let channel): ChannelView(channel: channel)
                case .playlist(let playlist): PlaylistView(playlist: playlist)
                case .playlists: AllPlaylistsView()
                }
            }
        }
    }
}
