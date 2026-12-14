import AVFoundation
import Observation

/// How your own music should sound. Kept on the phone and used for every song.
@MainActor @Observable
final class Equalizer {
    nonisolated static let bands: [Float] = [32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
    nonisolated static let limit: Float = 12
    static let presets: [(name: String, gains: [Float])] = [
        ("Flat", [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]),
        ("Bass boost", [7, 6, 4, 2, 0, 0, 0, 0, 0, 0]),
        ("Less bass", [-8, -6, -4, -2, 0, 0, 0, 0, 0, 0]),
        ("Treble boost", [0, 0, 0, 0, 0, 1, 2, 4, 6, 7]),
        ("Voice", [-6, -4, -2, 1, 3, 4, 4, 2, 0, -2]),
        ("Rock", [5, 4, 2, 0, -1, 0, 2, 3, 4, 4]),
        ("Pop", [-1, 0, 2, 3, 4, 3, 1, 0, -1, -1]),
        ("Electronic", [6, 5, 1, 0, -2, 1, 0, 2, 5, 6]),
        ("Classical", [4, 3, 2, 1, -1, -1, 0, 2, 3, 4]),
        ("Quiet listening", [6, 4, 0, 0, -1, 0, 1, 1, 3, 5]),
    ]

    var isOn: Bool { didSet { store.set(isOn, forKey: "equalizerOn"); changed() } }
    private(set) var gains: [Float] { didSet { store.set(gains.map(Double.init), forKey: "equalizerGains"); changed() } }
    @ObservationIgnored var changed: () -> Void = {}
    @ObservationIgnored private let store: UserDefaults

    init(store: UserDefaults = .standard) {
        self.store = store
        isOn = store.bool(forKey: "equalizerOn")
        let saved = (store.array(forKey: "equalizerGains") as? [Double])?.map(Float.init) ?? []
        gains = saved.count == Self.bands.count ? saved : Self.presets[0].gains
    }

    /// Nil when you moved the sliders yourself.
    var preset: String? { Self.presets.first { $0.gains == gains }?.name }
