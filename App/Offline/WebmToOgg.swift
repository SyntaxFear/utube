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

    enum Level { case top, segment, tracks, trackEntry, cluster, blockGroup }

    struct Parser {
        let bytes: [UInt8]
        var pos = 0
        var opusHead: [UInt8]?
        var track = 1
        var packets: [[UInt8]] = []

        mutating func read() {
            walk(.top, bytes.count)
        }

        mutating func readId() -> UInt32? {
            guard pos < bytes.count else { return nil }
            let len = bytes[pos].leadingZeroBitCount + 1
            guard len <= 4, pos + len <= bytes.count else { return nil }
            var value: UInt32 = 0
            for i in 0..<len { value = (value << 8) | UInt32(bytes[pos + i]) }
            pos += len
            return value
        }

        mutating func readSize() -> Int? {
            guard pos < bytes.count else { return nil }
            let first = bytes[pos]
            let len = first.leadingZeroBitCount + 1
            guard len <= 8, pos + len <= bytes.count else { return nil }
            var value: UInt64 = UInt64(first & (0xFF >> len))
            for i in 1..<len { value = (value << 8) | UInt64(bytes[pos + i]) }
            pos += len
            if value == (UInt64(1) << (7 * len)) - 1 { return -1 }
            guard value <= UInt64(Int.max) else { return nil }
            return Int(value)
        }

        func vint(_ at: Int) -> (len: Int, value: Int)? {
            guard at < bytes.count else { return nil }
            let first = bytes[at]
            let len = first.leadingZeroBitCount + 1
            guard len <= 8, at + len <= bytes.count else { return nil }
            var value = Int(first & (0xFF >> len))
            for i in 1..<len { value = (value << 8) | Int(bytes[at + i]) }
            return (len, value)
        }

        mutating func walk(_ level: Level, _ end: Int) {
            while pos < end {
                let start = pos
                guard let id = readId(), let size = readSize() else { pos = end; return }
                let contentEnd = size < 0 ? end : min(end, pos + size)
                if level != .segment && level != .top && topIDs.contains(id) { pos = start; return }
                switch id {
                case idSegment: walk(.segment, contentEnd); if size >= 0 { pos = contentEnd }; continue
                case idTracks: walk(.tracks, contentEnd); if size >= 0 { pos = contentEnd }; continue
                case idTrackEntry: walk(.trackEntry, contentEnd); if size >= 0 { pos = contentEnd }; continue
                case idCluster: walk(.cluster, contentEnd); if size >= 0 { pos = contentEnd }; continue
                case idBlockGroup: walk(.blockGroup, contentEnd); if size >= 0 { pos = contentEnd }; continue
                case idTrackNumber: if level == .trackEntry, contentEnd > pos { track = bytes[pos..<contentEnd].reduce(0) { ($0 << 8) | Int($1) } }
                case idCodecPrivate:
                    if level == .trackEntry, contentEnd - pos >= 19, Array(bytes[pos..<pos+8]) == Array("OpusHead".utf8) {
                        opusHead = Array(bytes[pos..<contentEnd])
                    }
                case idSimpleBlock: if level == .cluster { block(pos, contentEnd) }
                case idBlock: if level == .blockGroup { block(pos, contentEnd) }
                default: break
                }
                pos = contentEnd
            }
        }

        mutating func block(_ start: Int, _ end: Int) {
            var p = start
            guard let tn = vint(p) else { return }
            p += tn.len
            guard p + 3 <= end else { return }
            let flags = bytes[p + 2]
            p += 3
            guard tn.value == track else { return }
            let lacing = (flags >> 1) & 3
            if lacing == 0 { packets.append(Array(bytes[p..<end])); return }
            guard p < end else { return }
            let count = Int(bytes[p]) + 1
            p += 1
            var sizes: [Int] = []
            if lacing == 1 {
                for _ in 0..<(count - 1) {
                    var size = 0
                    while p < end { let b = Int(bytes[p]); p += 1; size += b; if b != 255 { break } }
                    sizes.append(size)
                }
            } else if lacing == 2 {
                let each = (end - p) / count
                for _ in 0..<(count - 1) { sizes.append(each) }
            } else {
                var total = 0
                for _ in 0..<(count - 1) {
                    guard let v = vint(p) else { return }
                    p += v.len
                    total += v.value
                    sizes.append(total)
                }
            }
            var cursor = p
            for (i, s) in sizes.enumerated() {
                let length = lacing == 3 ? (i == 0 ? s : s - sizes[i - 1]) : s
                guard length >= 0, cursor + length <= end else { return }
                packets.append(Array(bytes[cursor..<(cursor + length)]))
                cursor += length
            }
            if cursor < end { packets.append(Array(bytes[cursor..<end])) }
        }
    }

    static func samples(in packet: [UInt8]) -> Int {
        guard let toc = packet.first else { return 0 }
        let config = Int(toc >> 3)
        let unit: Int
        switch config {
        case 0...11: unit = [10, 20, 40, 60][config % 4] * 48
        case 12...15: unit = (config % 2 == 0 ? 10 : 20) * 48
        default: unit = Int([2.5, 5, 10, 20][config % 4] * 48)
        }
        let code = toc & 3
        let count: Int
        switch code {
        case 0: count = 1
        case 1, 2: count = 2
        default: count = packet.count > 1 ? Int(packet[1] & 0x3F) : 1
        }
        return unit * count
    }

    private static let crcTable: [UInt32] = (0..<256).map { i in
        var r = UInt32(i) << 24
        for _ in 0..<8 { r = (r & 0x8000_0000) != 0 ? (r << 1) ^ 0x04C1_1DB7 : r << 1 }
        return r
    }
    private static func crc32(_ bytes: [UInt8]) -> UInt32 {
        var crc: UInt32 = 0
        for b in bytes { crc = (crc << 8) ^ crcTable[Int(((crc >> 24) ^ UInt32(b)) & 0xFF)] }
        return crc
    }
    private static func le32(_ n: UInt32) -> [UInt8] { [UInt8(n & 0xFF), UInt8((n >> 8) & 0xFF), UInt8((n >> 16) & 0xFF), UInt8((n >> 24) & 0xFF)] }
    private static func le64(_ n: Int64) -> [UInt8] { (0..<8).map { UInt8((UInt64(bitPattern: n) >> (8 * UInt64($0))) & 0xFF) } }

    static func convert(_ webm: Data, title: String = "", artist: String = "") throws -> (data: Data, seconds: Double) {
        var parser = Parser(bytes: [UInt8](webm))
        parser.read()
        guard let head = parser.opusHead, head.count >= 19 else { throw Failure(message: "This sound isn't in a format the app can play.") }
        guard !parser.packets.isEmpty else { throw Failure(message: "The sound was empty.") }
        let preSkip = Int(head[10]) | (Int(head[11]) << 8)
        var out: [UInt8] = []
        var segments: [UInt8] = []
        var body: [UInt8] = []
        var granule: Int64 = 0
        var sequence: UInt32 = 0
        let serial = UInt32.random(in: 1...UInt32.max)

        func flush(_ header: UInt8) {
            guard !segments.isEmpty || header == 0x02 else { return }
            var page = Array("OggS".utf8)
            page += [0, header]
            page += le64(granule)
            page += le32(serial)
            page += le32(sequence)
            page += [0, 0, 0, 0]
            page.append(UInt8(segments.count))
            page += segments
            page += body
            let crc = crc32(page)
            page[22] = UInt8(crc & 0xFF); page[23] = UInt8((crc >> 8) & 0xFF)
            page[24] = UInt8((crc >> 16) & 0xFF); page[25] = UInt8((crc >> 24) & 0xFF)
            out += page
            segments = []; body = []; sequence += 1
        }
        func queue(_ data: [UInt8]) {
            var left = data.count
            var segs: [UInt8] = []
            while left >= 255 { segs.append(255); left -= 255 }
            segs.append(UInt8(left))
            if segments.count + segs.count > 255 || body.count + data.count > 65000 { flush(0) }
            segments += segs; body += data
        }

        // OpusHead page
        queue(head)
        flush(0x02)
        // OpusTags page
        var tags = Array("OpusTags".utf8)
        func addString(_ s: String) { let b = Array(s.utf8); tags += le32(UInt32(b.count)); tags += b }
        addString("QuietTube")
        let comments = [("TITLE", title), ("ARTIST", artist)].filter { !$0.1.isEmpty }.map { "\($0.0)=\($0.1)" }
        tags += le32(UInt32(comments.count))
        for c in comments { addString(c) }
        queue(tags)
        flush(0)

        var total = 0
        for (i, packet) in parser.packets.enumerated() {
            let s = samples(in: packet)
            queue(packet)
            total += s > 0 ? s : 960
            granule = Int64(total)
            if i == parser.packets.count - 1 { flush(0x04) }
        }
        let seconds = max(0, Double(total - preSkip) / 48000)
        return (Data(out), seconds)
    }
}
