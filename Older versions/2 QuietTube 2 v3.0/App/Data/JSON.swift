import Foundation

/// Reads YouTube's answers without crashing when something is missing or moved.
struct JSON {
    let raw: Any?
    init(_ raw: Any?) { self.raw = raw }
    init(data: Data) throws { raw = try JSONSerialization.jsonObject(with: data) }

    subscript(key: String) -> JSON { JSON((raw as? [String: Any])?[key]) }
    subscript(index: Int) -> JSON {
        let list = raw as? [Any] ?? []
        return JSON(list.indices.contains(index) ? list[index] : nil)
    }
    var exists: Bool { raw != nil }
    var string: String? { raw as? String }
    var int: Int? { raw as? Int }
    var array: [JSON] { (raw as? [Any] ?? []).map(JSON.init) }

    /// YouTube writes text in several ways; this understands all of them.
    var text: String {
        string ?? self["content"].string ?? self["simpleText"].string
            ?? self["runs"].array.compactMap { $0["text"].string }.joined()
    }

    /// The first value stored under this name, at any depth.
    func first(_ name: String) -> JSON {
        if let dict = raw as? [String: Any] {
            if let hit = dict[name] { return JSON(hit) }
            for key in dict.keys.sorted() {
                let hit = JSON(dict[key]).first(name)
                if hit.exists { return hit }
            }
        } else if let list = raw as? [Any] {
            for value in list {
                let hit = JSON(value).first(name)
                if hit.exists { return hit }
            }
        }
        return JSON(nil)
    }

    /// Every value stored under this name, in page order.
    func all(_ name: String) -> [JSON] {
        if let dict = raw as? [String: Any] {
            return dict.keys.sorted().flatMap { $0 == name ? [JSON(dict[$0])] : JSON(dict[$0]).all(name) }
        }
        return (raw as? [Any] ?? []).flatMap { JSON($0).all(name) }
    }

    /// The biggest picture in a list of sizes, up to about the width of a phone.
    var picture: URL? {
        let list = self["thumbnails"].exists ? self["thumbnails"] : self["sources"]
        guard let address = list.array.last?["url"].string else { return nil }
        return URL(string: address.hasPrefix("//") ? "https:" + address : address)
    }
}
