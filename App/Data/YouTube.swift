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

