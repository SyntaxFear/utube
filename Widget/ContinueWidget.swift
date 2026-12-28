import AppIntents
import SwiftUI
import WidgetKit

@main struct UTubeWidgets: WidgetBundle {
    var body: some Widget {
        ContinueWidget()
        ClassicWidget()
    }
}

/// What plays now, with its buttons. A tap beside them opens the app and goes on.
struct ContinueWidget: Widget {
    private static var sizes: [WidgetFamily] {
        var sizes: [WidgetFamily] = [.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryCircular]
        if #available(iOS 27.0, *) { sizes.append(.systemExtraLargePortrait) }
        return sizes
    }
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "continue", provider: Source()) { ContinueView(latest: $0.latest, date: $0.date).widgetURL(Latest.link) }
            .configurationDisplayName("Music controls")
            .description("Previous, play or pause, and next, for YouTube and Offline.")
            .supportedFamilies(Self.sizes)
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
    /// The app says when something new plays. In between only the bar moves, in steps: a bar that iOS moves
    /// by itself (`timerInterval`) kept the Home Screen from drawing what a button changed.
    func getTimeline(in context: Context, completion: @escaping (Timeline<Moment>) -> Void) {
        let now = Date()
        var dates = [now]
        // Not readable, for example before the phone is unlocked for the first time: looks again later.
        guard let latest = Latest.load() else { return completion(Timeline(entries: [Moment(date: now, latest: nil)], policy: .after(now.addingTimeInterval(900)))) }
        let plays = latest.plays(at: now)
        if plays, let length = latest.length, length > 1 {
            let left = (length - latest.position(at: now)) / max(0.25, latest.speed ?? 1)
            let step = max(5, left / 40)
            dates += stride(from: step, through: max(step, left), by: step).map { now.addingTimeInterval($0) }
        }
        // Heard nothing new from the app by then: it shows Play again.
        let end = plays ? latest.runsOut : nil
        if let end { dates = dates.filter { $0 < end } + [end] }
        completion(Timeline(entries: dates.map { Moment(date: $0, latest: latest) }, policy: end.map { .after($0) } ?? .never))
    }
}

struct ContinueView: View {
    @Environment(\.widgetFamily) private var family
    let latest: Latest?
    let date: Date
    private var title: String { latest?.title ?? "Nothing played yet" }
    private var subtitle: String? { latest?.starts(at: date) == true ? "Starting…" : latest?.subtitle }

    var body: some View {
        switch family {
        case .accessoryCircular:
            Image(systemName: "play.fill").font(.title2).frame(maxWidth: .infinity, maxHeight: .infinity)
                .containerBackground(for: .widget) { AccessoryWidgetBackground() }.accessibilityLabel("Continue: \(title)")
        case .accessoryRectangular:
            HStack(spacing: 8) {
                Image(systemName: "play.circle.fill").font(.title2)
                VStack(alignment: .leading) {
                    Text(title).font(.headline).lineLimit(2)
                    if let text = latest?.subtitle, !text.isEmpty { Text(text).font(.caption).lineLimit(1) }
                }
                Spacer(minLength: 0)
            }
            .containerBackground(.clear, for: .widget)
        case .systemMedium:
            HStack(spacing: 16) {
                picture.frame(width: 122, height: 122).clipShape(.rect(cornerRadius: 16))
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.headline).lineLimit(2)
                    if let text = subtitle, !text.isEmpty { Text(text).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
                    Spacer(minLength: 4)
                    bar
                    HStack(spacing: 0) {
                        button(BackButton(), "gobackward.15", "Back 15 seconds", size: 36)
                        Spacer(minLength: 0)
                        button(PreviousButton(), "backward.fill", "Previous", size: 36)
                        Spacer(minLength: 0)
                        playPause(size: 44)
                        Spacer(minLength: 0)
                        button(NextButton(), "forward.fill", "Next", size: 36)
                        Spacer(minLength: 0)
                        button(AheadButton(), "goforward.15", "Ahead 15 seconds", size: 36)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(18)
            .containerBackground(Color(.systemBackground), for: .widget)
        case .systemLarge:
            VStack(alignment: .leading, spacing: 12) {
                picture.frame(maxWidth: .infinity, maxHeight: .infinity).clipShape(.rect(cornerRadius: 18))
                names
                bar
                allButtons
                extras
            }
            .padding(18)
            .containerBackground(Color(.systemBackground), for: .widget)
        case .systemExtraLargePortrait:
            VStack(alignment: .leading, spacing: 14) {
                picture.frame(maxWidth: .infinity, maxHeight: .infinity).clipShape(.rect(cornerRadius: 18))
                names
                bar
                allButtons
                extras
                Divider()
                upNext
            }
            .padding(18)
            .containerBackground(Color(.systemBackground), for: .widget)
        default:
            VStack(alignment: .leading, spacing: 6) {
                Spacer(minLength: 0)
                Text(title).font(.subheadline.weight(.semibold)).lineLimit(2).shadow(radius: 3)
                HStack(spacing: 0) {
                    button(PreviousButton(), "backward.fill", "Previous", size: 40)
                    Spacer(minLength: 0)
                    playPause(size: 44)
                    Spacer(minLength: 0)
                    button(NextButton(), "forward.fill", "Next", size: 40)
                }
            }
            .foregroundStyle(.white)
            .padding(12)
            .containerBackground(for: .widget) {
                ZStack { picture; LinearGradient(colors: [.black.opacity(0.1), .black.opacity(0.85)], startPoint: .top, endPoint: .bottom) }
            }
        }
    }

    /// Always as high as four songs. The picture takes the room that is free, so with a list that gets shorter
    /// the buttons would move down, away from the finger that presses Next again.
    private var upNext: some View {
        let next = Array((latest?.next ?? []).prefix(4))
        return VStack(alignment: .leading, spacing: 9) {
            Text("Up next").font(.caption.weight(.semibold)).foregroundStyle(.red)
            ForEach(0..<4, id: \.self) { row in
                if row < next.count {
                    Button(intent: JumpButton(name: next[row])) { line(next[row]).contentShape(.rect) }.buttonStyle(SoftPressStyle())
                } else {
                    line(row == 0 && latest?.next != nil ? "Nothing after this" : " ").foregroundStyle(.secondary).accessibilityHidden(row > 0)
                }
            }
        }
    }
    private func line(_ text: String) -> some View {
        Text(text).font(.subheadline).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
    }

    private var names: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.title3.weight(.semibold)).lineLimit(2)
            if let text = subtitle, !text.isEmpty { Text(text).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
        }
    }
    private var allButtons: some View {
        HStack(spacing: 0) {
            button(BackButton(), "gobackward.15", "Back 15 seconds", size: 48)
            Spacer(minLength: 0)
            button(PreviousButton(), "backward.fill", "Previous", size: 48)
            Spacer(minLength: 0)
            playPause(size: 60)
            Spacer(minLength: 0)
            button(NextButton(), "forward.fill", "Next", size: 48)
            Spacer(minLength: 0)
            button(AheadButton(), "goforward.15", "Ahead 15 seconds", size: 48)
        }
    }

    @ViewBuilder private var bar: some View {
        if let latest, let length = latest.length, length > 1 {
            ProgressView(value: min(latest.position(at: date), length), total: length).progressViewStyle(.linear).tint(.red).accessibilityHidden(true)
        }
    }
    private var extras: some View {
        HStack(spacing: 10) {
            Button(intent: SleepButton()) {
                pill(latest?.sleeps == true ? "Sleep on" : "Sleep 30 min", latest?.sleeps == true ? "moon.fill" : "moon", isOn: latest?.sleeps == true)
            }
            .buttonStyle(SoftPressStyle())
            Button(intent: SpeedButton()) {
                pill("Speed \((latest?.speed ?? 1).formatted())×", "gauge.with.dots.needle.67percent", isOn: (latest?.speed ?? 1) != 1)
            }
            .buttonStyle(SoftPressStyle())
        }
    }
    private func pill(_ text: String, _ icon: String, isOn: Bool) -> some View {
        Label(text, systemImage: icon).font(.footnote.weight(.semibold)).lineLimit(1).frame(maxWidth: .infinity, minHeight: 34)
            .foregroundStyle(isOn ? Color.white : .primary)
            .background(isOn ? AnyShapeStyle(.red) : AnyShapeStyle(Color(.secondarySystemFill)), in: .capsule)
    }

    private var isPlaying: Bool { latest?.plays(at: date) == true }
    private func playPause(size: CGFloat) -> some View {
        Button(intent: PlayPauseButton(plays: !isPlaying)) { disc(isPlaying ? "pause.fill" : "play.fill", size) }
            .buttonStyle(PressStyle()).accessibilityLabel(isPlaying ? "Pause" : "Play")
    }
    private func disc(_ icon: String, _ size: CGFloat) -> some View {
        Image(systemName: icon).font(.system(size: size * 0.42)).foregroundStyle(.white).frame(width: size, height: size).background(.red, in: .circle)
    }
    private func button(_ intent: some AppIntent, _ icon: String, _ name: String, size: CGFloat) -> some View {
        Button(intent: intent) { Image(systemName: icon).font(.system(size: size * 0.46)).frame(width: size, height: size).contentShape(.rect) }
            .buttonStyle(PressStyle()).accessibilityLabel(name)
    }
    @ViewBuilder private var picture: some View {
        if let data = latest?.picture, let image = UIImage(data: data) {
            Color.clear.overlay { Image(uiImage: image).resizable().scaledToFill() }.clipped()
        } else {
            ZStack { Color.red.opacity(0.85); Image(systemName: "headphones").font(.largeTitle).foregroundStyle(.white) }
        }
    }
}
