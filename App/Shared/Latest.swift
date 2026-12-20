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

    static let link = URL(string: "quiettube2://continue")!
    private static let place: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: "latest", kSecAttrAccount: "latest"]

