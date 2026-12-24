import Foundation

/// Notes how fast things go on the real phone: numbers only, never what was played. Kept on the phone
/// (Library/Caches/timings.txt), so a slow start can be looked up later. See Tests/phone-timings.sh.
@MainActor
enum Timings {
    private static let opened = Date()
    private static let file = URL.cachesDirectory.appending(path: "timings.txt")
    private static var lines: [String] = {
        let old = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        return old.split(separator: "\n").suffix(400).map(String.init)
    }()

    static func start() { _ = opened }
    static var sinceOpening: Int { milliseconds(since: opened) }
    static func milliseconds(since date: Date) -> Int { Int(Date().timeIntervalSince(date) * 1000) }

    static func note(_ what: String) {
        lines.append("\(Date().formatted(.iso8601)) \(what)")
        try? lines.joined(separator: "\n").write(to: file, atomically: true, encoding: .utf8)
    }
}
