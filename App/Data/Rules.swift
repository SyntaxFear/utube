import Foundation

/// What you decided yourself about what you see and how it plays. Kept only on this phone.
struct Rules: Codable, Equatable {
    var blockedChannels: [Channel] = []
    var blockedWords: [String] = []
    var hidesAI = false
    var groups: [ChannelGroup] = []
    var kept: [KeptSettings] = []
}

/// Some of your channels under one name, such as "Music".
struct ChannelGroup: Codable, Hashable, Identifiable {
    var id = UUID()
    var name = ""
    /// Only their ids, so a channel that you stop following and follow again is back in its group.
    var channels: [String] = []
}

/// How the videos of one channel play.
struct KeptSettings: Codable, Equatable, Identifiable {
    var channel: Channel
    var speed = 1.0
    /// The language, or nothing for no captions.
    var caption = ""
    var quality = "auto"
    var id: String { channel.id }
}

extension Rules {
    // One part that can't be read must not take the others with it.
    init(from decoder: Decoder) throws {
        let parts = try decoder.container(keyedBy: CodingKeys.self)
        blockedChannels = (try? parts.decodeIfPresent([Channel].self, forKey: .blockedChannels)) ?? []
        blockedWords = (try? parts.decodeIfPresent([String].self, forKey: .blockedWords)) ?? []
        hidesAI = (try? parts.decodeIfPresent(Bool.self, forKey: .hidesAI)) ?? false
        groups = (try? parts.decodeIfPresent([ChannelGroup].self, forKey: .groups)) ?? []
        kept = (try? parts.decodeIfPresent([KeptSettings].self, forKey: .kept)) ?? []
    }

    // MARK: Blocking

    /// Whether other videos may be seen now than before.
    func hidesTheSame(as old: Rules) -> Bool { blockedChannels == old.blockedChannels && blockedWords == old.blockedWords && hidesAI == old.hidesAI }

    func blocks(_ channel: Channel) -> Bool { blockedChannels.contains(channel) }
    /// Two channels can have the same name, so the name only counts where YouTube gives no id.
    func blocks(channel id: String?, named name: String) -> Bool {
        blockedChannels.contains { id == nil ? !name.isEmpty && $0.name == name : $0.id == id }
    }
    mutating func block(_ channel: Channel) {
        unblock(channel)
        blockedChannels.insert(channel, at: 0)
    }
    mutating func unblock(_ channel: Channel) { blockedChannels.removeAll { $0 == channel } }

    /// Takes several at once, with commas in between. What is empty or already there is left out.
    mutating func block(words typed: String) {
        for part in typed.split(whereSeparator: { $0 == "," || $0.isNewline }) {
            let word = part.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            let isThere = blockedWords.contains { BlockedWord.plain($0) == BlockedWord.plain(word) }
            if BlockedWord(word) != nil && !isThere { blockedWords.insert(word, at: 0) }
        }
    }

    // MARK: Groups

    mutating func save(_ group: ChannelGroup) {
        if let place = groups.firstIndex(where: { $0.id == group.id }) { groups[place] = group } else { groups.append(group) }
    }
    mutating func toggle(_ channel: Channel, in group: ChannelGroup) {
        if let place = groups.firstIndex(where: { $0.id == group.id }) { groups[place].toggle(channel) }
    }
    /// Why this name can't be used, if so. An empty one has no message of its own.
    func problem(with name: String, for group: ChannelGroup) -> String? {
        let name = BlockedWord.plain(name)
        if name == BlockedWord.plain(ChannelGroup.all) { return "“\(ChannelGroup.all)” already shows every channel." }
        return groups.contains { $0.id != group.id && BlockedWord.plain($0.name) == name } ? "You already have a group with this name." : nil
    }

    // MARK: Settings of a channel

    func kept(for channel: String?) -> KeptSettings? { channel.flatMap { id in kept.first { $0.id == id } } }
    mutating func keep(_ settings: KeptSettings) {
        if let place = kept.firstIndex(where: { $0.id == settings.id }) { kept[place] = settings } else { kept.insert(settings, at: 0) }
    }
    mutating func forgetSettings(of channel: String) { kept.removeAll { $0.id == channel } }
}

extension ChannelGroup {
    static let all = "All"
    func has(_ channel: Channel) -> Bool { channels.contains(channel.id) }
    mutating func toggle(_ channel: Channel) { if has(channel) { channels.removeAll { $0 == channel.id } } else { channels.append(channel.id) } }
}

/// A word or phrase that you never want to see. It must stand on its own: "art" is not in "party".
/// A star says that it may go on: "prank*" is also in "pranks".
struct BlockedWord {
    /// Compared code by code: in Hindi and many other languages, one letter on the screen can hold a piece of another word.
    typealias Text = [Unicode.Scalar]
    private let word: Text
    private let needsStart: Bool
    private let needsEnd: Bool

    init?(_ typed: String) {
        let plain = Self.plain(typed)
        word = Text(plain.trimmingCharacters(in: CharacterSet(charactersIn: "* ")).unicodeScalars)
        guard let first = word.first, let last = word.last else { return nil }
        needsStart = !plain.hasPrefix("*") && Self.isPartOfWord(first)
        needsEnd = !plain.hasSuffix("*") && Self.isPartOfWord(last)
    }

    /// Upper case, accents, curly quotes and fancy letters make no difference.
    static func plain(_ text: String) -> String {
        text.precomposedStringWithCompatibilityMapping.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .replacing(/[’‘`]/, with: "'").replacing(/[“”„«»]/, with: "\"").split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    func isIn(_ text: Text) -> Bool {
        guard text.count >= word.count else { return false }
        return (0...text.count - word.count).contains { start in
            let end = start + word.count
            return text[start] == word[0] && text[start..<end].elementsEqual(word)
                && (!needsStart || start == 0 || !Self.isPartOfWord(text[start - 1]))
                && (!needsEnd || end == text.count || !Self.isPartOfWord(text[end]))
        }
    }

    /// Japanese, Chinese and Thai write words without spaces, so there every letter can be the edge of one.
    private static func isPartOfWord(_ letter: Unicode.Scalar) -> Bool {
        let code = letter.value, about = letter.properties
        // The last ones only say that the sign before is an emoji.
        if 0x0E00...0x0EFF ~= code || 0x1000...0x109F ~= code || 0x1780...0x17FF ~= code || 0x3040...0x30FF ~= code || 0x3400...0x9FFF ~= code
            || 0xF900...0xFAFF ~= code || 0x20000...0x3FFFF ~= code || 0xFE00...0xFE0F ~= code { return false }
        return about.isAlphabetic || about.numericType != nil || [.nonspacingMark, .spacingMark].contains(about.generalCategory)
    }
}
