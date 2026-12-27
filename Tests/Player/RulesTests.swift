import XCTest
@testable import UTube

private let rick = Channel(id: "UCrick", name: "Rick")
private func video(_ id: String, _ title: String = "A song", by channel: Channel? = Channel(id: "UCother", name: "Other"), length: String = "3:20") -> Video {
    Video(id: id, title: title, channel: channel?.name ?? "", channelID: channel?.id, length: length)
}
private func page(_ videos: [Video], more: String? = nil) -> Page { Page(items: videos.map(FeedItem.video), more: more) }
private func newFolder() -> URL { FileManager.default.temporaryDirectory.appending(path: UUID().uuidString) }

/// Words, blocked channels, groups and kept settings, without any screen.
@MainActor final class RulesTests: XCTestCase {
    private func hides(_ word: String, _ title: String) -> Bool { BlockedWord(word)?.isIn(BlockedWord.Text(BlockedWord.plain(title).unicodeScalars)) ?? false }

    func testOnlyWholeWordsCount() { // B7
        XCTAssertTrue(hides("art", "Modern art explained"))
        XCTAssertTrue(hides("art", "ART!"))
        XCTAssertTrue(hides("art", "The #art show"))
        XCTAssertFalse(hides("art", "Party tonight"))
        XCTAssertFalse(hides("art", "Artist at work"))
        XCTAssertTrue(hides("art", "Party and art"), "a later place counts too")
        XCTAssertTrue(hides("top 10", "My TOP  10 list"))
        XCTAssertFalse(hides("top 10", "Top 100"))
    }
    func testAStarGoesOn() { // B8
        XCTAssertTrue(hides("prank*", "Best pranks"))
        XCTAssertTrue(hides("prank*", "prank"))
        XCTAssertFalse(hides("prank*", "superprank"))
        XCTAssertTrue(hides("*prank*", "superpranks"))
        XCTAssertFalse(hides("prank", "pranks"))
    }
    func testAllKindsOfWriting() { // B9
        XCTAssertTrue(hides("pokemon", "Pokémon cards"))
        XCTAssertTrue(hides("Don’t", "DON'T watch this"))
        XCTAssertTrue(hides("don't", "Don’t watch this"))
        XCTAssertTrue(hides("პოლიტიკა", "დღის პოლიტიკა"))
        XCTAssertFalse(hides("პოლიტიკა", "პოლიტიკაში"))
        XCTAssertTrue(hides("პოლიტიკ*", "ქართული პოლიტიკის ამბები"))
        XCTAssertTrue(hides("новости", "Новости дня"))
        XCTAssertTrue(hides("猫", "かわいい猫の動画"), "written without spaces")
        XCTAssertTrue(hides("🔴", "🔴LIVE now"))
        XCTAssertTrue(hides("#shorts", "Funny #Shorts"))
        XCTAssertTrue(hides("ａｒｔ", "art"), "wide letters")
        XCTAssertTrue(hides("weather", "☀️Weather today"))
        XCTAssertTrue(hides("“live”", "\"Live\" at Wembley"))
        XCTAssertTrue(hides("lyrics", "𝗛𝗲𝗮𝗿𝘁𝘀𝘁𝗿𝗶𝗻𝗴𝘀 𝗟𝘆𝗿𝗶𝗰𝘀"), "fancy letters")
        XCTAssertTrue(hides("한국", "한국 음식".decomposedStringWithCanonicalMapping))
    }
    func testLettersThatHoldAPieceOfAnotherWord() { // It crashed here
        XCTAssertFalse(hides("यार", "प्यार हुआ"))
        XCTAssertFalse(hides("यार", "मेरा प्यार"))
        XCTAssertTrue(hides("यार", "मेरा यार"))
        XCTAssertTrue(hides("प्यार", "मेरा प्यार"))
        XCTAssertFalse(hides("রাম", "গ্রাম"))
    }
    func testManyWordsAndLongTitles() {
        var rules = Rules()
        rules.block(words: (0..<200).map { "word\($0)" }.joined(separator: ","))
        XCTAssertEqual(rules.blockedWords.count, 200)
        XCTAssertFalse(hides("abc", String(repeating: "ab ", count: 7000)))
        XCTAssertFalse(hides("a long phrase that is longer than the title", "short"))
        XCTAssertFalse(hides("a", ""))
    }
    func testNothingUselessIsAdded() { // B10, B11
        var rules = Rules()
        for typed in ["", "   ", "*", " * ", ",", ", ,", "\n"] { rules.block(words: typed) }
        XCTAssertEqual(rules.blockedWords, [])
        rules.block(words: " one ,two,,  three   words ")
        XCTAssertEqual(Set(rules.blockedWords), ["one", "two", "three words"])
        rules.block(words: "ONE, óne")
        XCTAssertEqual(rules.blockedWords.count, 3, "already there")
    }
    func testBlockingAChannelTwiceKeepsOne() {
        var rules = Rules()
        rules.block(rick); rules.block(rick)
        XCTAssertEqual(rules.blockedChannels.count, 1)
        rules.unblock(rick)
        XCTAssertFalse(rules.blocks(rick))
    }
    func testSameNameIsNotTheSameChannel() { // B15
        var rules = Rules()
        rules.block(rick)
        XCTAssertTrue(rules.blocks(channel: "UCrick", named: "Renamed"))
        XCTAssertFalse(rules.blocks(channel: "UCfan", named: "Rick"))
        XCTAssertTrue(rules.blocks(channel: nil, named: "Rick"), "no id, so the name has to do")
        XCTAssertFalse(rules.blocks(channel: nil, named: ""))
    }
    func testGroups() { // G4, G8, G11, G12
        var rules = Rules()
        let music = ChannelGroup(name: "Music", channels: ["a"]), news = ChannelGroup(name: "News")
        rules.save(music); rules.save(news)
        XCTAssertNotNil(rules.problem(with: " music ", for: news))
        XCTAssertNil(rules.problem(with: "Music", for: music), "its own name")
        XCTAssertNotNil(rules.problem(with: "ALL", for: news))
        rules.toggle(rick, in: rules.groups[0]); rules.toggle(rick, in: rules.groups[1])
        XCTAssertEqual(rules.groups.map(\.channels), [["a", "UCrick"], ["UCrick"]])
        rules.toggle(rick, in: rules.groups[0])
        XCTAssertEqual(rules.groups[0].channels, ["a"])
        var renamed = rules.groups[1]; renamed.name = "World"
        rules.save(renamed)
        XCTAssertEqual(rules.groups.map(\.name), ["Music", "World"])
    }
    func testBestQuality() { // K5
        XCTAssertEqual(Player.best("hd1080", of: ["hd1080", "hd720", "auto"]), "hd1080")
        XCTAssertEqual(Player.best("hd1080", of: ["hd2160", "hd720", "large"]), "hd720")
        XCTAssertEqual(Player.best("tiny", of: ["hd720", "small"]), "small", "nothing below it")
        XCTAssertEqual(Player.best("hd1080", of: []), "auto")
        XCTAssertEqual(Player.best("auto", of: ["hd1080"]), "auto")
    }
    func testOnlyTheWordsAboutAICount() throws { // A2
        func answer(_ words: String) throws -> JSON {
            try JSON(data: Data(#"{"engagementPanels":[{"x":{}},{"y":{"items":[{"howThisWasMadeSectionViewModel":{"bodyHeader":{"content":"\#(words)"}}}]}}]}"#.utf8))
        }
        XCTAssertTrue(Reader.isMadeWithAI(try answer("Made with AI")))
        XCTAssertTrue(Reader.isMadeWithAI(try answer("Altered or synthetic content")))
        XCTAssertFalse(Reader.isMadeWithAI(try answer("Auto-dubbed")))
        XCTAssertFalse(Reader.isMadeWithAI(try answer("Captured with a camera")))
        XCTAssertFalse(Reader.isMadeWithAI(try JSON(data: Data("{}".utf8))))
    }
    func testPartsThatOverlapBecomeOne() { // S3
        func part(_ from: Double, _ until: Double, _ kind: Sponsors.Kind, _ length: Double = 263) -> Sponsors.Part { .init(from: from, until: until, length: length, kind: kind) }
        XCTAssertEqual(Sponsors.joined([part(252, 263, .ending), part(238, 263, .noMusic), part(0, 6, .noMusic, 0)]), [part(0, 6, .noMusic, 0), part(238, 263, .noMusic)])
        XCTAssertEqual(Sponsors.joined([part(0, 5, .intro), part(5.5, 40, .sponsor)]), [part(0, 40, .sponsor)], "they touch")
        XCTAssertEqual(Sponsors.joined([part(0, 5, .intro), part(8, 40, .sponsor)]).count, 2)
        XCTAssertEqual(Sponsors.joined([part(0, 9, .intro, 100), part(5, 40, .sponsor, 200)]).count, 2, "two cuts of the video")
        XCTAssertEqual(Sponsors.joined([part(0, 60, .sponsor), part(10, 20, .reminder)]), [part(0, 60, .sponsor)], "one inside the other")
        XCTAssertEqual(Sponsors.joined([part(0, 9, .intro, 0), part(5, 40, .sponsor)]).first?.length, 263)
        XCTAssertEqual(Sponsors.joined([]), [])
    }
    func testReadsTheKindOfAPart() throws { // S1
        let answer = try JSON(data: Data(#"[{"videoID":"b","segments":[]},{"videoID":"a","segments":[{"category":"intro","segment":[0,12.5],"votes":3,"videoDuration":200},{"category":"outro","segment":[180,200],"votes":-3,"videoDuration":200}]}]"#.utf8))
        XCTAssertEqual(Sponsors.read(answer, video: "a"), [.init(from: 0, until: 12.5, length: 200, kind: .intro)], "voted down ones are left out")
        XCTAssertEqual(Set(Sponsors.Kind.allCases.map(\.title)).count, 6)
    }
    func testAnOldChoiceStays() { // S2
        let store = UserDefaults(suiteName: UUID().uuidString)!
        XCTAssertEqual(Player.savedSkips(in: store), [.sponsor])
        store.set(false, forKey: "skipsSponsors")
        XCTAssertEqual(Player.savedSkips(in: store), [])
        store.set(["intro", "unknown"], forKey: "skips")
        XCTAssertEqual(Player.savedSkips(in: store), [.intro])
    }
    func testKeptInWords() {
        XCTAssertEqual(KeptSettings(channel: rick, speed: 1.5, caption: "en", quality: "hd1080").inWords, "1.5× · English captions · 1080p")
        XCTAssertEqual(KeptSettings(channel: rick).inWords, "Normal speed")
    }
}

/// Lists, with your rules in between.
@MainActor final class SieveTests: XCTestCase {
    private var folder: URL!
    private var library: Library!
    private var sieve: Sieve!
    private var labels: AILabels!
    private let asked = Asked()
    private actor Asked {
        var ids: [String] = []
        var refuses = false, isSlow = false
        func refuse(_ on: Bool) { refuses = on }
        func slow(_ on: Bool) { isSlow = on }
        func forget() { ids = [] }
        func answer(_ id: String) async throws -> Bool {
            ids.append(id)
            if refuses { throw YouTube.Problem.refused(429) }
            while isSlow { try await Task.sleep(for: .milliseconds(20)) }
            return id.hasPrefix("ai")
        }
    }

    override func setUp() async throws {
        folder = newFolder()
        library = Library(folder: folder)
        labels = AILabels(folder: folder) { [asked] in try await asked.answer($0) }
        sieve = Sieve(library: library, labels: labels)
        library.hidesChanged = { Feed.hidesChanged() }
    }
    private func loaded(_ first: Page, more: @escaping (String) async throws -> Page = { _ in Page() }) async -> Feed {
        let feed = Feed(sieve: sieve)
        await feed.start(first: { first }, more: more)
        return feed
    }
    private func ids(_ feed: Feed) -> [String] { feed.shown.map(\.id) }

    func testBlockingAndUndo() async { // B1, B2
        let feed = await loaded(page([video("1"), video("2", by: rick), video("3")]))
        library.change { $0.block(rick) }
        XCTAssertEqual(ids(feed), ["1", "3"])
        library.change { $0.unblock(rick) }
        XCTAssertEqual(ids(feed), ["1", "2", "3"], "back in the same place")
    }
    func testABlockedChannelIsStillFollowed() { // B3
        library.toggleFollow(rick)
        library.change { $0.block(rick) }
        XCTAssertTrue(library.follows(rick))
    }
    func testListsYouOpenYourselfAreComplete() async { // B5, B6
        library.change { $0.block(rick); $0.hidesAI = true }
        let feed = Feed(sieve: nil)
        await feed.start(first: { page([video("1", by: rick), video("ai1")]) }, more: { _ in Page() })
        XCTAssertEqual(ids(feed), ["1", "ai1"])
        let questions = await asked.ids
        XCTAssertEqual(questions, [])
    }
    func testChannelsAndPlaylistsInSearch() {
        library.change { $0.block(rick); $0.block(words: "prank*") }
        XCTAssertFalse(sieve.allows(.channel(rick)))
        XCTAssertFalse(sieve.allows(.channel(Channel(id: "p", name: "Prank TV"))))
        XCTAssertFalse(sieve.allows(.playlist(Playlist(id: "p", title: "Best pranks"))))
        XCTAssertFalse(sieve.allows(.playlist(Playlist(id: "p", title: "Hits", channel: "Rick"))))
        XCTAssertTrue(sieve.allows(.playlist(Playlist(id: "p", title: "Hits", channel: "Other"))))
        XCTAssertTrue(sieve.allows(.playlist(Playlist(id: "p", title: "Hits", channel: "Rick", channelID: "UCfan"))), "another Rick")
        XCTAssertFalse(sieve.allows(.playlist(Playlist(id: "p", title: "Hits", channel: "Renamed", channelID: "UCrick"))))
        XCTAssertFalse(sieve.allows(video("1", "Song", by: Channel(id: "x", name: "Prank TV"))), "the channel's name counts")
        XCTAssertTrue(sieve.allows(video("1", "The end", by: Channel(id: "x", name: "Credits"))))
        library.change { $0.block(words: "end credits") }
        XCTAssertTrue(sieve.allows(video("1", "The end", by: Channel(id: "x", name: "Credits"))), "a phrase doesn't go from the title into the name")
    }
    func testAllHiddenAndNothingMore() async { // B12
        library.change { $0.block(words: "song") }
        let feed = await loaded(page([video("1"), video("2")]))
        XCTAssertEqual(ids(feed), [])
        XCTAssertFalse(feed.isEmpty)
        XCTAssertFalse(feed.isLoading)
        XCTAssertFalse(feed.hasMore)
    }
    func testGoesOnPastHiddenParts() async { // B13
        library.change { $0.block(rick) }
        var parts = 0
        let feed = await loaded(page([video("0", by: rick)], more: "1")) { _ in
            parts += 1
            return parts == 2 ? page([video("ok")], more: "3") : page([video("r\(parts)", by: rick)], more: "\(parts + 1)")
        }
        XCTAssertEqual(ids(feed), ["ok"])
        XCTAssertEqual(parts, 2)
        XCTAssertTrue(feed.hasMore)
    }
    func testStopsAfterThreeEmptyParts() async { // B13
        library.change { $0.block(rick) }
        var parts = 0
        let feed = await loaded(page([video("0", by: rick)], more: "0")) { _ in parts += 1; return page([video("r\(parts)", by: rick)], more: "\(parts)") }
        XCTAssertEqual(parts, 3)
        XCTAssertFalse(feed.hasMore)
        XCTAssertFalse(feed.isLoading)
        library.change { $0.unblock(rick) }
        XCTAssertTrue(feed.hasMore, "it goes on when your rules change")
        feed.continueLoading()
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(parts, 4)
    }
    func testRulesAreSavedAndOldFilesOpen() throws { // B14
        library.toggleFollow(rick)
        library.change { $0.block(rick); $0.block(words: "x"); $0.hidesAI = true; $0.save(ChannelGroup(name: "Music", channels: ["a"])); $0.keep(KeptSettings(channel: rick, speed: 2)) }
        XCTAssertEqual(Library(folder: folder).rules, library.rules)
        XCTAssertEqual(Library(folder: folder).following, [rick])
        let old = newFolder()
        try FileManager.default.createDirectory(at: old, withIntermediateDirectories: true)
        try Data(#"{"following":[{"id":"UCrick","name":"Rick"}],"watched":[],"searches":["a"]}"#.utf8).write(to: old.appending(path: "library.json"))
        XCTAssertEqual(Library(folder: old).rules, Rules())
        XCTAssertEqual(Library(folder: old).searches, ["a"])
        // Rules that can't be read take nothing else with them.
        try Data(#"{"following":[{"id":"UCrick","name":"Rick"}],"rules":{"hidesAI":"what","blockedWords":["b"]}}"#.utf8).write(to: old.appending(path: "library.json"))
        XCTAssertEqual(Library(folder: old).following, [rick])
        XCTAssertEqual(Library(folder: old).rules.blockedWords, ["b"])
    }
    func testNotingAVideosPlaceDoesNotTouchTheRules() {
        var changes = 0
        library.hidesChanged = { changes += 1 }
        library.change { $0.hidesAI = false }
        XCTAssertEqual(changes, 0, "nothing new")
        library.change { $0.hidesAI = true }
        library.remember(video("1")); library.note("1", seconds: 5, length: 100)
        library.change { $0.save(ChannelGroup(name: "Music")) }
        XCTAssertEqual(changes, 1, "a group hides nothing")
        XCTAssertTrue(Library(folder: folder).rules.hidesAI, "still saved after that")
    }

    // MARK: AI

    func testAIVideosNeverAppear() async { // A1, A3
        library.change { $0.hidesAI = true }
        let feed = await loaded(page([video("ai1"), video("1"), video("ai2"), video("2")], more: "x")) { _ in page([video("ai3"), video("3")]) }
        XCTAssertEqual(ids(feed), ["1", "2"])
        feed.continueLoading()
        while feed.hasMore { try? await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(ids(feed), ["1", "2", "3"])
    }
    func testOffAsksNothingAndShowsAll() async { // A6, A7
        let feed = await loaded(page([video("ai1"), video("1")]))
        XCTAssertEqual(ids(feed), ["ai1", "1"])
        var questions = await asked.ids
        XCTAssertEqual(questions, [])
        library.change { $0.hidesAI = true }
        XCTAssertEqual(ids(feed), ["ai1", "1"], "stays where it is until it is known what has to go")
        try? await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(ids(feed), ["1"])
        library.change { $0.hidesAI = false }
        XCTAssertEqual(ids(feed), ["ai1", "1"], "back at once")
        questions = await asked.ids
        XCTAssertEqual(questions.count, 2)
    }
    func testOffAndOnAgainKeepsYourPlace() async { // nothing jumps
        library.change { $0.hidesAI = true }
        let feed = await loaded(page((1...100).map { video("\($0)") }))
        XCTAssertEqual(ids(feed).count, 30)
        library.change { $0.hidesAI = false }
        XCTAssertEqual(ids(feed).count, 100)
        library.change { $0.hidesAI = true }
        XCTAssertEqual(ids(feed).count, 100)
    }
    func testLongListsAreCleanedFromTheTop() async { // A1
        let feed = await loaded(page((1...90).map { video($0 % 2 == 0 ? "ai\($0)" : "\($0)") }))
        library.change { $0.hidesAI = true }
        for _ in 0..<100 where ids(feed).contains(where: { $0.hasPrefix("ai") }) { try? await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(ids(feed).count, 45)
        XCTAssertFalse(ids(feed).contains { $0.hasPrefix("ai") })
    }
    func testEachVideoIsAskedAboutOnce() async { // A5
        library.change { $0.hidesAI = true }
        _ = await loaded(page([video("ai1"), video("1")]))
        _ = await loaded(page([video("ai1"), video("1"), video("2")]))
        let questions = await asked.ids
        XCTAssertEqual(questions.sorted(), ["1", "2", "ai1"])
        try? await Task.sleep(for: .seconds(1.5))
        let later = await AILabels(folder: folder) { _ in XCTFail("asked again"); return false }.look(at: ["ai1", "1"])
        XCTAssertEqual(later, ["ai1"], "also after the app was closed")
    }
    func testTwoListsAskOnce() async { // A5
        library.change { $0.hidesAI = true }
        async let one = loaded(page([video("ai1"), video("1")]))
        async let two = loaded(page([video("ai1"), video("1")]))
        let feeds = await [one, two]
        XCTAssertEqual(feeds.map(ids), [["1"], ["1"]])
        let questions = await asked.ids
        XCTAssertEqual(questions.count, 2)
    }
    func testLeavingTheScreenWhileItLoads() async { // A1
        library.change { $0.hidesAI = true }
        let feed = Feed(sieve: sieve)
        let load = Task { await feed.start(first: { try await Task.sleep(for: .milliseconds(100)); return page([video("ai1"), video("1")]) }, more: { _ in Page() }) }
        try? await Task.sleep(for: .milliseconds(30))
        load.cancel()
        await load.value
        XCTAssertEqual(ids(feed), ["1"])
    }
    func testALaterAnswerChangesNothingOnTheScreen() async { // nothing jumps
        library.change { $0.hidesAI = true }
        await asked.slow(true)
        let feed = await loaded(page([video("ai1"), video("1")]))
        await asked.slow(false)
        let known = await labels.look(at: ["ai1"])
        XCTAssertEqual(known, ["ai1"])
        XCTAssertEqual(ids(feed), ["ai1", "1"])
    }
    func testEarlyOnesAreLookedAtToo() async { // A1
        library.change { $0.hidesAI = true }
        let feed = Feed(sieve: sieve)
        await feed.start(first: {
            await feed.showEarly([.video(video("ai1")), .video(video("1"))])
            try await Task.sleep(for: .milliseconds(200))
            let early = await MainActor.run { feed.shown.map(\.id) }
            XCTAssertEqual(early, ["1"])
            return page([video("ai1"), video("1"), video("2")])
        }, more: { _ in Page() })
        XCTAssertEqual(ids(feed), ["1", "2"])
    }
    func testBlockedOnesAreNotAskedAbout() async {
        library.change { $0.hidesAI = true; $0.block(rick) }
        _ = await loaded(page([video("1", by: rick), video("2")]))
        let questions = await asked.ids
        XCTAssertEqual(questions, ["2"])
    }
    func testASlowAnswerDoesNotHoldUpTheList() async { // A4
        library.change { $0.hidesAI = true }
        await asked.slow(true)
        let start = Date()
        let feed = await loaded(page([video("ai1"), video("1")]))
        XCTAssertLessThan(Date().timeIntervalSince(start), 4)
        XCTAssertEqual(ids(feed), ["ai1", "1"], "not known, so it stays")
    }
    func testARefusalIsRespected() async { // A4
        library.change { $0.hidesAI = true }
        await asked.refuse(true)
        let feed = await loaded(page([video("ai1"), video("1")]))
        XCTAssertEqual(ids(feed), ["ai1", "1"])
        await asked.refuse(false)
        await asked.forget()
        _ = await loaded(page([video("ai5")]))
        let questions = await asked.ids
        XCTAssertEqual(questions, [], "left in peace for ten minutes")
    }
    func testLongListsAreLookedAtBitByBit() async {
        library.change { $0.hidesAI = true }
        let many = (1...100).map { video($0 <= 60 ? "ai\($0)" : "\($0)") }
        let feed = await loaded(page(many))
        XCTAssertEqual(ids(feed).first, "61", "goes on until there is something to show")
        let questions = await asked.ids
        XCTAssertEqual(questions.count, 90)
        XCTAssertTrue(feed.hasMore)
        XCTAssertFalse(ids(feed).contains("95"), "waits until you come near it")
    }
    func testOnlyAIIsNeverShownAsSomethingElse() async {
        library.change { $0.hidesAI = true }
        let feed = await loaded(page((1...150).map { video("ai\($0)") }))
        XCTAssertEqual(ids(feed), [])
        XCTAssertFalse(feed.hasMore)
        XCTAssertFalse(feed.isLoading)
    }
}

/// Answers in place of YouTube, and keeps what was asked.
private final class FakeYouTube: URLProtocol {
    nonisolated(unsafe) static var asked: [(request: URLRequest, body: String)] = []
    nonisolated(unsafe) static var answer: (String) -> (Int, String) = { _ in (200, "{}") }
    override class func canInit(with request: URLRequest) -> Bool { request.url?.host() == "m.youtube.com" }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        var data = request.httpBody ?? Data()
        if let stream = request.httpBodyStream {
            stream.open()
            var part = [UInt8](repeating: 0, count: 4096)
            while case let count = stream.read(&part, maxLength: part.count), count > 0 { data.append(contentsOf: part[..<count]) }
        }
        let body = String(decoding: data, as: UTF8.self)
        Self.asked.append((request, body))
        let (code, text) = Self.answer(body)
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: code, httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(text.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

@MainActor final class AskingTests: XCTestCase {
    private var headers: (@Sendable () async -> [String: String])!
    override func setUp() async throws {
        FakeYouTube.asked = []
        URLProtocol.registerClass(FakeYouTube.self)
        (headers, YouTube.accountHeaders) = (YouTube.accountHeaders, { ["Authorization": "SAPISIDHASH mine", "Cookie": "SAPISID=mine"] })
    }
    override func tearDown() async throws {
        URLProtocol.unregisterClass(FakeYouTube.self)
        YouTube.accountHeaders = headers
    }

    func testLookingForAIDoesNotSayWhoYouAre() async throws { // A9
        let old = YouTube.visitor
        defer { YouTube.visitor = old }
        YouTube.visitor = "my-visitor-name"
        FakeYouTube.answer = { _ in (200, #"{"engagementPanels":[{"items":[{"howThisWasMadeSectionViewModel":{"bodyHeader":{"content":"Made with AI"}}}]}]}"#) }
        let isAI = try await YouTube.isMadeWithAI("abc")
        XCTAssertTrue(isAI)
        let (request, body) = try XCTUnwrap(FakeYouTube.asked.first)
        XCTAssertTrue(body.contains("abc"))
        XCTAssertFalse(body.contains("my-visitor-name"))
        XCTAssertTrue(request.url!.absoluteString.contains("fields="), "only the one line, not the whole page")
        for name in ["Authorization", "Cookie", "X-Goog-Visitor-Id"] { XCTAssertNil(request.value(forHTTPHeaderField: name), name) }
        // The usual lists do say it, so this test would notice a mix-up.
        _ = try? await YouTube.home()
        XCTAssertEqual(FakeYouTube.asked.last?.request.value(forHTTPHeaderField: "Authorization"), "SAPISIDHASH mine")
    }

    func testOneChannelOfAGroupCanFail() async throws { // G10
        FakeYouTube.answer = { body in
            body.contains("UCbad") ? (500, "") : (200, #"{"contents":{"videoWithContextRenderer":{"videoId":"v1","headline":{"simpleText":"New song"},"publishedTimeText":{"simpleText":"1 day ago"},"lengthText":{"simpleText":"3:20"}}}}"#)
        }
        let (videos, missing) = try await YouTube.latest(from: [Channel(id: "UCgood", name: "Good"), Channel(id: "UCbad", name: "Bad")])
        XCTAssertEqual(videos.map(\.id), ["v1"], "the others are shown")
        XCTAssertEqual(missing, 1, "and the list says that one is missing")
    }
}
