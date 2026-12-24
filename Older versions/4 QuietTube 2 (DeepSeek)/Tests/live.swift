// Asks the real YouTube for every kind of list the app shows and checks the answers can be read.
import Foundation

@main struct Live {
    static func main() async {
        var failed = 0
        func check(_ name: String, _ run: () async throws -> String?) async {
            let start = Date()
            do {
                let problem = try await run()
                if problem != nil { failed += 1 }
                print(problem == nil ? "ok  " : "FAIL", name, String(format: "%.1fs", Date().timeIntervalSince(start)), problem ?? "")
            } catch { failed += 1; print("FAIL", name, error) }
        }
        func bad(_ v: Video, channelKnown: Bool = true) -> Bool {
            v.title.isEmpty || v.picture == nil || (!v.isLive && v.length.isEmpty) || (channelKnown && (v.channel.isEmpty || v.channelID == nil || v.avatar == nil))
        }
        func judge(_ page: Page, atLeast n: Int, more: Bool = true, channelKnown: Bool = true) -> String? {
            let wrong = page.videos.filter { bad($0, channelKnown: channelKnown) }
            if page.items.count < n { return "only \(page.items.count) items" }
            if more && page.more == nil { return "no way to load more" }
            // Upcoming videos have no length, so one or two odd ones are normal.
            return wrong.count > max(2, page.videos.count / 5) ? "\(wrong.count) of \(page.videos.count) incomplete, e.g. \(wrong[0])" : nil
        }
        let rick = Channel(id: "UCuAXFkgsw1L7xaCfnd5JJOw", name: "")
        await check("search") {
            let one = try await YouTube.search("rick astley")
            if let p = judge(one, atLeast: 12) { return p }
            if !one.items.contains(where: { if case .channel = $0 { true } else { false } }) { return "no channel" }
            let two = try await YouTube.search("", more: one.more)
            return judge(two, atLeast: 10) ?? (Set(one.items.map(\.id)).isSuperset(of: two.items.map(\.id)) ? "second page repeats the first" : nil)
        }
        await check("topics on Home") {
            for topic in ["Football", "Music", "News", "Cooking"] {
                if let p = judge(try await YouTube.search(topic, videosOnly: true), atLeast: 10) { return "\(topic): \(p)" }
            }
            return nil
        }
        await check("search in Georgian") { judge(try await YouTube.search("ქართული სიმღერები"), atLeast: 10) }
        await check("playlists in search") {
            let page = try await YouTube.search("rick astley playlist")
            return page.items.contains { if case .playlist = $0 { true } else { false } } ? nil : "none found"
        }
        await check("suggestions") { try await YouTube.suggestions("თბილ").contains { $0.contains("თბილ") } ? nil : "none" }
        await check("video page") {
            let i = try await YouTube.watch("dQw4w9WgXcQ")
            if i.title.isEmpty || i.channel?.name != "Rick Astley" || i.channel?.avatar == nil || i.channel?.subscribers.isEmpty != false { return "\(i.title) \(String(describing: i.channel))" }
            if i.views.isEmpty || i.date.isEmpty || i.likes.isEmpty || i.about.isEmpty { return "views \(i.views), date \(i.date), likes \(i.likes), about \(i.about.count)" }
            if i.mix.count < 10 || i.mix.contains(where: { $0.id == "dQw4w9WgXcQ" || $0.length.isEmpty || $0.channel.isEmpty }) { return "mix \(i.mix.count)" }
            if let p = judge(i.related, atLeast: 8) { return "related: " + p }
            if let p = judge(try await YouTube.moreRelated(i.related.more!), atLeast: 8) { return "more related: " + p }
            guard let key = i.comments else { return "no comments key" }
            let c = try await YouTube.comments(key)
            if c.list.count < 10 || c.more == nil || c.list[0].text.isEmpty { return "comments \(c.list.count), more \(c.more != nil)" }
            return try await YouTube.comments(c.more!).list.count < 5 ? "no more comments" : nil
        }
        await check("description links") {
            let i = try await YouTube.watch("ifjtUTXCMns")
            let links = i.aboutLinks.map(\.url.absoluteString)
            if links.count < 2 { return "only \(links.count)" }
            return links.contains { $0.contains("...") || $0.contains("/redirect") } ? "wrapped or shortened: \(links)" : nil
        }
        await check("channel") {
            let c = try await YouTube.channel(rick)
            if c.channel.name != "Rick Astley" || c.channel.avatar == nil || c.channel.subscribers.isEmpty { return "\(c.channel)" }
            if c.tabs[.videos] == nil || c.tabs[.playlists] == nil { return "tabs \(c.tabs.keys)" }
            if let p = judge(c.page, atLeast: 20, channelKnown: false) { return p }
            if let p = judge(try await YouTube.moreBrowse(c.page.more!), atLeast: 20, channelKnown: false) { return "more: " + p }
            let lists = try await YouTube.channel(rick, tab: c.tabs[.playlists]!).page
            return lists.items.count < 3 ? "playlists \(lists.items.count)" : nil
        }
        await check("playlist") {
            let one = try await YouTube.playlist("PLlaN88a7y2_plecYoJxvRFTLHVbIVAOoc")
            if let p = judge(one, atLeast: 15) { return p }
            return judge(try await YouTube.moreBrowse(one.more!), atLeast: 10, more: false)
        }
        await check("following") {
            let v = try await YouTube.latest(from: [rick, Channel(id: "UCSJ4gkVC6NrvII8umztf0Ow", name: "")]).videos
            let ages = v.map { YouTube.age($0.published) }
            if v.count < 10 || Set(v.map(\.channel)).count != 2 { return "\(v.count) videos" }
            return ages == ages.sorted() ? nil : "wrong order"
        }
        await check("home") {
            let page = try await YouTube.home()
            print("     new visitor sees \(page.items.count) items")
            return nil
        }
        print(failed == 0 ? "Everything reads fine." : "\(failed) failed.")
        exit(failed == 0 ? 0 : 1)
    }
}
