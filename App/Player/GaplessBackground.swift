import ObjectiveC
import UIKit

/// WebKit pauses video when it hears that the app went to the background. This stops those two
/// messages, so the sound never breaks. It relies on WebKit internals, which is fine for a private
/// app. If Apple renames them, nothing breaks: background.js restarts the sound instead, with a
/// short gap.
enum GaplessBackground {
    static func install() {
        guard let page = NSClassFromString("WKContentView") else { return }
        silence("_applicationDidEnterBackground", in: page, argumentCount: 0)
        silence("_applicationDidEnterBackground:", in: page, argumentCount: 1)
    }

