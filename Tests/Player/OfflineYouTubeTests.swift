import AVFoundation
import XCTest
@testable import UTube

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

