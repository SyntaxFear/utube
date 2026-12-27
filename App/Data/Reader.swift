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
            isLive: badge["style"].string == "LIVE", picture: v["thumbnail"].picture, owner: firstMaker(byline))
    }

    /// "MrBeast and Mark Rober" opens a list of both. The first one's id is the video's channel.
    private static func firstMaker(_ byline: JSON) -> String? {
        let name = byline.first("showSheetCommand").first("listItemViewModel")["title"].text
        return name.isEmpty ? nil : name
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
                isLive: isLive, picture: picture, owner: firstMaker(meta["image"])))
        }
        // "RD" lists are endless mixes that only exist inside YouTube's own player.
        guard kind.hasSuffix("PLAYLIST") || kind.hasSuffix("PODCAST") || kind.hasSuffix("ALBUM"), !id.hasPrefix("RD") else { return nil }
        return .playlist(Playlist(id: id, title: title, channel: rows.first?.first ?? "",
                                  count: badges.map { $0["text"].text }.first { !$0.isEmpty } ?? "", picture: picture, channelID: maker(meta["metadata"])))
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
                        count: p["videoCountText"].text, picture: p["thumbnail"].picture, channelID: maker(p["shortBylineText"]))
    }
    private static func maker(_ byline: JSON) -> String? { byline.first("browseId").string.flatMap { $0.hasPrefix("UC") ? $0 : nil } }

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

    /// "Auto-dubbed" and "Captured with a camera" stand in the same place, so only the words themselves count.
    static func isMadeWithAI(_ json: JSON) -> Bool {
        json.all("howThisWasMadeSectionViewModel").contains { ["Made with AI", "Altered or synthetic content"].contains($0["bodyHeader"].text) }
    }

    static func watch(_ json: JSON) -> WatchInfo {
        let meta = json["contents"].first("videoMetadataViewModel")
        let facts = meta["videoSubtitle"]["videoSubtitleViewModel"]
        let bar = json["contents"].first("channelBarHeaderViewModel")
        let panels = json["engagementPanels"]
        let header = panels.first("videoDescriptionHeaderRenderer")
        var info = WatchInfo()
        info.title = meta["title"].text.isEmpty ? header["title"].text : meta["title"].text
        info.views = facts["viewCount"].text
        info.date = header["publishDate"].text.isEmpty ? facts["date"].text : header["publishDate"].text
        info.likes = facts["likeCountIfIndifferent"]["likeCount"].text
        info.rating = Rating(rawValue: json["contents"].first("likeStatusEntity")["likeStatus"].string ?? "") ?? .none
        let state = json["frameworkUpdates"].first("subscriptionStateEntity")
        info.isSubscribed = (state.exists ? state : json["contents"].first("subscribeState"))["subscribed"].raw as? Bool ?? false
        let about = panels.first("attributedDescriptionBodyText")
        info.about = about.text
        info.aboutLinks = about["commandRuns"].array.compactMap(textLink)
        if let id = bar.first("browseId").string {
            let count = bar["subtitle"].text
            info.channel = Channel(id: id, name: bar["title"].text, avatar: bar["avatar"].first("image").picture,
                                   subscribers: count.isEmpty ? "" : "\(count) subscribers")
        }
        let now = json["currentVideoEndpoint"].first("videoId").string
        info.mix = json["contents"].all("playlistPanelVideoRenderer").compactMap(video).filter { $0.id != now }
        info.related = page(json)
        info.comments = panels.array.map { $0["engagementPanelSectionListRenderer"] }
            .first { $0["panelIdentifier"].string?.contains("comment") == true }?
            .first("continuationItemRenderer").first("token").string
        return info
    }

    private static func textLink(_ run: JSON) -> TextLink? {
        guard let start = run["startIndex"].int, let length = run["length"].int else { return nil }
        let target = run["onTap"]["innertubeCommand"]
        let address: String?
        if let id = target["watchEndpoint"]["videoId"].string {
            address = "quiettube://video/\(id)?at=\(target["watchEndpoint"]["startTimeSeconds"].int ?? 0)"
        } else if let id = target["browseEndpoint"]["browseId"].string {
            address = id.hasPrefix("UC") ? "quiettube://channel/\(id)" : nil
        } else if let link = target["urlEndpoint"]["url"].string {
            // Outside links are wrapped in youtube.com/redirect?q=…
            let parts = URLComponents(string: link)
            address = parts?.path == "/redirect" ? parts?.queryItems?.first { $0.name == "q" }?.value : link
        } else { address = nil }
        guard let address, let url = URL(string: address), ["https", "http", "quiettube"].contains(url.scheme) else { return nil }
        return TextLink(start: start, length: length, url: url)
    }

    /// "671K views", "81 watching" or "No views", but not a channel called "Harvard Business Review".
    private static func isCount(_ text: String) -> Bool {
        text.wholeMatch(of: #/(No|[\d.,]+[KMB]?) (views?|watching)/#) != nil
    }

    static func comments(_ json: JSON) -> (list: [Comment], more: String?) {
        let list = json.all("commentRenderer").compactMap { c -> Comment? in
            guard let id = c["commentId"].string else { return nil }
            return Comment(id: id, author: c["authorText"].text, avatar: c["authorThumbnail"].picture,
                           text: c["contentText"].text, date: c["publishedTimeText"].text,
                           likes: c["voteCount"].text, replyCount: c["replyCount"].int ?? 0)
        }
        // The key for more comments sits next to the threads, not inside them.
        let more = json.all("continuationItems").flatMap(\.array)
            .compactMap { $0["continuationItemRenderer"].first("token").string }.last
        return (list, more)
    }

    static func channelPage(_ json: JSON, _ known: Channel) -> ChannelPage {
        let header = json["header"].first("pageHeaderViewModel")
        let facts = header.all("metadataParts").flatMap(\.array).map { $0["text"].text }
        var result = ChannelPage(channel: Channel(
            id: known.id, name: header["title"].first("text").text.isEmpty ? known.name : header["title"].first("text").text,
            avatar: header["image"].first("image").picture ?? known.avatar,
            subscribers: facts.first { $0.contains("subscriber") } ?? known.subscribers))
        for tab in json["contents"].all("tabRenderer") {
            guard let address = tab["endpoint"].first("url").string, let params = tab["endpoint"]["browseEndpoint"]["params"].string
            else { continue }
            for kind in ChannelPage.Tab.allCases where address.hasSuffix("/\(kind)") { result.tabs[kind] = params }
        }
        let state = json["frameworkUpdates"].first("subscriptionStateEntity")
        result.isSubscribed = (state.exists ? state : json["header"].first("subscribeState"))["subscribed"].raw as? Bool ?? false
        result.page = page(json["contents"])
        return result
    }
}
