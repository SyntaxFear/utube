import XCTest
@testable import UTube

/// Auto-download: watched videos kept on the phone by themselves. Nothing is heard here.
@MainActor final class AutoDownloadTests: XCTestCase {
    private var folder: URL!
    private var support: URL!
    private var library: Library!
    private var store: YouTubeOffline!
    private var wifi = true
    private var asked: [String] = []
    private var refused: Set<String> = []
    private var gated: Set<String> = []
    private var opened: Set<String> = []

    override func setUp() async throws {
        let place = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        (folder, support) = (place.appending(path: "YouTube"), place.appending(path: "Support"))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        wifi = true
        asked = []
        refused = []
        gated = []
        opened = []
        library = Library(folder: support.appending(path: "Library"))
        let sound = webm(seconds: 2)
        store = YouTubeOffline(folder: folder,
            askAudio: { [unowned self] id in
                self.asked.append(id)
                return YouTube.OfflineAudio(url: URL(string: "https://example.invalid/\(id)")!, size: sound.count,
                                            title: "Song \(id)", channel: "Channel", seconds: 2, isOpus: true)
            },
            fetch: { [unowned self] audio in
                let id = audio.url.lastPathComponent
                while self.gated.contains(id) && !self.opened.contains(id) { try await Task.sleep(for: .milliseconds(20)) }
                if self.refused.contains(id) { throw YouTubeOffline.Refused() }
                return sound
            })
        store.retryDelay = 0.01
        store.settings = UserDefaults(suiteName: "AutoDownloadTests-\(UUID())")!
        store.autoLimit = 0
        store.wifiOnly = true
        store.onWiFi = { [unowned self] in self.wifi }
        store.history = { [unowned self] in self.library.watched }
        library.noted = { [weak store] in store?.noted($0) }
    }
    override func tearDown() async throws {
        store.autoLimit = 0
        try? FileManager.default.removeItem(at: folder.deletingLastPathComponent())
    }

    private func webm(seconds: Int = 2) -> Data {
        var bytes: [UInt8] = []
        func vint(_ n: Int) -> [UInt8] { n < 127 ? [UInt8(0x80 | n)] : [UInt8((n >> 8) | 0x40), UInt8(n & 0xFF)] }
        let head: [UInt8] = Array("OpusHead".utf8) + [1, 2, 0x38, 0x01, 0x80, 0xBB, 0, 0, 0, 0, 0]
        var entry: [UInt8] = [0xD7, 0x81, 1] + [0x63, 0xA2] + vint(head.count) + head
        let tracks: [UInt8] = [0xAE] + vint(entry.count) + entry
        var segment: [UInt8] = [0x16, 0x54, 0xAE, 0x6B] + vint(tracks.count) + tracks
        var cluster: [UInt8] = []
        for _ in 0..<(seconds * 50) {
            let block: [UInt8] = [0x81, 0, 0, 0x80, 0x78, 0xAA, 0x55]
            cluster += [0xA3] + vint(block.count) + block
        }
        segment += [0x1F, 0x43, 0xB6, 0x75] + vint(cluster.count) + cluster
        bytes += [0x18, 0x53, 0x80, 0x67] + vint(segment.count) + segment
        return Data(bytes)
    }

    private func waiting(_ seconds: Double = 6, until done: () -> Bool) async {
        let end = Date().addingTimeInterval(seconds)
        while !done() && Date() < end { try? await Task.sleep(for: .milliseconds(30)) }
    }
    private func settled(_ seconds: Double = 0.6) async { try? await Task.sleep(for: .seconds(seconds)) }
    private func auto() -> Set<String> { Set(store.videos.filter { $0.isAuto == true }.map(\.id)) }

    /// Watches a video the way the player notes it.
    private func watch(_ id: String, seconds: Double, length: Double = 600, live: Bool = false) {
        library.remember(Video(id: id, title: "Video \(id)", channel: "Channel", length: "10:00", isLive: live))
        library.note(id, seconds: seconds, length: length)
    }
    private func watchFully(_ id: String, length: Double = 600, live: Bool = false) { watch(id, seconds: length * 0.3, length: length, live: live) }

    // MARK: Nothing is lost

    func testWithoutTheHistoryNothingIsRemoved() async {
        store.autoLimit = 25
        watchFully("a")
        await waiting { self.store.isSaved("a") }
        store.knowsHistory = { false }
        store.history = { [] }
        store.noted(nil)
        await settled(1)
        XCTAssertEqual(auto(), ["a"])
        store.keepAll()
        store.knowsHistory = { true }
        store.noted(nil)
        await settled(1)
        XCTAssertTrue(store.isSaved("a"), "after a damaged history they are yours")
    }
    func testWhatPlaysIsNotRemoved() async {
        store.autoLimit = 25
        watchFully("a")
        await waiting { self.store.isSaved("a") }
        store.isPlaying = { $0 == "yt-a.ogg" }
        library.forgetAllWatched()
        await settled(1)
        XCTAssertTrue(store.isSaved("a"))
        store.isPlaying = { _ in false }
        store.autoChanged()
        await waiting { !self.store.isSaved("a") }
        XCTAssertFalse(store.isSaved("a"))
    }
    func testWiFiGoingAwayStopsADownloadUntilItIsBack() async {
        store.autoLimit = 25
        refused = ["a"]
        store.retryDelay = 0.3
        watchFully("a")
        await waiting { self.store.isSaving("a") }
        wifi = false
        await waiting { !self.store.isSaving("a") }
        XCTAssertFalse(store.isSaved("a"))
        (wifi, refused) = (true, [])
        store.autoChanged()
        await waiting { self.store.isSaved("a") }
        XCTAssertTrue(store.isSaved("a"), "it begins again")
    }
    func testAnUnreadableListIsKeptAside() throws {
        let place = folder.appending(path: "broken")
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        try Data("no list".utf8).write(to: place.appending(path: "videos.json"))
        let settings = UserDefaults(suiteName: "AutoDownloadTests-\(UUID())")!
        settings.set(0, forKey: "offlineAuto")
        _ = YouTubeOffline(folder: place, settings: settings)
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: place.path()).contains { $0.hasPrefix("videos-unreadable") })
    }

    // MARK: The rule

    func testOnByDefaultKeepingTheNewest200() {
        // A fresh install, with nothing chosen yet.
        let fresh = YouTubeOffline(folder: folder.appending(path: "fresh"), settings: UserDefaults(suiteName: "AutoDownloadTests-\(UUID())")!)
        XCTAssertEqual(fresh.autoLimit, 200, "Auto-download is on at first, keeping 200 videos")
        XCTAssertTrue(fresh.wifiOnly, "and only on Wi‑Fi")
        fresh.autoLimit = 0
        // Off stays off at the next launch.
        let again = YouTubeOffline(folder: folder.appending(path: "fresh"), settings: fresh.settings)
        XCTAssertEqual(again.autoLimit, 0)
    }

    func testOnlyVideosWatchedLongEnoughCount() {
        func keeps(_ seconds: Double, _ length: Double) -> Bool {
            var item = Library.Watched(video: Video(id: "v", title: "V"))
            item.seconds = seconds; item.length = length
            return item.keepsOffline
        }
        XCTAssertTrue(keeps(60, 300), "a minute and a fifth of it")
        XCTAssertTrue(keeps(61, 100), "more than a fifth")
        XCTAssertFalse(keeps(59, 100), "less than a minute")
        XCTAssertFalse(keeps(60, 400), "a minute, but less than a fifth of it")
        XCTAssertFalse(keeps(0, 0), "no length known")
        XCTAssertTrue(keeps(19, 20), "a short video heard to its end")
        XCTAssertFalse(keeps(10, 20), "half of a short video is not the end")
    }

    // MARK: Keeping

    func testWatchedVideosAreSavedNewestFirstAndOnlyUpToTheLimit() async {
        store.autoLimit = 2
        watch("old", seconds: 120)
        watch("mid", seconds: 120)
        watch("new", seconds: 120)
        await waiting { self.store.isSaved("new") && self.store.isSaved("mid") && !self.store.isSaving("new") && !self.store.isSaving("mid") }
        XCTAssertEqual(auto(), ["new", "mid"], "the newest watched are kept, no more than the chosen number")
        await settled()
        XCTAssertFalse(store.isSaved("old"))
        XCTAssertFalse(asked.contains("old"), "an older one than the limit is not downloaded at all")
        XCTAssertNil(store.problem)
    }

    func testNotEnoughWatchedOrLiveIsNotSaved() async {
        store.autoLimit = 10
        watch("short", seconds: 30, length: 600)
        watch("live", seconds: 300, length: 600, live: true)
        watch("good", seconds: 300, length: 600)
        await waiting { self.store.isSaved("good") && !self.store.isSaving("good") }
        await settled()
        XCTAssertEqual(auto(), ["good"])
        XCTAssertFalse(asked.contains("short"))
        XCTAssertFalse(asked.contains("live"))
    }

    func testWhenMoreAreWatchedTheOldestKeptLeaves() async {
        store.autoLimit = 2
        watchFully("a"); watchFully("b")
        await waiting { self.store.isSaved("a") && self.store.isSaved("b") }
        await settled(0.8)
        XCTAssertEqual(auto(), ["b", "a"])
        watchFully("c")
        await waiting { self.store.isSaved("c") && !self.store.isSaved("a") }
        await settled(0.8)
        XCTAssertEqual(auto(), ["c", "b"], "the oldest one kept by Auto-download left the phone")
        let file = folder.appending(path: "yt-a.ogg")
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path(percentEncoded: false)), "its file is gone too")
    }

    func testAVideoSavedByHandStaysAndIsNotCounted() async {
        store.autoLimit = 2
        store.save(Video(id: "mine", title: "Mine"))
        await waiting { self.store.isSaved("mine") }
        // Watched, but saved by hand: it keeps its place and Auto-download keeps two others.
        watchFully("mine"); watchFully("a"); watchFully("b"); watchFully("c")
        await waiting { self.store.isSaved("c") && self.store.isSaved("b") && !self.store.isSaving("b") && !self.store.isSaving("c") && !self.store.isSaving("a") }
        await settled()
        XCTAssertEqual(auto(), ["c", "b"])
        XCTAssertTrue(store.isSaved("mine"))
        XCTAssertEqual(store.videos.first { $0.id == "mine" }?.isAuto, nil)
        // Even when the history is cleared, what you saved yourself stays.
        library.forgetAllWatched()
        await waiting { self.auto().isEmpty }
        XCTAssertTrue(store.isSaved("mine"))
        XCTAssertFalse(store.isSaved("b"))
    }

    // MARK: Trouble

    func testAVideoThatCantBeSavedIsPassedOverAndTheNextGoesOn() async {
        refused = ["bad"]
        store.autoLimit = 5
        watchFully("good1"); watchFully("bad"); watchFully("good2")
        await waiting(10) { self.store.isSaved("good1") && self.store.isSaved("good2") && !self.store.isSaving("good1") && !self.store.isSaving("good2") && !self.store.isSaving("bad") }
        await settled()
        XCTAssertEqual(auto(), ["good2", "good1"])
        XCTAssertFalse(store.isSaved("bad"))
        XCTAssertNil(store.problem, "Auto-download never nags about a video it couldn't save")
        let tries = asked.filter { $0 == "bad" }.count
        XCTAssertEqual(tries, 5, "it was tried a few times")
        await settled(1.2)
        XCTAssertEqual(asked.filter { $0 == "bad" }.count, tries, "then left alone, not tried again and again")
    }

    func testMobileDataWaitsUntilWiFiWhenWiFiOnly() async {
        wifi = false
        store.autoLimit = 3
        watchFully("a"); watchFully("b")
        await settled(1)
        XCTAssertTrue(store.videos.isEmpty, "nothing is downloaded on mobile data")
        wifi = true
        store.autoChanged()
        await waiting { self.store.isSaved("a") && self.store.isSaved("b") }
        XCTAssertEqual(auto(), ["b", "a"])
    }

    func testMobileDataWorksWhenWiFiOnlyIsOff() async {
        wifi = false
        store.wifiOnly = false
        store.autoLimit = 3
        watchFully("a")
        await waiting { self.store.isSaved("a") }
        XCTAssertTrue(store.isSaved("a"))
    }

    // MARK: Removing and changing your mind

    func testRemovedVideoStaysAwayUntilWatchedAgain() async {
        store.autoLimit = 3
        watchFully("a"); watchFully("b")
        await waiting { self.store.isSaved("a") && self.store.isSaved("b") }
        store.remove("b")
        await settled(1)
        XCTAssertFalse(store.isSaved("b"), "it is not saved again right away")
        XCTAssertTrue(store.isSaved("a"))
        library.note("b", seconds: 400, length: 600) // watched again
        await waiting { self.store.isSaved("b") }
        XCTAssertTrue(store.isSaved("b"))
    }

    func testCanceledAutoDownloadStaysAwayUntilWatchedAgain() async {
        gated = ["slow"]
        store.autoLimit = 3
        watchFully("slow")
        await waiting { self.store.isSaving("slow") }
        store.cancel("slow")
        opened = ["slow"]
        await settled(0.8)
        XCTAssertFalse(store.isSaved("slow"))
        XCTAssertNil(store.problem)
        gated = []; opened = []
        library.note("slow", seconds: 400, length: 600)
        await waiting { self.store.isSaved("slow") }
        XCTAssertTrue(store.isSaved("slow"))
    }

    func testALowerLimitRemovesTheOldestAndZeroStops() async {
        store.autoLimit = 3
        watchFully("a"); watchFully("b"); watchFully("c")
        await waiting { self.store.isSaved("a") && self.store.isSaved("b") && self.store.isSaved("c") }
        await settled(0.8)
        store.autoLimit = 1
        await waiting { self.auto() == ["c"] }
        XCTAssertEqual(auto(), ["c"])
        // Off: what is already kept stays, but nothing new is downloaded.
        store.autoLimit = 0
        watchFully("d")
        await settled(1)
        XCTAssertEqual(auto(), ["c"])
        XCTAssertFalse(asked.contains("d"))
    }

    func testAManualRemovalLetsTheNextWatchedOneIn() async {
        store.autoLimit = 1
        watchFully("a"); watchFully("b")
        await waiting { self.store.isSaved("b") && !self.store.isSaving("b") }
        await settled(0.8)
        XCTAssertEqual(auto(), ["b"])
        store.remove("b")
        await waiting { self.store.isSaved("a") && !self.store.isSaving("a") }
        await settled(0.8)
        XCTAssertEqual(auto(), ["a"], "the next newest watched one takes the place")
    }

    func testEverythingIsKeptAfterARestart() async {
        store.autoLimit = 2
        watchFully("a"); watchFully("b")
        await waiting { self.store.isSaved("a") && self.store.isSaved("b") }
        // A new launch: the list remembers which ones Auto-download kept.
        let again = YouTubeOffline(folder: folder)
        XCTAssertEqual(Set(again.videos.filter { $0.isAuto == true }.map(\.id)), ["a", "b"])
        XCTAssertEqual(again.videos.first { $0.id == "a" }?.isAuto, true)
    }

    func testARecordedProgressFromAPlayerDownloadIsNotNeededBeforeTheMinute() async {
        store.autoLimit = 3
        library.remember(Video(id: "v", title: "V"))
        for second in stride(from: 5.0, through: 110.0, by: 5) { library.note("v", seconds: second, length: 600) }
        await settled(0.8)
        XCTAssertTrue(store.videos.isEmpty, "nothing yet: less than a fifth of it")
        library.note("v", seconds: 120, length: 600)
        await waiting { self.store.isSaved("v") }
        XCTAssertTrue(store.isSaved("v"))
    }
}

extension AutoDownloadTests {
    func testARemovedVideoStaysAwayAfterARestartToo() async {
        store.autoLimit = 2
        watchFully("a"); watchFully("b")
        await waiting { self.store.isSaved("a") && self.store.isSaved("b") }
        await settled(0.8)
        store.remove("b")
        await waiting { !self.store.isSaved("b") && !self.store.isSaving("b") }
        await settled(0.8)
        // A new launch with the same history: removed stays removed, so "a" is not kept in its place.
        store.autoLimit = 0
        let again = YouTubeOffline(folder: folder,
            askAudio: { id in YouTube.OfflineAudio(url: URL(string: "https://example.invalid/\(id)")!, size: self.webm(seconds: 2).count, title: "Song", channel: "C", seconds: 2, isOpus: true) },
            fetch: { _ in self.webm(seconds: 2) }, settings: store.settings)
        again.onWiFi = { true }
        again.history = { [unowned self] in self.library.watched }
        again.autoLimit = 2
        await waiting(3) { again.isSaved("a") && !again.isSaving("a") }
        await settled(0.8)
        XCTAssertFalse(again.isSaved("b"), "you removed it; it does not come back by itself")
        XCTAssertTrue(again.isSaved("a"), "the other one you still want is kept")
        again.autoLimit = 0
    }

    func testAVideoLeftOutIsTriedAgainLaterByItself() async {
        refused = ["bad"]
        store.autoLimit = 3
        store.retryAfter = 0.6
        watchFully("bad")
        await waiting { self.asked.filter { $0 == "bad" }.count == 5 && !self.store.isSaving("bad") }
        XCTAssertFalse(store.isSaved("bad"))
        refused = []
        // No new watch, no change of settings: the wait runs out and it tries by itself.
        await waiting(4) { self.store.isSaved("bad") && !self.store.isSaving("bad") }
        XCTAssertTrue(store.isSaved("bad"))
        XCTAssertNil(store.problem)
    }

    func testWhenTheInternetIsBackTheLeftOutOnesAreTriedAgainAtOnce() async {
        refused = ["bad"]
        store.autoLimit = 3
        store.retryAfter = 3600
        watchFully("bad")
        await waiting { self.asked.filter { $0 == "bad" }.count == 5 && !self.store.isSaving("bad") }
        await settled(0.6)
        XCTAssertFalse(store.isSaved("bad"))
        refused = []
        store.retryFailed()
        await waiting { self.store.isSaved("bad") }
        XCTAssertTrue(store.isSaved("bad"))
    }
}

extension AutoDownloadTests {
    func testWhatWasWatchedBeforeTheFeatureWasOnIsNotDownloaded() async {
        // Videos listened to long ago, before Auto-download was ever on.
        let old = YouTubeOffline(folder: folder, settings: UserDefaults(suiteName: "AutoDownloadTests-\(UUID())")!)
        XCTAssertEqual(old.autoLimit, 200)
        old.autoLimit = 0
        library.remember(Video(id: "ancient", title: "Ancient"))
        library.note("ancient", seconds: 400, length: 600)
        // Now the feature is switched on, with that history already there.
        store.autoLimit = 200
        await settled(1)
        XCTAssertTrue(store.videos.isEmpty, "nothing old is downloaded just because the feature was switched on")
        XCTAssertTrue(asked.isEmpty)
        // Only a video watched from now on is kept.
        watchFully("fresh")
        await waiting { self.store.isSaved("fresh") && !self.store.isSaving("fresh") }
        await settled(0.8)
        XCTAssertEqual(auto(), ["fresh"])
        XCTAssertFalse(store.isSaved("ancient"))
        XCTAssertFalse(asked.contains("ancient"))
        old.autoLimit = 0
    }

    func testWhatWasWatchedWhileOffIsNotDownloadedWhenSwitchedOnLater() async {
        store.autoLimit = 0
        watchFully("whileOff")
        await settled(0.5)
        store.autoLimit = 200
        await settled(1)
        XCTAssertTrue(store.videos.isEmpty, "watched while it was off")
        watchFully("whileOn")
        await waiting { self.store.isSaved("whileOn") }
        await settled(0.8)
        XCTAssertEqual(auto(), ["whileOn"])
        XCTAssertFalse(asked.contains("whileOff"))
    }

    func testOnlyVideosWatchedWhileOnAreKeptAfterARestart() async {
        store.autoLimit = 3
        watchFully("new1")
        await waiting { self.store.isSaved("new1") && !self.store.isSaving("new1") }
        // An old video that was in the history before the feature was ever on.
        store.autoLimit = 0
        library.remember(Video(id: "older", title: "Older"))
        library.note("older", seconds: 400, length: 600)
        // Next launch: same history and settings. The old one stays out; the one watched while on stays in.
        let again = YouTubeOffline(folder: folder,
            askAudio: { id in YouTube.OfflineAudio(url: URL(string: "https://example.invalid/\(id)")!, size: self.webm(seconds: 2).count, title: "Song", channel: "C", seconds: 2, isOpus: true) },
            fetch: { _ in self.webm(seconds: 2) }, settings: store.settings)
        again.onWiFi = { true }
        again.history = { [unowned self] in self.library.watched }
        again.autoLimit = 3
        await waiting(3) { again.isSaved("older") || again.isSaving("older") }
        XCTAssertFalse(again.isSaved("older"), "older was noted while the feature was off, so it is not kept")
        XCTAssertTrue(again.isSaved("new1"))
        XCTAssertTrue(again.videos.contains { $0.id == "new1" && $0.isAuto == true })
        again.autoLimit = 0
    }

    /// The real Wi‑Fi watcher: not on Wi‑Fi in the simulator, so nothing should start.
    func testTheRealWiFiWatcherIsSilentWithoutWiFi() async {
        let real = YouTubeOffline(folder: folder.appending(path: "real"))
        real.retryDelay = 0.01
        real.wifiOnly = true
        real.history = { [unowned self] in self.library.watched }
        watchFully("x")
        real.autoLimit = 3
        await settled(1.2)
        if !real.onWiFi() { XCTAssertTrue(real.videos.isEmpty, "waits for Wi‑Fi") }
        real.autoLimit = 0
        real.wifi.cancel()
    }
}

extension AutoDownloadTests {
    func testSwitchingOffWhileOneIsBeingSavedKeepsTheOthers() async {
        gated = ["slow"]
        store.autoLimit = 5
        watchFully("a"); watchFully("b")
        await waiting { self.store.isSaved("a") && self.store.isSaved("b") && self.store.saving.isEmpty }
        watchFully("slow")
        await waiting { self.store.isSaving("slow") }
        store.autoLimit = 0
        opened = ["slow"]
        await waiting { !self.store.isSaving("slow") }
        await settled()
        XCTAssertTrue(auto().isSuperset(of: ["a", "b"]), "what is already kept stays when it is switched off")
    }

    func testPlayingAKeptVideoAgainFromTheStartDoesNotRemoveIt() async {
        store.autoLimit = 5
        watchFully("a")
        await waiting { self.store.isSaved("a") && self.store.saving.isEmpty }
        // Played again from its start, and left after a few seconds for another one.
        library.note("a", seconds: 5, length: 600)
        watchFully("b")
        await waiting { self.store.isSaved("b") && self.store.saving.isEmpty }
        await settled(0.8)
        XCTAssertEqual(auto(), ["a", "b"], "it was watched long enough once, and is still among the newest")
        XCTAssertEqual(asked.filter { $0 == "a" }.count, 1, "and it is not downloaded a second time")
    }
}
