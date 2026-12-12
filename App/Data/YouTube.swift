import Foundation

/// Asks YouTube for lists directly, the same way its mobile site does, but without the site.
enum YouTube {
    enum Problem: LocalizedError {
        case refused(Int), unreadable, signedOut, notDone
        var errorDescription: String? {
            switch self {
            case .refused(let code): "YouTube didn't answer properly (\(code))."
            case .signedOut: "YouTube wants you to sign in again. Open You, then your account, sign out, and sign in."
            case .notDone: "YouTube didn't save this change."
            case .unreadable: "YouTube changed this list, and the app can't read it yet. It needs an update."
            }
        }
    }

    static let browser = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 "
        + "(KHTML, like Gecko) Version/26.0 Mobile/15E148 Safari/604.1"

    /// The player's web page knows today's site version and this phone's anonymous visitor name.
    /// The visitor name is what makes Home show recommendations without an account.
    static var siteVersion: String {
        get { UserDefaults.standard.string(forKey: "siteVersion") ?? "2.20261222.00.00" }
        set { UserDefaults.standard.set(newValue, forKey: "siteVersion") }
    }
    static var visitor: String? {
        get { UserDefaults.standard.string(forKey: "visitor") }
        set { UserDefaults.standard.set(newValue, forKey: "visitor") }
    }

