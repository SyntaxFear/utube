#if DEBUG
import UIKit

/// Shows how YouTube's signed-in answers are built: only the names of their parts and how often they come,
/// never a title, a name or an id. Reads only. Started from the Mac with QT_SHAPE=1.
@MainActor enum ShapeCheck {
    static func run() {
        guard ProcessInfo.processInfo.environment["QT_SHAPE"] == "1" else { return }
        let task = UIApplication.shared.beginBackgroundTask()
        Task {
            try? await Task.sleep(for: .milliseconds(1500))
            print("SHAPE signed in: \(await !YouTube.accountHeaders().isEmpty)")
            let song = "dQw4w9WgXcQ"
            let questions: [(String, String, [String: Any])] = [
                ("FElibrary", "browse", ["browseId": "FElibrary"]), ("FEplaylist_aggregation", "browse", ["browseId": "FEplaylist_aggregation"]),
                ("VLLL", "browse", ["browseId": "VLLL"]), ("VLWL", "browse", ["browseId": "VLWL"]),
                ("FEsubscriptions", "browse", ["browseId": "FEsubscriptions"]), ("FEchannels", "browse", ["browseId": "FEchannels"]),
                ("FEwhat_to_watch", "browse", ["browseId": "FEwhat_to_watch"]),
                ("get_add_to_playlist", "playlist/get_add_to_playlist", ["videoIds": [song]]), ("next", "next", ["videoId": song]),
            ]
            for (name, what, question) in questions {
                do {
                    let answer = try await YouTube.raw(what, question)
                    let page = Reader.page(answer)
                    let kinds = page.items.map { switch $0 { case .video: "v"; case .channel: "c"; case .playlist: "p" } }
                    print("SHAPE == \(name): videos \(kinds.filter { $0 == "v" }.count) channels \(kinds.filter { $0 == "c" }.count) playlists \(kinds.filter { $0 == "p" }.count) more \(page.more != nil) unread \(Reader.hasUnreadVideos(answer))")
                    var counts: [String: Int] = [:]
                    walk(answer.raw, "", &counts)
                    for (path, count) in counts.sorted(by: { $0.key < $1.key }) { print("SHAPE   \(path) ×\(count)") }
                } catch { print("SHAPE == \(name): \(error)") }
            }
            func full(_ list: [(Bool, Bool, Bool)]) -> String { "\(list.count), named \(list.filter { $0.0 }.count), pictured \(list.filter { $0.1 }.count), third \(list.filter { $0.2 }.count)" }
            do {
                let library = try await YouTube.raw("browse", ["browseId": "FElibrary"])
                for name in ["playlistCardRenderer", "horizontalCardListRenderer"] { print("SHAPE keys \(name): \(Set(library.all(name).flatMap { ($0.raw as? [String: Any])?.keys.map { $0 } ?? [] }).sorted())") }
                let all = Reader.allPlaylists(library)?["browseId"] as? String
                print("SHAPE view all: \(all.map { $0.hasPrefix("FE") ? $0 : "other" } ?? "none"), cards \(library.all("playlistCardRenderer").count), read \(Reader.page(library).items.count)")
                let lists = try await YouTube.myPlaylists()
                print("SHAPE playlists \(full(lists.map { (!$0.title.isEmpty, $0.picture != nil, !$0.count.isEmpty) }))")
                let channels = try await YouTube.myChannels()
                print("SHAPE channels \(full(channels.map { (!$0.name.isEmpty, $0.avatar != nil, !$0.subscribers.isEmpty) }))")
                let options = try await YouTube.saveOptions(for: song)
                print("SHAPE save options \(full(options.map { (!$0.title.isEmpty, $0.isPrivate, $0.isIn) }))")
                let new = try await YouTube.newFromMyChannels()
                print("SHAPE new videos \(full(new.videos.map { (!$0.title.isEmpty, $0.avatar != nil, !$0.published.isEmpty) })), more \(new.more != nil)")
                for id in ["LL", "WL"] + lists.prefix(3).map(\.id) {
                    let page = try await YouTube.playlist(id)
                    print("SHAPE open \(["LL", "WL"].contains(id) ? id : "a playlist"): \(full(page.videos.map { (!$0.title.isEmpty, !$0.channel.isEmpty, !$0.length.isEmpty) })), more \(page.more != nil)")
                }
            } catch { print("SHAPE failed: \(error)") }
            print("SHAPE DONE")
            fflush(stdout)
            UIApplication.shared.endBackgroundTask(task)
        }
    }

    /// Only the names of boxes, which are the same for everybody.
    private static func walk(_ value: Any?, _ path: String, _ counts: inout [String: Int]) {
        if let list = value as? [Any] { list.forEach { walk($0, path, &counts) }; return }
        guard let dict = value as? [String: Any] else { return }
        for (key, inner) in dict where !["trackingParams", "responseContext", "topbar", "thumbnail", "accessibility", "loggingDirectives"].contains(key) {
            let isBox = key.hasSuffix("Renderer") || key.hasSuffix("ViewModel") || key.hasSuffix("Entity") || key.hasSuffix("Command") || key.hasSuffix("Action")
            let next = isBox ? path + "/" + key : path
            if isBox { counts[next, default: 0] += 1 }
            if ["likeStatus", "containsSelectedVideos", "contentType", "subscribed"].contains(key), !(inner is [Any]), !(inner is [String: Any]) { counts[path + " \(key)=\(inner)", default: 0] += 1 }
            if path.split(separator: "/").count < 9 { walk(inner, next, &counts) }
        }
    }
}
#endif
