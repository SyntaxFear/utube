import AVFoundation
import XCTest
@testable import QuietTube2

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

