import AVFoundation
import XCTest
@testable import UTube

/// Your own music. Everything is measured in numbers; nothing can be heard.
@MainActor final class OfflineTests: XCTestCase {
    private var folder: URL!
    private var support: URL!
    private var store: SongStore!

    override func setUp() async throws {
        let place = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        (folder, support) = (place.appending(path: "Music"), place.appending(path: "Support"))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        store = SongStore(folder: folder, support: support)
        store.order = .title
    }
    override func tearDown() async throws { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }

    /// A very quiet tone in a file.
    @discardableResult
    private func tone(_ name: String, seconds: Double = 1, frequency: Double = 64, rate: Double = 44100, channels: UInt32 = 2, in place: URL? = nil) throws -> URL {
        let url = (place ?? folder).appending(path: name)
        let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: channels)!
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        let sound = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(seconds * rate))!
        sound.frameLength = sound.frameCapacity
        for channel in 0..<Int(channels) {
            for i in 0..<Int(sound.frameLength) { sound.floatChannelData![channel][i] = Float(0.01 * sin(2 * .pi * frequency * Double(i) / rate)) }
        }
        try file.write(from: sound)
        return url
    }

    /// How loud a tone comes out at the end of the chain, compared with a flat one, in decibels.
    private func loudness(of frequency: Double, gains: [Float], isOn: Bool = true) throws -> Double {
        let file = try AVAudioFile(forReading: try tone("tone-\(UUID()).wav", seconds: 2, frequency: frequency))
        let chain = SoundChain()
        try chain.engine.enableManualRenderingMode(.offline, format: file.processingFormat, maximumFrameCount: 4096)
        chain.speed.bypass = true
        chain.fit(file.processingFormat)
        chain.use(gains: gains, isOn: isOn)
        chain.song.scheduleFile(file, at: nil)
        try chain.engine.start()
        chain.song.play()
        let part = AVAudioPCMBuffer(pcmFormat: chain.engine.manualRenderingFormat, frameCapacity: 4096)!
        var (sum, count) = (0.0, 0)
        for turn in 0..<18 {
            _ = try chain.engine.renderOffline(4096, to: part)
            guard turn > 6 else { continue } // The filters need a moment to settle.
            for i in 0..<Int(part.frameLength) { sum += pow(Double(part.floatChannelData![0][i]), 2); count += 1 }
        }
        return 20 * log10(sqrt(sum / Double(count)) / (0.01 / sqrt(2)))
    }

    func testTheEqualizerReallyChangesTheSound() throws {
        let flat = Equalizer.presets[0].gains
        var bass = flat
        bass[1] = 12
        XCTAssertEqual(try loudness(of: 64, gains: flat), 0, accuracy: 0.6, "flat leaves the sound alone")
        // 12 up at 64 Hz, and 6 down for everything, so that it can't crackle.
        XCTAssertEqual(try loudness(of: 64, gains: bass), 6, accuracy: 1)
        XCTAssertEqual(try loudness(of: 4000, gains: bass), -6, accuracy: 1, "high sounds are not raised with the bass")
        XCTAssertEqual(try loudness(of: 64, gains: bass, isOn: false), 0, accuracy: 0.6, "switched off")
    }

    func testTheEqualizerIsRemembered() {
        let name = "test-\(UUID())"
        let place = UserDefaults(suiteName: name)!
        defer { place.removePersistentDomain(forName: name) }
        let one = Equalizer(store: place)
        XCTAssertFalse(one.isOn)
        one.use("Bass boost")
        XCTAssertTrue(one.isOn)
        one.set(9, to: 99)
        let two = Equalizer(store: place)
        XCTAssertTrue(two.isOn)
        XCTAssertEqual(two.gains[0], 7)
        XCTAssertEqual(two.gains[9], 12, "never more than the limit")
        XCTAssertNil(two.preset, "changed by hand")
    }

    func testAddingFindingAndDeletingMusic() async throws {
        let outside = folder.deletingLastPathComponent().appending(path: "Elsewhere")
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        let first = try tone("Beta.wav", in: outside)
        try Data("not music".utf8).write(to: outside.appending(path: "broken.mp3"))
        try Data("text".utf8).write(to: outside.appending(path: "notes.txt"))
        await store.add([outside])
        XCTAssertEqual(store.songs.map(\.title), ["Beta"], "only what can be played")
        XCTAssertEqual(store.songs[0].length, 1, accuracy: 0.05)
        await store.add([first])
        XCTAssertEqual(store.songs.count, 1, "the same file is not added twice")
        try tone("Alpha.wav") // Put there with the Files app.
        await store.look()
        XCTAssertEqual(store.songs.map(\.title), ["Alpha", "Beta"])
        XCTAssertEqual(SongStore(folder: folder, support: support).songs.count, 2, "known at once after a restart")
        store.delete(store.songs[0])
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appending(path: "Alpha.wav").path()))
        XCTAssertTrue(FileManager.default.fileExists(atPath: first.path()), "the copy elsewhere stays")
        XCTAssertEqual(store.songs.map(\.title), ["Beta"])
    }

    private func player() -> SongPlayer { SongPlayer(store: store, equalizer: Equalizer(store: UserDefaults(suiteName: "test-player")!)) }
    private func wait(_ seconds: Double = 6, until done: () -> Bool) async {
        let end = Date().addingTimeInterval(seconds)
        while !done() && Date() < end { try? await Task.sleep(for: .milliseconds(50)) }
    }

    func testSongsFollowEachOtherAlsoWithOtherFormats() async throws {
        try tone("1.wav", seconds: 0.8)
        try tone("2.wav", seconds: 0.8, rate: 48000, channels: 1)
        try tone("3.wav", seconds: 0.8, rate: 22050)
        await store.look()
        let player = player()
        player.repeats = .off
        var tookOver = 0
        player.takesOver = { tookOver += 1 }
        player.play(store.songs[0], in: store.songs)
        XCTAssertFalse(player.isPaused)
        await wait { player.song?.title == "3" }
        XCTAssertEqual(player.song?.title, "3")
        await wait { player.isPaused }
        XCTAssertTrue(player.isPaused, "stops after the last one")
        XCTAssertEqual(tookOver, 1)
        player.repeats = .all
        player.next()
        XCTAssertEqual(player.song?.title, "1", "begins again")
        player.close()
        XCTAssertNil(player.song)
    }

    func testPauseSeekAndGoingBack() async throws {
        try tone("1.wav", seconds: 20)
        try tone("2.wav", seconds: 20)
        await store.look()
        let player = player()
        player.repeats = .off
        player.play(store.songs[1], in: store.songs)
        player.seek(to: 10)
        await wait(3) { player.time > 10.2 }
        XCTAssertGreaterThan(player.time, 10.2)
        player.pause()
        let stopped = player.time
        XCTAssertEqual(stopped, 10.5, accuracy: 0.6)
        try await Task.sleep(for: .milliseconds(400))
        XCTAssertEqual(player.time, stopped)
        player.resume()
        await wait(3) { player.time > stopped + 0.2 }
        XCTAssertGreaterThan(player.time, stopped)
        player.previous()
        XCTAssertEqual(player.song?.title, "2", "after five seconds, back means from the start")
        XCTAssertLessThan(player.time, 0.5)
        player.previous()
        XCTAssertEqual(player.song?.title, "1")
        player.removed(store.songs[0])
        XCTAssertEqual(player.song?.title, "2", "a deleted song makes way for the next")
        player.close()
    }

    func testAMissingFileIsPassedOver() async throws {
        for name in ["1.wav", "2.wav", "3.wav"] { try tone(name, seconds: 5) }
        await store.look()
        try FileManager.default.removeItem(at: folder.appending(path: "2.wav"))
        let player = player()
        player.play(store.songs[0], in: store.songs)
        player.next()
        XCTAssertEqual(player.song?.title, "3")
        player.close()
    }

    func testItEndsWhenTheLastFileIsMissing() async throws {
        for name in ["1.wav", "2.wav"] { try tone(name, seconds: 0.8) }
        await store.look()
        try FileManager.default.removeItem(at: folder.appending(path: "2.wav"))
        let player = player()
        player.repeats = .off
        player.play(store.songs[0], in: store.songs)
        await wait { player.isPaused }
        XCTAssertTrue(player.isPaused, "it doesn't begin again from the first")
        XCTAssertEqual(player.song?.title, "1")
        player.close()
    }

    func testDeletingAPausedSongStartsNothing() async throws {
        for name in ["1.wav", "2.wav"] { try tone(name, seconds: 5) }
        await store.look()
        let player = player()
        player.play(store.songs[0], in: store.songs)
        player.pause()
        player.removed(store.songs[0])
        XCTAssertNil(player.song)
        XCTAssertTrue(player.isPaused)
    }

    func testShuffleKeepsTheSongAndPlaysAll() async throws {
        for number in 1...6 { try tone("\(number).wav", seconds: 5) }
        await store.look()
        let player = player()
        player.play(store.songs[2], in: store.songs)
        player.toggleShuffle()
        XCTAssertEqual(player.song?.title, "3")
        XCTAssertEqual(Set(player.order.map(\.id)).count, 6)
        XCTAssertEqual(player.place, 0)
        player.toggleShuffle()
        XCTAssertEqual(player.order, store.songs)
        XCTAssertEqual(player.place, 2)
        player.close()
    }

    func testYouTubeAndYourMusicNeverPlayTogether() async throws {
        try tone("1.wav", seconds: 5)
        await store.look()
        let songs = player()
        let videos = Player(library: Library(folder: support.appending(path: "Library"))) { _ in WatchInfo() }
        videos.takesOver = { songs.close() }
        songs.takesOver = { videos.standAside() }
        songs.play(store.songs[0], in: store.songs)
        videos.play(Video(id: "a", title: "Video"), open: false)
        XCTAssertNil(songs.song, "a video ends the song")
        songs.play(store.songs[0], in: store.songs)
        XCTAssertNil(videos.video, "a song ends the video")
        XCTAssertTrue(videos.page.hasFailed, "its page is emptied, and opened again for the next video")
        songs.close()
        videos.close()
    }
}
