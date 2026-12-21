import SwiftUI
import WidgetKit

@main struct QuietTubeWidgets: WidgetBundle {
    var body: some Widget { ContinueWidget() }
}

/// The last thing you played. One tap opens the app and goes on.
struct ContinueWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "continue", provider: Source()) { ContinueView(latest: $0.latest).widgetURL(Latest.link) }
            .configurationDisplayName("Continue listening")
            .description("Goes on with your last video or song.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular])
            .contentMarginsDisabled()
    }
}

