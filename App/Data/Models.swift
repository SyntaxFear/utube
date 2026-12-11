import Foundation

struct Video: Codable, Hashable, Identifiable {
    let id: String
    var title: String
    var channel = ""
    var channelID: String?
    var avatar: URL?
    var views = ""
    var published = ""
    var length = ""
    var isLive = false
    var picture: URL?

