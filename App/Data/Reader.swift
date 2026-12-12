import Foundation

/// Turns YouTube's answers into videos, channels, playlists and comments.
/// If a list in the app is suddenly empty, YouTube renamed something here: run Tests/check.sh.
enum Reader {
    // Ads, Shorts, menus and page furniture.
    private static let skipped: Set<String> = [
        "adSlotRenderer", "gridShelfViewModel", "reelShelfRenderer", "shortsLockupViewModel", "menu", "menuButton",
        "engagementPanels", "topbar", "header", "frameworkUpdates", "responseContext", "microformat",
    ]

    static func page(_ json: JSON) -> Page {
        var page = Page()
        var seen = Set<String>()
        func add(_ item: FeedItem?) {
            if let item, seen.insert(item.id).inserted { page.items.append(item) }
        }
        func walk(_ value: Any?) {
            if let list = value as? [Any] { list.forEach(walk); return }
            guard let dict = value as? [String: Any] else { return }
            for key in dict.keys.sorted() where !skipped.contains(key) {
                let node = JSON(dict[key])
                switch key {
                case "videoWithContextRenderer", "compactVideoRenderer", "playlistVideoRenderer":
                    add(video(node).map(FeedItem.video))
                case "lockupViewModel": add(lockup(node))
                case "compactChannelRenderer", "channelRenderer", "channelListItemRenderer": add(channel(node).map(FeedItem.channel))
                case "compactPlaylistRenderer", "playlistRenderer", "gridPlaylistRenderer": add(playlist(node).map(FeedItem.playlist))
                case "playlistCardRenderer": add(playlistCard(node).map(FeedItem.playlist))
                case "continuationItemRenderer", "continuationItemViewModel":
                    page.more = node.first("continuationCommand").first("token").string ?? page.more
                default: walk(dict[key])
                }
            }
        }
        walk(json.raw)
        return page
    }

