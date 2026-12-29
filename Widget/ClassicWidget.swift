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
    private var isPlaying: Bool { latest?.plays(at: date) == true }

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

    // MARK: The screen

    private func screen(isTiny: Bool = false, isTall: Bool = false) -> some View {
        VStack(spacing: 0) {
            if isTiny {
                HStack(spacing: 5) {
                    Image(systemName: isPlaying ? "play.fill" : "pause.fill").font(.system(size: 8))
                    Text(latest?.title ?? "Nothing played yet").font(.custom("Helvetica-Bold", size: 11)).lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 7).frame(maxHeight: .infinity)
            } else {
                HStack {
                    Image(systemName: isPlaying ? "play.fill" : "pause.fill").font(.system(size: 9)).foregroundStyle(.blue)
                    Spacer()
                    Text("Now Playing").font(.custom("Helvetica-Bold", size: 12))
                    Spacer()
                    Image(systemName: "battery.75percent").font(.system(size: 12)).foregroundStyle(.green)
                }
                .padding(.horizontal, 8).frame(height: 21)
                .background(LinearGradient(colors: [.white, Color(white: 0.76)], startPoint: .top, endPoint: .bottom))
                Color(white: 0.6).frame(height: 1)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .center, spacing: 10) {
                        // A square cover, as it was.
                        cover.aspectRatio(1, contentMode: .fit).frame(maxHeight: .infinity)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(latest?.title ?? "Nothing played yet").font(.custom("Helvetica-Bold", size: isTall ? 17 : 13)).lineLimit(isTall ? 4 : 3)
                            if let text = latest?.subtitle, !text.isEmpty {
                                Text(text).font(.custom("Helvetica", size: isTall ? 14 : 11)).foregroundStyle(Color(white: 0.35)).lineLimit(isTall ? 2 : 1)
                            }
                            if isTall, let next = latest?.next?.first {
                                Text("Next: \(next)").font(.custom("Helvetica", size: 12)).foregroundStyle(Color(white: 0.5)).lineLimit(2).padding(.top, 4)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    progress
                }
                .padding(8)
            }
        }
        .foregroundStyle(.black)
        .background(LinearGradient(colors: [.white, Color(red: 0.90, green: 0.93, blue: 0.96)], startPoint: .top, endPoint: .bottom))
        .clipShape(.rect(cornerRadius: 6))
        .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(.black.opacity(0.75), lineWidth: 2) }
    }

    @ViewBuilder private var cover: some View {
        if let data = latest?.picture, let image = UIImage(data: data) {
            Color.clear.overlay { Image(uiImage: image).resizable().scaledToFill() }.clipped().overlay { Rectangle().strokeBorder(.black.opacity(0.25), lineWidth: 0.5) }
        } else {
            ZStack { Color(white: 0.85); Image(systemName: "music.note").font(.title2).foregroundStyle(Color(white: 0.5)) }
        }
    }

    @ViewBuilder private var progress: some View {
        if let latest, let length = latest.length, length > 1 {
            let position = min(latest.position(at: date), length)
            HStack(spacing: 6) {
                Text(Self.clock(position)).frame(width: 40, alignment: .leading)
                ProgressView(value: position, total: length).progressViewStyle(.linear).tint(Color(red: 0.25, green: 0.52, blue: 0.86))
                Text("-" + Self.clock(length - position)).frame(width: 40, alignment: .trailing)
            }
            .font(.custom("Helvetica", size: 10)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
        }
    }
    private static func clock(_ seconds: Double) -> String {
        Duration.seconds(max(0, seconds)).formatted(.time(pattern: seconds >= 3600 ? .hourMinuteSecond : .minuteSecond))
    }

    // MARK: The wheel

    private func wheel(_ size: CGFloat) -> some View {
        let ink = isBlack ? Color(white: 0.92) : Color(white: 0.38)
        let reach = size * 0.355, touch = size * 0.32, icon = size * 0.085
        return ZStack {
            Circle().fill(LinearGradient(colors: isBlack ? [Color(white: 0.30), Color(white: 0.20)] : [Color(white: 0.87), Color(white: 0.79)], startPoint: .top, endPoint: .bottom))
                .overlay { Circle().strokeBorder(.black.opacity(isBlack ? 0.5 : 0.16), lineWidth: 1) }
            part(MenuButton(), "Open UTube", touch) { Text("MENU").font(.custom("Helvetica-Bold", size: max(8, size * 0.075))) }.offset(y: -reach)
            part(PreviousButton(), "Previous", touch) { Image(systemName: "backward.end.alt.fill").font(.system(size: icon)) }.offset(x: -reach)
            part(NextButton(), "Next", touch) { Image(systemName: "forward.end.alt.fill").font(.system(size: icon)) }.offset(x: reach)
            part(PlayPauseButton(plays: !isPlaying), isPlaying ? "Pause" : "Play", touch) { Image(systemName: "playpause.fill").font(.system(size: icon)) }.offset(y: reach)
            // The middle one works too: it is the easiest to hit.
            Button(intent: PlayPauseButton(plays: !isPlaying)) { Color.clear.frame(width: size * 0.36, height: size * 0.36).contentShape(.circle) }
                .buttonStyle(MiddleStyle(isBlack: isBlack)).accessibilityLabel(isPlaying ? "Pause" : "Play")
        }
        .foregroundStyle(ink)
        .frame(width: size, height: size)
    }
    private func part(_ intent: some AppIntent, _ name: String, _ size: CGFloat, @ViewBuilder label: () -> some View) -> some View {
        Button(intent: intent) { label().frame(width: size, height: size).contentShape(.rect) }.buttonStyle(PressStyle(shade: isBlack ? .white : .black)).accessibilityLabel(name)
    }
}

/// The middle of the wheel sinks in.
private struct MiddleStyle: ButtonStyle {
    let isBlack: Bool
    func makeBody(configuration: Configuration) -> some View {
        let (dark, light) = isBlack ? (Color(white: 0.10), Color(white: 0.20)) : (Color(white: 0.84), Color.white)
        configuration.label
            .background {
                Circle().fill(LinearGradient(colors: configuration.isPressed ? [dark, dark] : [dark, light], startPoint: .top, endPoint: .bottom))
                    .overlay { Circle().strokeBorder(.black.opacity(isBlack ? 0.6 : 0.12), lineWidth: 1) }
            }
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
    }
}
