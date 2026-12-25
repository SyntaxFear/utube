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

    private var signIn: some View {
        SignInPage(host: $host, state: $state) { dismiss() }.id(attempt).ignoresSafeArea(edges: .bottom)
            .overlay {
                switch state {
                case .shown: EmptyView()
                case .loading: ProgressView().controlSize(.large)
                case .failed(let problem):
                    ScrollView {
                        ScreenNote(title: "Couldn't sign in", icon: "exclamationmark.triangle", text: problem, share: 0.9) {
                            Button("Try again") { state = .loading; attempt += 1 }.buttonStyle(.borderedProminent).tint(.red)
                        }
                    }
                    .background(Color(.systemBackground))
                }
            }
    }

    private var signedIn: some View {
        ScrollView {
            ScreenNote(title: "You're signed in", icon: "person.crop.circle.fill.badge.checkmark",
                       text: "Home shows what YouTube recommends to you. Videos you play here also count in your YouTube history.", share: 0.9) {
                Button("Sign out", role: .destructive) { asksToSignOut = true }
                    .buttonStyle(.bordered)
                    .confirmationDialog("Sign out of YouTube in this app?", isPresented: $asksToSignOut, titleVisibility: .visible) {
                        Button("Sign out", role: .destructive) { Task { await account.signOut(); dismiss() } }
                    }
            }
        }
    }
}

private struct SignInPage: UIViewRepresentable {
    enum State: Equatable { case loading, shown, failed(String) }
    @Binding var host: String
    @Binding var state: State
    let done: () -> Void
    @Environment(Account.self) private var account

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        // The same browser the player uses, because the sign-in belongs to it.
        config.applicationNameForUserAgent = PlayerPage.browserName
        config.mediaTypesRequiringUserActionForPlayback = .all
        let view = WKWebView(frame: .zero, configuration: config)
        view.navigationDelegate = context.coordinator
        var address = URLComponents(string: "https://accounts.google.com/ServiceLogin")!
        address.queryItems = [.init(name: "service", value: "youtube"), .init(name: "continue", value: "https://m.youtube.com/signin?action_handle_signin=true&app=m&next=%2F")]
        view.load(URLRequest(url: address.url!))
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }

    @MainActor final class Coordinator: NSObject, WKNavigationDelegate {
        let page: SignInPage
        init(_ page: SignInPage) { self.page = page }

        func webView(_ view: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
            guard action.targetFrame?.isMainFrame != false, let url = action.request.url else { return .allow }
            return Account.isSignInPage(url) ? .allow : .cancel
        }

        func webView(_ view: WKWebView, didCommit navigation: WKNavigation!) {
            guard let host = view.url?.host() else { return }
            page.host = host
            guard ["m.youtube.com", "www.youtube.com"].contains(host) else { return page.state = .shown }
            // Back on YouTube: signed in, and the site itself isn't needed.
            view.stopLoading()
            page.state = .loading
            Task {
                await page.account.check()
                Timings.note("signed in: \(page.account.isSignedIn)")
                if page.account.isSignedIn { page.done() } else { page.state = .failed("Google didn't finish signing you in.") }
            }
        }

        func webView(_ view: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            // Stopped on purpose, or a link that doesn't open here.
            guard let error = error as? URLError, error.code != .cancelled else { return }
            page.state = .failed(plainWords(error))
        }
    }
}
