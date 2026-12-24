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
    func use(_ name: String) {
        guard let gains = Self.presets.first(where: { $0.name == name })?.gains else { return }
        self.gains = gains
        isOn = true
    }
    func set(_ band: Int, to gain: Float) {
        guard gains.indices.contains(band) else { return }
        let new = (min(Self.limit, max(-Self.limit, gain)) * 2).rounded() / 2
        if gains[band] != new { gains[band] = new }
        if !isOn { isOn = true }
    }
}

/// The way of the sound: song → speed → equalizer → limiter → speaker.
final class SoundChain {
    let engine = AVAudioEngine()
    let song = AVAudioPlayerNode()
    let speed = AVAudioUnitTimePitch()
    let equalizer = AVAudioUnitEQ(numberOfBands: Equalizer.bands.count)
    /// Raised bands could get louder than a phone can play, which crackles. This holds them back.
    private let limiter = AVAudioUnitEffect(audioComponentDescription: AudioComponentDescription(
        componentType: kAudioUnitType_Effect, componentSubType: kAudioUnitSubType_PeakLimiter,
        componentManufacturer: kAudioUnitManufacturer_Apple, componentFlags: 0, componentFlagsMask: 0))
    private var format: AVAudioFormat?

    init() {
        for node in [song, speed, equalizer, limiter] { engine.attach(node) }
        for (band, frequency) in zip(equalizer.bands, Equalizer.bands) {
            band.filterType = .parametric
            band.frequency = frequency
            band.bandwidth = 1
            band.bypass = false
        }
    }

    /// Songs come with different sample rates and channels, and the parts have to agree on them.
    func fit(_ new: AVAudioFormat) {
        guard new != format else { return }
        engine.stop()
        engine.connect(song, to: speed, format: new)
        engine.connect(speed, to: equalizer, format: new)
        engine.connect(equalizer, to: limiter, format: new)
        engine.connect(limiter, to: engine.mainMixerNode, format: new)
        format = new
    }

    func use(gains: [Float], isOn: Bool) {
        for (band, gain) in zip(equalizer.bands, gains) { band.gain = gain }
        equalizer.globalGain = -max(0, gains.max() ?? 0) / 2
        equalizer.bypass = !isOn
    }
}
