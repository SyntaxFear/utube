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

    /// True when there are videos somewhere outside the parts that are skipped on purpose, like Shorts.
    static func hasUnreadVideos(_ json: JSON) -> Bool {
        if let dict = json.raw as? [String: Any] {
            return dict.contains { key, value in
                !skipped.contains(key) && ((key == "videoId" && value is String) || hasUnreadVideos(JSON(value)))
            }
        }
        return json.array.contains(where: hasUnreadVideos)
    }

    private static func video(_ v: JSON) -> Video? {
        guard let id = v["videoId"].string ?? v["navigationEndpoint"].first("videoId").string else { return nil }
        let title = v["headline"].exists ? v["headline"].text : v["title"].text
        guard !title.isEmpty else { return nil }
        let badge = v.first("thumbnailOverlayTimeStatusRenderer")
        let byline = v["shortBylineText"].exists ? v["shortBylineText"] : v["longBylineText"]
        let views = v["shortViewCountText"].exists ? v["shortViewCountText"] : v["viewCountText"]
        return Video(
            id: id, title: title, channel: byline["runs"][0]["text"].string ?? byline.text,
            channelID: byline.first("browseId").string, avatar: v["channelThumbnail"].first("thumbnail").picture,
            views: views.text, published: v["publishedTimeText"].text, length: v["lengthText"].text,
            isLive: badge["style"].string == "LIVE", picture: v["thumbnail"].picture)
    }

    /// YouTube's newer box, used for videos, playlists and radio stations.
    private static func lockup(_ l: JSON) -> FeedItem? {
        guard let id = l["contentId"].string else { return nil }
        let meta = l["metadata"]["lockupMetadataViewModel"]
        let rows = meta["metadata"]["contentMetadataViewModel"]["metadataRows"].array
            .map { $0["metadataParts"].array.map { $0["text"].text }.filter { !$0.isEmpty } }
        let picture = l["contentImage"].first("image").picture
        let badges = l["contentImage"].all("thumbnailBadgeViewModel")
        let title = meta["title"].text
        guard !title.isEmpty else { return nil }

        let kind = l["contentType"].string ?? ""
        if kind.hasSuffix("VIDEO") || kind.hasSuffix("STATION") {
            let parts = rows.flatMap { $0 }
            let isLive = badges.contains { $0["badgeStyle"].string?.hasSuffix("LIVE") == true }
            let facts = parts.filter(isCount)
            return .video(Video(
                id: id, title: title,
                channel: parts.first { !isCount($0) && !$0.hasSuffix(" ago") } ?? "",
                channelID: meta["image"].first("browseId").string,
                avatar: meta["image"].first("image").picture ?? meta["image"].first("avatarViewModel")["image"].picture,
                views: facts.first ?? "", published: parts.first { $0.hasSuffix(" ago") } ?? "",
                length: isLive ? "" : badges.map { $0["text"].text }.first { $0.contains(":") } ?? "",
                isLive: isLive, picture: picture))
        }
        // "RD" lists are endless mixes that only exist inside YouTube's own player.
        guard kind.hasSuffix("PLAYLIST") || kind.hasSuffix("PODCAST") || kind.hasSuffix("ALBUM"), !id.hasPrefix("RD") else { return nil }
        return .playlist(Playlist(id: id, title: title, channel: rows.first?.first ?? "",
                                  count: badges.map { $0["text"].text }.first { !$0.isEmpty } ?? "", picture: picture))
    }

    private static func channel(_ c: JSON) -> Channel? {
        guard let id = c["channelId"].string else { return nil }
        let facts = [c["videoCountText"].text, c["subscriberCountText"].text]
        return Channel(id: id, name: c["title"].exists ? c["title"].text : c["displayName"].text,
                       avatar: c["thumbnail"].picture, subscribers: facts.first { $0.contains("subscriber") } ?? "")
    }

    private static func playlist(_ p: JSON) -> Playlist? {
        guard let id = p["playlistId"].string, !id.hasPrefix("RD") else { return nil }
        return Playlist(id: id, title: p["title"].text, channel: p["shortBylineText"]["runs"][0]["text"].string ?? "",
                        count: p["videoCountText"].text, picture: p["thumbnail"].picture)
    }

    /// How your own library shows playlists.
    private static func playlistCard(_ p: JSON) -> Playlist? {
        let place = p["navigationEndpoint"]["browseEndpoint"]["browseId"].string ?? ""
        guard let id = p["playlistId"].string ?? (place.hasPrefix("VL") ? String(place.dropFirst(2)) : p.first("playlistId").string),
              !id.hasPrefix("RD") else { return nil }
        let counts = [p["videoCountText"], p.first("thumbnailOverlayBottomPanelRenderer")["text"], p.first("thumbnailOverlaySidePanelRenderer")["text"]]
        return Playlist(id: id, title: p["title"].text, channel: p["bylineText"].text, count: counts.map(\.text).first { !$0.isEmpty } ?? "",
                        picture: p["thumbnailRenderer"].first("thumbnail").picture)
    }

    /// Where the library's "View all" for playlists leads, if there are more than it shows.
    static func allPlaylists(_ json: JSON) -> [String: Any]? {
        for list in json.all("horizontalCardListRenderer") where list.first("playlistCardRenderer").exists {
            let place = list["header"].first("browseEndpoint")
            if let id = place["browseId"].string { return ["browseId": id, "params": place["params"].string].compactMapValues { $0 } }
        }
        return nil
    }

    static func saveOptions(_ json: JSON) -> [SaveOption] {
        json.all("playlistAddToOptionRenderer").compactMap { option in
            guard let id = option["playlistId"].string else { return nil }
            return SaveOption(id: id, title: option["title"].text, isPrivate: option["privacy"].string == "PRIVATE",
                              isIn: option["containsSelectedVideos"].string == "ALL")
        }
    }

