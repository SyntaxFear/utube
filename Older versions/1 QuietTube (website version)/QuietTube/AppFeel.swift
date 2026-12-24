import CryptoKit
import UIKit
import WebKit

/// Same look as the launch screen, kept until YouTube has something to show. No white flash.
final class LaunchCover: UIView {
    func cover(_ parent: UIView) {
        frame = parent.bounds
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
        backgroundColor = UIColor(named: "LaunchBackground")
        let logo = UIImageView(image: UIImage(named: "LaunchLogo"))
        logo.translatesAutoresizingMaskIntoConstraints = false
        addSubview(logo)
        NSLayoutConstraint.activate([
            logo.centerXAnchor.constraint(equalTo: centerXAnchor),
            logo.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        parent.addSubview(self)
        // Never stay in the way if YouTube changes its page.
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in self?.lift() }
    }

    func lift() {
        guard superview != nil else { return }
        UIView.animate(withDuration: 0.2) { self.alpha = 0 } completion: { _ in self.removeFromSuperview() }
    }
}

/// WebKit limits page animations to 60 frames a second. This lets them use the 120 Hz screen.
/// It uses a hidden WebKit switch; if Apple removes it, pages simply stay at 60.
@MainActor
enum SmoothPages {
    static func enable(on preferences: WKPreferences) {
        let list = NSSelectorFromString("_features")
        let set = NSSelectorFromString("_setEnabled:forFeature:")
        guard WKPreferences.responds(to: list), preferences.responds(to: set),
              let features = (WKPreferences.self as AnyObject).perform(list)?.takeUnretainedValue() as? [NSObject],
              let limit = features.first(where: { $0.value(forKey: "key") as? String == "PreferPageRenderingUpdatesNear60FPSEnabled" })
        else { return }
        typealias SetEnabled = @convention(c) (NSObject, Selector, Bool, NSObject) -> Void
        unsafeBitCast(preferences.method(for: set), to: SetEnabled.self)(preferences, set, false, limit)
    }
}

/// Prepared ad rules are kept between launches, so only a changed file is prepared again.
@MainActor
enum AdRules {
    static func load(_ rules: String) async throws -> WKContentRuleList? {
        guard let store = WKContentRuleListStore.default() else { return nil }
        let name = "ads-" + SHA256.hash(data: Data(rules.utf8)).prefix(6).map { String(format: "%02x", $0) }.joined()
        if let ready = try? await store.contentRuleList(forIdentifier: name) { return ready }
        for old in await store.availableIdentifiers() ?? [] { try? await store.removeContentRuleList(forIdentifier: old) }
        return try await store.compileContentRuleList(forIdentifier: name, encodedContentRuleList: rules)
    }
}
