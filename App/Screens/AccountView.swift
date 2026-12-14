import SwiftUI
import WebKit

/// Google's own sign-in page, or who is signed in.
struct AccountView: View {
    @Environment(Account.self) private var account
    @Environment(\.dismiss) private var dismiss
    @State private var host = "accounts.google.com"
    @State private var state = SignInPage.State.loading
    /// Another number is a fresh page.
    @State private var attempt = 0
    @State private var asksToSignOut = false
    /// Decided when it opens, so the page doesn't change under your fingers while signing in finishes.
    @State private var wasSignedIn: Bool?

