import AVFoundation
import XCTest
@testable import QuietTube2

/// YouTube videos saved for offline listening. Everything is measured in numbers; nothing can be heard.
@MainActor final class OfflineYouTubeTests: XCTestCase {
    private var folder: URL!
    private var support: URL!

    override func setUp() async throws {
        let place = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        (folder, support) = (place.appending(path: "YouTube"), place.appending(path: "Support"))
    }
    override func tearDown() async throws { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }

    /// A tiny WebM file holding a few Opus packets, the same shape as the sound YouTube sends.
    private func webm(seconds: Int = 3) -> Data {
        var bytes: [UInt8] = []
        func id(_ hex: [UInt8], size: [UInt8], body: [UInt8]) { bytes += hex; bytes += size; bytes += body }
        func vint(_ n: Int) -> [UInt8] { n < 127 ? [UInt8(0x80 | n)] : [UInt8((n >> 8) | 0x40), UInt8(n & 0xFF)] }
        let head: [UInt8] = Array("OpusHead".utf8) + [1, 2, 0x38, 0x01, 0x80, 0xBB, 0, 0, 0, 0, 0]
        var entry: [UInt8] = []
        entry += [0xD7, 0x81, 1] // TrackNumber 1
        entry += [0x63, 0xA2] + vint(head.count) + head // CodecPrivate: OpusHead
        var tracks: [UInt8] = []
        tracks += [0xAE] + vint(entry.count) + entry
        var segment: [UInt8] = []
        segment += [0x16, 0x54, 0xAE, 0x6B] + vint(tracks.count) + tracks
        var cluster: [UInt8] = []
        for _ in 0..<(seconds * 50) { // 20 ms each
            let block: [UInt8] = [0x81, 0, 0, 0x80, 0x78, 0xAA, 0x55] // track 1, time 0, no lacing, one 20 ms packet
            cluster += [0xA3] + vint(block.count) + block
        }
        segment += [0x1F, 0x43, 0xB6, 0x75] + vint(cluster.count) + cluster
        bytes += [0x18, 0x53, 0x80, 0x67] + vint(segment.count) + segment
        return Data(bytes)
    }

    func testOpusSoundIsRepackedIntoOggWithoutReEncoding() throws {
        let input = webm(seconds: 2)
        let result = try WebmToOgg.convert(input, title: "Song", artist: "Channel")
        XCTAssertEqual(Array(result.data.prefix(4)), Array("OggS".utf8))
        XCTAssertEqual(result.seconds, 2, accuracy: 0.1)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let out = folder.appending(path: "test.ogg")
        try result.data.write(to: out)
        let file = try AVAudioFile(forReading: out)
        XCTAssertEqual(file.processingFormat.sampleRate, 48000)
        XCTAssertEqual(file.processingFormat.channelCount, 2)
        XCTAssertEqual(Double(file.length) / 48000, 2, accuracy: 0.1)
        // Every sound packet is there unchanged: conversion only changes the wrapping.
        var found = 0
        let bytes = [UInt8](result.data), packet: [UInt8] = [0x78, 0xAA, 0x55]
        for i in 0...(bytes.count - packet.count) where Array(bytes[i..<(i + packet.count)]) == packet { found += 1 }
        XCTAssertEqual(found, 100)
    }

    func testBrokenSoundIsRefused() {
        XCTAssertThrowsError(try WebmToOgg.convert(Data("not a video".utf8)))
    }

    private func waiting(_ seconds: Double = 3, until done: () -> Bool) async {
        let end = Date().addingTimeInterval(seconds)
        while !done() && Date() < end { try? await Task.sleep(for: .milliseconds(30)) }
    }

    func testSavingAndRemovingAVideo() async throws {
        let sound = webm(seconds: 2)
        let store = YouTubeOffline(folder: folder,
            askAudio: { id in YouTube.OfflineAudio(url: URL(string: "https://example.invalid/\(id)")!, size: sound.count, title: "My song", channel: "My channel", seconds: 2, isOpus: true) },
            fetch: { _ in sound })
        store.save(Video(id: "abc", title: "Old title"))
        await waiting { store.isSaved("abc") && !store.isSaving("abc") }
        XCTAssertTrue(store.isSaved("abc"))
        XCTAssertFalse(store.isSaving("abc"))
        XCTAssertNil(store.problem)
        let saved = try XCTUnwrap(store.videos.first)
        XCTAssertEqual(saved.title, "My song")
        XCTAssertEqual(saved.channel, "My channel")
        XCTAssertEqual(saved.seconds, 2, accuracy: 0.1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.file(of: store.songs[0]).path(percentEncoded: false)))
        XCTAssertEqual(store.songs.map(\.title), ["My song"])
        // Kept after a restart.
        let again = YouTubeOffline(folder: folder)
        XCTAssertTrue(again.isSaved("abc"))
        // Saving the same video twice does nothing.
        store.save(Video(id: "abc", title: "Old title"))
        await waiting(0.3) { !store.isSaving("abc") }
        XCTAssertEqual(store.videos.count, 1)
        store.remove("abc")
        XCTAssertFalse(store.isSaved("abc"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.file(of: Song(id: saved.file, title: "")).path(percentEncoded: false)))
        XCTAssertTrue(store.songs.isEmpty)
    }

    func testARefusedLinkIsTriedAgainWithAFreshOne() async throws {
        let sound = webm(seconds: 2)
        var asked = 0
        var fetches = 0
        let store = YouTubeOffline(folder: folder,
            askAudio: { id in asked += 1; return YouTube.OfflineAudio(url: URL(string: "https://example.invalid/\(id)")!, size: sound.count, title: "Song", channel: "C", seconds: 2, isOpus: true) },
            fetch: { _ in fetches += 1; if fetches < 3 { throw YouTubeOffline.Refused() }; return sound })
        store.save(Video(id: "abc", title: ""))
        await waiting { store.isSaved("abc") && !store.isSaving("abc") }
        XCTAssertTrue(store.isSaved("abc"), "saved once a fresh link worked")
        XCTAssertEqual(asked, 3, "a new link was asked for after each refusal")
        XCTAssertNil(store.problem)

        let always = YouTubeOffline(folder: folder.appending(path: "again"),
            askAudio: { id in YouTube.OfflineAudio(url: URL(string: "https://example.invalid/\(id)")!, size: sound.count, title: "Song", channel: "C", seconds: 2, isOpus: true) },
            fetch: { _ in throw YouTubeOffline.Refused() })
        always.save(Video(id: "bad", title: ""))
        await waiting(8) { !always.isSaving("bad") }
        XCTAssertFalse(always.isSaved("bad"))
        XCTAssertNotNil(always.problem, "after all tries, it says so")
    }

    func testAnEmptyDownloadIsNotSavedAsMusic() async {
        let store = YouTubeOffline(folder: folder,
            askAudio: { id in YouTube.OfflineAudio(url: URL(string: "https://example.invalid/\(id)")!, size: 0, title: "Song", channel: "C", seconds: 2, isOpus: true) },
            fetch: { try await YouTubeOffline.download($0) })
        store.save(Video(id: "empty", title: ""))
        await waiting(8) { !store.isSaving("empty") }
        XCTAssertFalse(store.isSaved("empty"), "a zero-byte answer is a refusal, not music")
        XCTAssertNotNil(store.problem)
    }

    func testAVideoThatCantBeSavedSaysSo() async {
        let store = YouTubeOffline(folder: folder, askAudio: { _ in throw YouTube.Problem.notAvailable }, fetch: { _ in Data() })
        store.save(Video(id: "private", title: "Private"))
        await waiting { !store.isSaving("private") }
        XCTAssertEqual(store.problem, YouTube.Problem.notAvailable.errorDescription)
        XCTAssertTrue(store.videos.isEmpty)
    }

    /// A quiet WAV file, so the music player has something real to open without any sound being heard.
    private func wav() throws -> Data {
        let place = support.appending(path: "tone.wav")
        try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!
        let file = try AVAudioFile(forWriting: place, settings: format.settings)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 44100 * 20)!
        buffer.frameLength = buffer.frameCapacity
        for c in 0..<2 { for i in 0..<Int(buffer.frameLength) { buffer.floatChannelData![c][i] = 0.001 * sin(2 * .pi * 64 * Float(i) / 44100) } }
        try file.write(from: buffer)
        file.close()
        return try Data(contentsOf: place)
    }

    func testTheMusicPlayerPlaysSavedYouTubeAndOnlyOneAtATime() async throws {
        let sound = try wav()
        let store = YouTubeOffline(folder: folder,
            askAudio: { id in YouTube.OfflineAudio(url: URL(string: "https://example.invalid/\(id)")!, size: sound.count, title: "Song \(id)", channel: "Channel", seconds: 20, isOpus: false) },
            fetch: { _ in sound })
        store.save(Video(id: "one", title: ""))
        store.save(Video(id: "two", title: ""))
        await waiting { store.videos.count == 2 }
        let songs = SongPlayer(store: SongStore(folder: support.appending(path: "Music"), support: support), equalizer: Equalizer(store: UserDefaults(suiteName: "test-\(UUID())")!))
        let videos = Player(library: Library(folder: support.appending(path: "Library"))) { _ in WatchInfo() }
        videos.takesOver = { songs.close() }
        songs.takesOver = { videos.standAside() }
        let list = store.songs
        XCTAssertEqual(Set(list.map(\.title)), ["Song one", "Song two"])
        songs.play(list[0], in: list, from: store)
        let first = songs.song?.title
        XCTAssertFalse(songs.isPaused)
        songs.next()
        XCTAssertNotEqual(songs.song?.title, first, "saved videos follow each other")
        // A YouTube video ends the saved sound, and a saved sound ends the YouTube video.
        videos.play(Video(id: "live", title: "Live"), open: false)
        XCTAssertNil(songs.song)
        songs.play(list[0], in: list, from: store)
        XCTAssertNil(videos.video)
        songs.close()
        videos.close()
    }
}
