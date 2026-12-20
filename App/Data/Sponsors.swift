import CryptoKit
import Foundation

/// Where people read out ads inside their videos, as noted by the viewers of the open project SponsorBlock
/// (sponsor.ajay.app, data under CC BY-NC-SA 4.0). It is asked with only the first four letters of a scrambled
/// video name, so it can't tell which video you play.
enum Sponsors {
    struct Part: Equatable { var from: Double, until: Double, length: Double }

    static func parts(of video: String) async -> [Part] {
        let short = SHA256.hash(data: Data(video.utf8)).prefix(2).map { String(format: "%02x", $0) }.joined()
        guard let url = URL(string: "https://sponsor.ajay.app/api/skipSegments/\(short)?category=sponsor&actionType=skip&service=YouTube") else { return [] }
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.httpShouldHandleCookies = false
        guard let (data, _) = try? await URLSession.shared.data(for: request), let answer = try? JSON(data: data) else { return [] }
        return read(answer, video: video)
    }

