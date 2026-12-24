import Foundation

/// What you think of a video, in YouTube's own words.
enum Rating: String { case none = "INDIFFERENT", like = "LIKE", dislike = "DISLIKE" }

/// One of your playlists, and whether a certain video is in it.
struct SaveOption: Identifiable, Hashable {
    let id: String
    var title: String
    var isPrivate = false
    var isIn = false
}

/// Everything here needs you to be signed in.
extension YouTube {
    /// The only things the app ever changes on your account, and only when you tap them.
    enum Change: Equatable {
        case rate(video: String, Rating)
        case subscribe(channel: String, Bool)
        case keep(playlist: String, Bool)
        case put(video: String, playlist: String, Bool)

        var question: (what: String, details: [String: Any]) {
            switch self {
            case .rate(let video, let rating):
                (rating == .like ? "like/like" : rating == .dislike ? "like/dislike" : "like/removelike", ["target": ["videoId": video]])
            case .subscribe(let channel, let on): (on ? "subscription/subscribe" : "subscription/unsubscribe", ["channelIds": [channel]])
            case .keep(let playlist, let on): (on ? "like/like" : "like/removelike", ["target": ["playlistId": playlist]])
            case .put(let video, let playlist, let on):
                ("browse/edit_playlist", ["playlistId": playlist, "actions": [on
                    ? ["action": "ACTION_ADD_VIDEO", "addedVideoId": video]
                    : ["action": "ACTION_REMOVE_VIDEO_BY_VIDEO_ID", "removedVideoId": video]]])
            }
        }
    }

    static func make(_ change: Change) async throws {
        let (what, details) = change.question
        let answer = try await askSignedIn(what, details)
        // Playlists answer politely even when nothing was changed.
        if let status = answer["status"].string, status != "STATUS_SUCCEEDED" { throw Problem.notDone }
    }

    static func askSignedIn(_ what: String, _ question: [String: Any]) async throws -> JSON {
        let account = await accountHeaders()
        guard !account.isEmpty else { throw Problem.signedOut }
        do {
            let answer = try await ask(what, question, patience: 15, account: account)
            if answer["responseContext"].first("loggedOut").raw as? Bool == true { throw Problem.signedOut }
            return answer
        } catch Problem.refused(401) { throw Problem.signedOut }
    }

    /// Your own playlists and the ones you saved. Liked videos and Watch later have their own place.
    static func myPlaylists() async throws -> [Playlist] {
        let library = try await askSignedIn("browse", ["browseId": "FElibrary"])
        var items = Reader.page(library).items
        // The library only shows the first few.
        if let all = Reader.allPlaylists(library) { items = ((try? await everything(all)) ?? []) + items }
        var seen: Set = ["LL", "WL"]
        return items.compactMap { if case .playlist(let p) = $0, seen.insert(p.id).inserted { p } else { nil } }
    }

    static func myChannels() async throws -> [Channel] {
        try await everything(["browseId": "FEchannels"]).compactMap { if case .channel(let c) = $0 { c } else { nil } }
    }

    static func newFromMyChannels() async throws -> Page { Reader.page(try await askSignedIn("browse", ["browseId": "FEsubscriptions"])) }

    private static func everything(_ list: [String: Any]) async throws -> [FeedItem] {
        var page = Reader.page(try await askSignedIn("browse", list))
        var items = page.items
        // Thousands of channels would only be a broken "more" key.
        for _ in 0..<20 {
            guard let more = page.more else { break }
            page = Reader.page(try await askSignedIn("browse", ["continuation": more]))
            if page.items.isEmpty { break }
            items += page.items
        }
        var seen = Set<String>()
        return items.filter { seen.insert($0.id).inserted }
    }

    static func saveOptions(for video: String) async throws -> [SaveOption] {
        Reader.saveOptions(try await askSignedIn("playlist/get_add_to_playlist", ["videoIds": [video]]))
    }

    /// Private, like everything else in this app. It can be changed on YouTube.
    static func newPlaylist(_ title: String, with video: String) async throws -> String {
        let answer = try await askSignedIn("playlist/create", ["title": title, "videoIds": [video], "privacyStatus": "PRIVATE"])
        guard let id = answer["playlistId"].string else { throw Problem.notDone }
        return id
    }
}
