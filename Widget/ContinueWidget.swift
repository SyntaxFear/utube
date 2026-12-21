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

struct Moment: TimelineEntry { let date: Date; let latest: Latest? }

struct Source: TimelineProvider {
    private static let example = Latest(kind: .song, title: "Your last song", subtitle: "Tap to go on")
    func placeholder(in context: Context) -> Moment { Moment(date: .now, latest: Self.example) }
    func getSnapshot(in context: Context, completion: @escaping (Moment) -> Void) {
        completion(Moment(date: .now, latest: Latest.load() ?? (context.isPreview ? Self.example : nil)))
    }
    /// The app says when something new plays, so there is nothing to look for in between.
    func getTimeline(in context: Context, completion: @escaping (Timeline<Moment>) -> Void) {
        completion(Timeline(entries: [Moment(date: .now, latest: Latest.load())], policy: .never))
    }
}

