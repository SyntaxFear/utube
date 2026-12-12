import Foundation

struct Video: Codable, Hashable, Identifiable {
    let id: String
    var title: String
    var channel = ""
    var channelID: String?
    var avatar: URL?
    var views = ""
    var published = ""
    var length = ""
    var isLive = false
    var picture: URL?

    var thumbnail: URL { picture ?? URL(string: "https://i.ytimg.com/vi/\(id)/hqdefault.jpg")! }
    var link: URL { URL(string: "https://youtu.be/\(id)")! }
    var details: String { [views, published].filter { !$0.isEmpty }.joined(separator: " · ") }
    var channelLink: Channel? { channelID.map { Channel(id: $0, name: channel, avatar: avatar) } }
}

struct Channel: Codable, Hashable, Identifiable {
    let id: String
    var name: String
    var avatar: URL?
    var subscribers = ""

    // The same channel can arrive with or without its subscriber count.
    static func == (a: Channel, b: Channel) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

struct Playlist: Hashable, Identifiable {
    let id: String
    var title: String
    var channel = ""
    var count = ""
    var picture: URL?
}

enum FeedItem: Hashable, Identifiable {
    case video(Video), channel(Channel), playlist(Playlist)

    var id: String {
        switch self {
        case .video(let v): v.id
        case .channel(let c): c.id
        case .playlist(let p): p.id
        }
    }
    var video: Video? { if case .video(let v) = self { v } else { nil } }
}

/// One screenful of a list, and the key for asking YouTube for the rest of it.
struct Page {
    var items: [FeedItem] = []
    var more: String?
    /// Something to tell about this list, for example that a part is missing.
    var notice: String?
    /// One of your own playlists, so videos can be taken out.
    var isMine = false
    var videos: [Video] { items.compactMap(\.video) }
}

