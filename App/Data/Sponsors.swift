import CryptoKit
import Foundation

/// Parts of videos that you may want to skip, such as ads that people read out, as noted by the viewers of the open
/// project SponsorBlock (sponsor.ajay.app, data under CC BY-NC-SA 4.0). It is asked with only the first four letters of a scrambled
/// video name, so it can't tell which video you play.
enum Sponsors {
    /// The words that SponsorBlock uses.
    enum Kind: String, CaseIterable {
        case sponsor, promotion = "selfpromo", reminder = "interaction", intro, ending = "outro", noMusic = "music_offtopic"
        /// In a list of choices.
        var title: String {
            switch self {
            case .sponsor: "Sponsors"
            case .promotion: "Self-promotion"
            case .reminder: "“Subscribe” reminders"
            case .intro: "Intros"
            case .ending: "Endings"
            case .noMusic: "Non-music parts of songs"
            }
        }
        /// What the Undo says.
        var skipped: String { name + " skipped" }
        private var name: String {
            switch self {
            case .sponsor: "Sponsor"
            case .promotion: "Self-promotion"
            case .reminder: "Reminder"
            case .intro: "Intro"
            case .ending: "Ending"
            case .noMusic: "Non-music part"
            }
        }
    }
    struct Part: Equatable { var from: Double, until: Double, length: Double, kind = Kind.sponsor }

    /// All kinds at once. What is not wanted is left out later.
    static func parts(of video: String) async -> [Part] {
        let short = SHA256.hash(data: Data(video.utf8)).prefix(2).map { String(format: "%02x", $0) }.joined()
        let list = Kind.allCases.map { "category=\($0.rawValue)" }.joined(separator: "&")
        guard let url = URL(string: "https://sponsor.ajay.app/api/skipSegments/\(short)?\(list)&actionType=skip&service=YouTube") else { return [] }
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.httpShouldHandleCookies = false
        guard let (data, _) = try? await URLSession.shared.data(for: request), let answer = try? JSON(data: data) else { return [] }
        return read(answer, video: video)
    }

    /// The answer holds other videos with the same first letters too.
    static func read(_ answer: JSON, video: String) -> [Part] {
        let mine = answer.array.first { $0["videoID"].string == video }?["segments"].array ?? []
        return mine.compactMap { part -> Part? in
            func number(_ json: JSON) -> Double? { (json.raw as? NSNumber)?.doubleValue }
            guard let from = number(part["segment"][0]), let until = number(part["segment"][1]), until - from > 1.5,
                  (number(part["votes"]) ?? 0) >= -1 else { return nil }
            return Part(from: from, until: until, length: number(part["videoDuration"]) ?? 0, kind: Kind(rawValue: part["category"].string ?? "") ?? .sponsor)
        }.sorted { $0.from < $1.from }
    }

    /// Parts that overlap or touch become one, so there is one jump and one Undo. The longer one gives the name.
    static func joined(_ parts: [Part]) -> [Part] {
        parts.sorted { $0.from < $1.from }.reduce(into: []) { result, new in
            // Different lengths belong to different cuts of the video, and only one of them can be right.
            guard let last = result.last, new.from <= last.until + 1, last.length == 0 || new.length == 0 || abs(last.length - new.length) <= 2 else { return result.append(new) }
            var one = last
            one.until = max(last.until, new.until)
            one.length = max(last.length, new.length)
            if new.until - new.from > last.until - last.from { one.kind = new.kind }
            result[result.count - 1] = one
        }
    }
}
