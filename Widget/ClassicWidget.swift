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

struct ClassicView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme
    let latest: Latest?
    let date: Date
    private var isBlack: Bool { scheme == .dark }
    private var isPlaying: Bool { latest?.isPlaying == true }

    var body: some View {
        GeometryReader { space in
            let (width, height) = (space.size.width, space.size.height)
            switch family {
            case .systemSmall:
                // Too small for both: the wheel, with the title above it.
                VStack(spacing: 6) {
                    screen(isTiny: true).frame(height: 34)
                    wheel(min(width - 24, height - 34 - 6 - 22))
                }
                .padding(.vertical, 11).padding(.horizontal, 12).frame(width: width, height: height)
            case .systemMedium:
                HStack(spacing: 14) {
                    screen()
                    wheel(height - 28)
                }
                .padding(14)
            default:
                let isTall = height > width * 1.2
                VStack(spacing: isTall ? 26 : 14) {
                    screen(isTall: isTall).frame(height: isTall ? height * 0.44 : height * 0.40)
                    wheel(isTall ? min(width * 0.68, height * 0.44) : height * 0.60 - 14 - 32)
                }
                .padding(16).frame(width: width, height: height)
            }
        }
        .containerBackground(for: .widget) {
            LinearGradient(colors: isBlack ? [Color(white: 0.20), Color(white: 0.07)] : [.white, Color(white: 0.86)], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }

