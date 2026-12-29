import Foundation

/// Asks YouTube for lists directly, the same way its mobile site does, but without the site.
enum YouTube {
    enum Problem: LocalizedError {
        case refused(Int), unreadable, signedOut, notDone, notAvailable
        var errorDescription: String? {
            switch self {
            case .refused(let code): "YouTube didn't answer properly (\(code))."
            case .signedOut: "YouTube wants you to sign in again. Open You, then your account, sign out, and sign in."
            case .notDone: "YouTube didn't save this change."
            case .unreadable: "YouTube changed this list, and the app can't read it yet. It needs an update."
            case .notAvailable: "This video can't be saved offline. It may be private, age-restricted or a live stream."
            }
        }
    }

    static let browser = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 "
        + "(KHTML, like Gecko) Version/26.0 Mobile/15E148 Safari/604.1"

    /// The player's web page knows today's site version and this phone's anonymous visitor name.
    /// The visitor name is what makes Home show recommendations without an account.
    static var siteVersion: String {
        get { UserDefaults.standard.string(forKey: "siteVersion") ?? "2.20261222.00.00" }
        set { UserDefaults.standard.set(newValue, forKey: "siteVersion") }
    }
    static var visitor: String? {
        get { UserDefaults.standard.string(forKey: "visitor") }
        set { UserDefaults.standard.set(newValue, forKey: "visitor") }
    }

    /// These questions carry your sign-in, so an answer may never send them on to another address.
    private final class StaysHere: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest) async -> URLRequest? { nil }
    }
    private static let staysHere = StaysHere()

    /// Says who is asking, when you are signed in. Empty without an account.
    nonisolated(unsafe) static var accountHeaders: @Sendable () async -> [String: String] = { [:] }

    private static func ask(_ what: String, _ question: [String: Any], patience: TimeInterval = 15) async throws -> JSON {
        let account = await accountHeaders()
        do { return try await ask(what, question, patience: patience, account: account) }
        // A sign-in that YouTube no longer accepts must not empty the whole app.
        catch Problem.refused(let code) where !account.isEmpty && (400..<404).contains(code) {
            return try await ask(what, question, patience: patience, account: [:])
        }
    }

    /// `only` asks for one part of the answer, as the big site has it, and without the visitor name.
    static func ask(_ what: String, _ question: [String: Any], patience: TimeInterval, account: [String: String], only part: String? = nil) async throws -> JSON {
        let visitor = part == nil ? visitor : nil
        // English answers, because the app sorts by phrases like "3 hours ago".
        var client: [String: Any] = ["clientName": part == nil ? "MWEB" : "WEB", "clientVersion": siteVersion, "hl": "en",
                                     "gl": Locale.current.region?.identifier ?? "US"]
        client["visitorData"] = visitor
        var request = URLRequest(url: URL(string: "https://m.youtube.com/youtubei/v1/\(what)?prettyPrint=false\(part.map { "&fields=" + $0 } ?? "")")!)
        request.httpMethod = "POST"
        request.timeoutInterval = patience
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(browser, forHTTPHeaderField: "User-Agent")
        request.setValue(visitor, forHTTPHeaderField: "X-Goog-Visitor-Id")
        request.httpShouldHandleCookies = false // Only the ones below, and none are kept.
        for (name, value) in account { request.setValue(value, forHTTPHeaderField: name) }
        request.httpBody = try JSONSerialization.data(
            withJSONObject: question.merging(["context": ["client": client]]) { mine, _ in mine })
        #if DEBUG && os(iOS)
        if TestSupport.listsAreOffline { throw URLError(.notConnectedToInternet) }
        #endif
        let (data, answer) = try await URLSession.shared.data(for: request, delegate: staysHere)
        let code = (answer as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else { throw Problem.refused(code) }
        return try JSON(data: data)
    }

    #if DEBUG
    static func raw(_ what: String, _ question: [String: Any]) async throws -> JSON { try await ask(what, question) }
    #endif

    /// Videos that are there but can't be read mean YouTube renamed something, not that nothing was found.
    private static func page(_ json: JSON) throws -> Page {
        let page = Reader.page(json)
        if page.items.isEmpty && page.more == nil && Reader.hasUnreadVideos(json) { throw Problem.unreadable }
        return page
    }

    static func home() async throws -> Page {
        try page(try await ask("browse", ["browseId": "FEwhat_to_watch"]))
    }

    /// `videosOnly` leaves out channels, playlists and the Shorts that often fill the first part.
    static func search(_ words: String, videosOnly: Bool = false, more: String? = nil) async throws -> Page {
        try page(try await ask("search", more.map { ["continuation": $0] } ?? (videosOnly ? ["query": words, "params": "EgIQAQ=="] : ["query": words])))
    }

    static func watch(_ id: String) async throws -> WatchInfo {
        let info = Reader.watch(try await ask("next", ["videoId": id, "playlistId": "RD" + id]))
        if info.title.isEmpty && info.related.items.isEmpty { throw Problem.unreadable }
        return info
    }

    /// Whether YouTube labels this video as made with AI. Lists don't say it, only the video's own page does, so this asks
    /// for just that line. Without your account and visitor name, because looking is not watching.
    static func isMadeWithAI(_ id: String) async throws -> Bool {
        let line = "engagementPanels.engagementPanelSectionListRenderer.content.structuredDescriptionContentRenderer.items.howThisWasMadeSectionViewModel.bodyHeader.content"
        return Reader.isMadeWithAI(try await ask("next", ["videoId": id], patience: 6, account: [:], only: line))
    }

    static func moreRelated(_ key: String) async throws -> Page {
        try page(try await ask("next", ["continuation": key]))
    }

    /// The original sound track of a video for listening offline: YouTube's best audio, unchanged.
    struct OfflineAudio {
        var url: URL
        /// How many bytes the sound is: Google's servers need the whole range asked for by number.
        var size: Int
        var title: String
        var channel: String
        var seconds: Double
        /// Opus 48 kHz stereo from its WebM file, or AAC as it comes.
        var isOpus: Bool
        /// Not over mobile data, also when Wi‑Fi goes away in the middle.
        var wifiOnly = false
    }

    /// Asked as YouTube's own Vision headset app would, without an account and without any cookies.
    /// The iPhone app's links are often refused by Google's video servers; these work.
    /// The link goes straight to Google's video servers, so it is downloaded by `YouTubeOffline`.
    static func offlineAudio(for id: String) async throws -> OfflineAudio {
        #if DEBUG && os(iOS)
        if TestSupport.listsAreOffline { throw URLError(.notConnectedToInternet) }
        #endif
        let agent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15"
        let visitor = try await offlineVisitor(agent)
        let client: [String: Any] = ["clientName": "VISIONOS", "clientVersion": "1.02", "deviceMake": "Apple",
                                     "deviceModel": "RealityDevice17,1", "userAgent": agent, "osName": "visionOS",
                                     "osVersion": "26.5.23O471", "hl": "en", "timeZone": "UTC", "utcOffsetMinutes": 0,
                                     "visitorData": visitor]
        var request = URLRequest(url: URL(string: "https://www.youtube.com/youtubei/v1/player?prettyPrint=false")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(agent, forHTTPHeaderField: "User-Agent")
        request.setValue("101", forHTTPHeaderField: "X-Youtube-Client-Name")
        request.setValue("1.02", forHTTPHeaderField: "X-Youtube-Client-Version")
        request.setValue(visitor, forHTTPHeaderField: "X-Goog-Visitor-Id")
        request.setValue("en-us,en;q=0.5", forHTTPHeaderField: "Accept-Language")
        request.httpShouldHandleCookies = false // Never the sign-in cookies.
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "videoId": id, "context": ["client": client],
            "playbackContext": ["contentPlaybackContext": ["html5Preference": "HTML5_PREF_WANTS", "signatureTimestamp": 20802001]],
            "contentCheckOk": true, "racyCheckOk": true])
        let (data, answer) = try await URLSession.shared.data(for: request, delegate: staysHere)
        let code = (answer as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else { throw Problem.refused(code) }
        let json = try JSON(data: data)
        let status = json["playabilityStatus"]["status"].string ?? ""
        guard status == "OK" else { throw Problem.notAvailable }
        let details = json["videoDetails"]
        let formats = (json["streamingData"]["adaptiveFormats"].array + json["streamingData"]["formats"].array)
            .filter { $0["mimeType"].string?.hasPrefix("audio/") == true && $0["url"].string != nil }
        // The best sound YouTube gives without an account: first Opus 48 kHz stereo (itag 251), then the highest bitrate.
        let opus = formats.filter { $0["mimeType"].string?.contains("opus") == true && $0["audioSampleRate"].string == "48000" }
        let best = opus.max { ($0["bitrate"].int ?? 0) < ($1["bitrate"].int ?? 0) }
            ?? formats.filter { $0["mimeType"].string?.contains("mp4") == true }.max { ($0["bitrate"].int ?? 0) < ($1["bitrate"].int ?? 0) }
        guard let best, let address = best["url"].string, let url = URL(string: address) else { throw Problem.unreadable }
        let title = details["title"].string ?? ""
        guard !title.isEmpty else { throw Problem.unreadable }
        return OfflineAudio(url: url, size: Int(best["contentLength"].string ?? "") ?? 0, title: title,
                            channel: details["author"].string ?? "",
                            seconds: Double(details["lengthSeconds"].string ?? "") ?? 0,
                            isOpus: best["mimeType"].string?.contains("opus") == true)
    }

    /// The anonymous visitor name a YouTube client needs to be answered. Not an account, and no cookies.
    private static func offlineVisitor(_ agent: String) async throws -> String {
        var request = URLRequest(url: URL(string: "https://www.youtube.com/youtubei/v1/visitor_id?prettyPrint=false")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(agent, forHTTPHeaderField: "User-Agent")
        request.httpShouldHandleCookies = false
        request.httpBody = try JSONSerialization.data(withJSONObject: ["context": ["client": ["clientName": "VISIONOS", "clientVersion": "1.02"]]])
        let (data, answer) = try await URLSession.shared.data(for: request, delegate: staysHere)
        let code = (answer as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else { throw Problem.refused(code) }
        let json = try JSON(data: data)
        return json["responseContext"]["visitorData"].string ?? json["visitorData"].string ?? ""
    }

    static func comments(_ key: String) async throws -> (list: [Comment], more: String?) {
        let answer = try await ask("next", ["continuation": key])
        let comments = Reader.comments(answer)
        // No comments at all comes with a message saying so.
        if comments.list.isEmpty && comments.more == nil && !answer.first("messageRenderer").exists { throw Problem.unreadable }
        return comments
    }

    static let videosTab = "EgZ2aWRlb3PyBgQKAjoA"
    static func channel(_ channel: Channel, tab: String = videosTab, patience: TimeInterval = 15) async throws -> ChannelPage {
        let answer = try await ask("browse", ["browseId": channel.id, "params": tab], patience: patience)
        _ = try page(answer["contents"])
        return Reader.channelPage(answer, channel)
    }

    /// A list of yours is never asked for without your account: it would only look empty.
    static func playlist(_ id: String, isYours: Bool = false) async throws -> Page {
        let question = ["browseId": "VL" + id]
        let answer = try await isYours ? askSignedIn("browse", question) : ask("browse", question)
        var list = try page(answer["contents"])
        list.isMine = isYours && (["LL", "WL"].contains(id) || answer["contents"].first("playlistRemoveVideosAction").exists)
        return list
    }

    static func moreBrowse(_ key: String) async throws -> Page {
        try page(try await ask("browse", ["continuation": key]))
    }

    static func suggestions(_ words: String) async throws -> [String] {
        var address = URLComponents(string: "https://suggestqueries.google.com/complete/search")!
        address.queryItems = [.init(name: "client", value: "firefox"), .init(name: "ds", value: "yt"),
                              .init(name: "oe", value: "utf-8"), .init(name: "q", value: words)]
        let (data, _) = try await URLSession.shared.data(from: address.url!)
        return try JSON(data: data)[1].array.compactMap(\.string)
    }

    /// Newest videos and running streams of the followed channels, newest first.
    /// Also says how many channels could not be read.
    /// `early` gets what is there after a moment, so one slow channel doesn't keep the screen empty.
    static func latest(from channels: [Channel], early: @MainActor ([Video]) -> Void = { _ in }) async throws -> (videos: [Video], missing: Int) {
        try await withThrowingTaskGroup(of: Result<[Video], Error>.self) { group in
            var waiting = channels.makeIterator()
            func startNext() {
                guard let next = waiting.next() else { return }
                group.addTask { do { return .success(try await latest(of: next)) } catch { return .failure(error) } }
            }
            for _ in 0..<6 { startNext() }
            var found: [Video] = []
            var problem: Error?
            var missing = 0
            let start = Date()
            var isEarly = true
            for try await result in group {
                switch result {
                case .success(let videos): found += videos
                case .failure(let error): problem = error; missing += 1
                }
                startNext()
                if isEarly && !found.isEmpty && Date().timeIntervalSince(start) > 1.2 {
                    isEarly = false
                    await early(newestFirst(found))
                }
            }
            if found.isEmpty, let problem { throw problem }
            return (newestFirst(found), missing)
        }
    }

    /// Puts newer videos of other channels into the first part of a list. Older ones would come before
    /// the list's own next part, so they are left out.
    static func mix(_ others: [Video], into page: Page) -> Page {
        let oldest = page.videos.map { age($0.published) }.filter { $0 < .infinity }.max() ?? .infinity
        var seen = Set<String>()
        var page = page
        page.items = newestFirst(page.videos + others.filter { page.more == nil || $0.isLive || age($0.published) <= oldest })
            .filter { seen.insert($0.id).inserted }.map(FeedItem.video)
        return page
    }

    static func newestFirst(_ videos: [Video]) -> [Video] {
        videos.enumerated().sorted { a, b in
            let (x, y) = (age(a.element.published), age(b.element.published))
            return x == y ? a.offset < b.offset : x < y
        }.map(\.element)
    }

    private static func latest(of followed: Channel) async throws -> [Video] {
        // One slow channel must not hold up all the others for long.
        let page = try await channel(followed, patience: 7)
        // Streams have a list of their own.
        let streams = page.tabs[.streams]
        let live = streams == nil ? [] : (try? await channel(followed, tab: streams!, patience: 5))?.page.videos.prefix(4) ?? []
        // Premieres and streams that have not started yet show no age, and are left out.
        return (live + page.page.videos).filter { $0.isLive || !$0.published.isEmpty }.map { video in
            var video = video
            video.channel = page.channel.name
            video.channelID = page.channel.id
            video.avatar = page.channel.avatar
            return video
        }
    }

    /// "3 hours ago" as a number of hours, for sorting.
    static func age(_ text: String) -> Double {
        let words = text.split(separator: " ")
        guard let index = words.firstIndex(where: { Double($0) != nil }), index + 1 < words.count,
              let number = Double(words[index]) else { return text.isEmpty ? 0 : .infinity }
        let hours: [(String, Double)] = [("second", 1 / 3600), ("minute", 1 / 60), ("hour", 1), ("day", 24),
                                         ("week", 168), ("month", 730), ("year", 8760)]
        return number * (hours.first { words[index + 1].hasPrefix($0.0) }?.1 ?? .infinity)
    }
}
