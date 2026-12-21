import Foundation

/// Puts YouTube's Opus sound from its WebM file into an Ogg file, without changing a single sound packet.
/// iOS can play Ogg Opus, but not WebM. Nothing is decoded or re-encoded, so the sound stays exactly as YouTube sent it.
enum WebmToOgg {
    struct Failure: LocalizedError {
        var message: String
        var errorDescription: String? { message }
    }
    private static let idSegment: UInt32 = 0x18538067
    private static let idTracks: UInt32 = 0x1654AE6B
    private static let idTrackEntry: UInt32 = 0xAE
    private static let idTrackNumber: UInt32 = 0xD7
    private static let idCodecPrivate: UInt32 = 0x63A2
    private static let idCluster: UInt32 = 0x1F43B675
    private static let idSimpleBlock: UInt32 = 0xA3
    private static let idBlockGroup: UInt32 = 0xA0
    private static let idBlock: UInt32 = 0xA1
    private static let topIDs: Set<UInt32> = [0x18538067, 0x1F43B675, 0x1654AE6B, 0x1549A966, 0x114D9B74, 0x1C53BB6B, 0x1254C367, 0x1941A469, 0x1043A770]

