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

    var body: some View {
        NavigationStack {
            Group {
                if wasSignedIn ?? account.isSignedIn { signedIn } else { signIn }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    if wasSignedIn ?? account.isSignedIn { Text("YouTube account").font(.headline) } else {
                        // The real address, so you can see whose page asks for your password.
                        Label(host, systemImage: "lock.fill").labelStyle(.titleAndIcon).font(.footnote).foregroundStyle(.secondary)
                            .accessibilityLabel("Page from \(host)")
                    }
                }
                ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } }
            }
        }
        .onAppear { wasSignedIn = account.isSignedIn }
    }

