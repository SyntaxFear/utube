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

