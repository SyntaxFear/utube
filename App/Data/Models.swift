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
    /// The name that belongs to `channelID`, when two channels made the video together and `channel` names both.
    var owner: String?

    var thumbnail: URL { picture ?? URL(string: "https://i.ytimg.com/vi/\(id)/hqdefault.jpg")! }
    var link: URL { URL(string: "https://youtu.be/\(id)")! }
    var details: String { [views, published].filter { !$0.isEmpty }.joined(separator: " · ") }
    var channelLink: Channel? { channelID.map { Channel(id: $0, name: owner ?? channel, avatar: avatar) } }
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
    /// Of its maker, where YouTube tells.
    var channelID: String?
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

/// A place in a description that can be tapped. YouTube shortens the visible text, so the real
/// address comes with it. Videos, times and channels use the app's own "quiettube:" addresses.
struct TextLink: Hashable {
    var start: Int
    var length: Int
    var url: URL
}

extension Video {
    // Parts that are missing, because an older version saved the file, get their usual value.
    init(from decoder: Decoder) throws {
        let parts = try decoder.container(keyedBy: CodingKeys.self)
        id = try parts.decode(String.self, forKey: .id)
        title = try parts.decodeIfPresent(String.self, forKey: .title) ?? ""
        channel = try parts.decodeIfPresent(String.self, forKey: .channel) ?? ""
        channelID = try parts.decodeIfPresent(String.self, forKey: .channelID)
        avatar = try parts.decodeIfPresent(URL.self, forKey: .avatar)
        views = try parts.decodeIfPresent(String.self, forKey: .views) ?? ""
        published = try parts.decodeIfPresent(String.self, forKey: .published) ?? ""
        length = try parts.decodeIfPresent(String.self, forKey: .length) ?? ""
        isLive = try parts.decodeIfPresent(Bool.self, forKey: .isLive) ?? false
        picture = try parts.decodeIfPresent(URL.self, forKey: .picture)
        owner = try parts.decodeIfPresent(String.self, forKey: .owner)
    }
}

extension Channel {
    init(from decoder: Decoder) throws {
        let parts = try decoder.container(keyedBy: CodingKeys.self)
        id = try parts.decode(String.self, forKey: .id)
        name = try parts.decodeIfPresent(String.self, forKey: .name) ?? ""
        avatar = try parts.decodeIfPresent(URL.self, forKey: .avatar)
        subscribers = try parts.decodeIfPresent(String.self, forKey: .subscribers) ?? ""
    }
}

struct WatchInfo {
    var title = ""
    var channel: Channel?
    var views = ""
    var date = ""
    var likes = ""
    var rating = Rating.none
    var isSubscribed = false
    var about = ""
    var aboutLinks: [TextLink] = []
    /// Songs that go on in the same style. YouTube only offers this for music.
    var mix: [Video] = []
    var related = Page()
    var comments: String?
}

struct Comment: Identifiable, Hashable {
    let id: String
    var author: String
    var avatar: URL?
    var text: String
    var date: String
    var likes: String
    var replyCount: Int
}

struct ChannelPage {
    enum Tab: String, CaseIterable { case videos = "Videos", streams = "Live", playlists = "Playlists" }
    var channel: Channel
    var tabs: [Tab: String] = [:]
    var isSubscribed = false
    var page = Page()
}
