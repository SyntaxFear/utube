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

