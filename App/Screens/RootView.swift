import SwiftUI

/// Which tab is open, and which channel or playlist is open inside it.
@MainActor @Observable
final class Router {
    enum Tab: Hashable, CaseIterable { case home, following, offline, you, search }
    enum Place: Hashable { case channel(Channel), playlist(Playlist), playlists }

    var tab = Tab.home
    var paths: [Tab: [Place]] = [:]

    func open(_ place: Place) {
        if paths[tab]?.last != place { paths[tab, default: []].append(place) }
    }
