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
