import AVFoundation
import MediaPlayer
import Observation
import UIKit

/// Plays your own music, without internet and with the phone locked.
@MainActor @Observable
final class SongPlayer {
    enum Repeats: String, CaseIterable { case off, all, one }

    private(set) var song: Song?
    private(set) var isPaused = true
    private(set) var time = 0.0
    var isOpen = false
    var problem: String?
    private(set) var shuffles = false
    var repeats: Repeats { didSet { UserDefaults.standard.set(repeats.rawValue, forKey: "songRepeats") } }
    var speed = 1.0 { didSet { useSpeed(); tellLockScreen() } }
    /// The songs in the order they play, and where in it we are.
    private(set) var order: [Song] = []
    private(set) var place = 0

