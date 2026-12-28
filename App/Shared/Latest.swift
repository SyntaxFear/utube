import Foundation
import Security

/// What played last, for the Home Screen widget. The widget is a program of its own; the two share
/// this little note through the phone's keychain, which needs nothing extra in the Apple account.
struct Latest: Codable, Equatable {
    enum Kind: String, Codable { case video, song }
    var kind: Kind
    var title: String
    var subtitle = ""
    /// A small JPEG.
    var picture: Data?
    /// Missing in notes from before the widget had buttons.
    var isPlaying: Bool?
    /// Titles of what comes next, for the biggest widget.
    var next: [String]?
    /// Where it was at `noted`, so the widget can move its bar by itself.
    var position: Double?
    var length: Double?
    var speed: Double?
    var noted: Date?
    /// The sleep timer runs.
    var sleeps: Bool?
    /// A live video has no end, so its length is never known.
    var isLive: Bool?

    /// iOS can close the app without a word, and then nobody tells the widget that the music stopped. So "playing" runs
    /// out: a little after the end, or soon when it never really started.
    var runsOut: Date? {
        guard isPlaying == true, let noted else { return nil }
        guard let length, length > 1 else { return noted.addingTimeInterval(isLive == true ? 4 * 3600 : 45) }
        return noted.addingTimeInterval(max(0, length - (position ?? 0)) / max(0.25, speed ?? 1) + 20)
    }
    func plays(at date: Date) -> Bool {
        guard isPlaying == true else { return false }
        guard let noted, let runsOut else { return true }
        return date < runsOut && date > noted.addingTimeInterval(-60) // Before it: the phone's clock was set back.
    }

    /// Asked to play, but not heard yet.
    func starts(at date: Date) -> Bool { plays(at: date) && isLive != true && noted != nil && (length ?? 0) <= 1 }

    func position(at date: Date) -> Double {
        let start = position ?? 0
        guard isPlaying == true, let noted else { return start }
        return min(max(0, start + date.timeIntervalSince(noted) * (speed ?? 1)), length ?? .infinity)
    }

    static let link = URL(string: "quiettube2://continue")!
    private static let place: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: "latest", kSecAttrAccount: "latest"]

    static func load() -> Latest? {
        var found: CFTypeRef?
        let question = place.merging([kSecReturnData: true]) { $1 }
        guard SecItemCopyMatching(question as CFDictionary, &found) == errSecSuccess, let data = found as? Data else { return nil }
        return try? JSONDecoder().decode(Latest.self, from: data)
    }

    static func forget() { SecItemDelete(place as CFDictionary) }

    @discardableResult
    func save() -> Bool {
        guard let data = try? JSONEncoder().encode(self) else { return false }
        // Readable while the phone is locked too, so the widget never goes blank.
        let content: [CFString: Any] = [kSecValueData: data, kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlock]
        let status = SecItemUpdate(Self.place as CFDictionary, content as CFDictionary)
        if status == errSecItemNotFound { return SecItemAdd(Self.place.merging(content) { $1 } as CFDictionary, nil) == errSecSuccess }
        return status == errSecSuccess
    }
}
