import AppIntents
import SwiftUI
import WidgetKit

/// Looks and works like a music player from the 2000s: a small screen and a click wheel.
/// White in light mode, black in dark mode.
struct ClassicWidget: Widget {
    private static var sizes: [WidgetFamily] {
        var sizes: [WidgetFamily] = [.systemSmall, .systemMedium, .systemLarge]
        if #available(iOS 27.0, *) { sizes.append(.systemExtraLargePortrait) }
        return sizes
    }
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "classic", provider: Source()) { ClassicView(latest: $0.latest, date: $0.date).widgetURL(Latest.link) }
            .configurationDisplayName("Classic player")
            .description("An old-school music player with a click wheel.")
            .supportedFamilies(Self.sizes)
            .contentMarginsDisabled()
    }
}

