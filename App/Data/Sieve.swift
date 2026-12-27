import Foundation

/// The one place that decides what may be shown. Every list that YouTube makes for you goes through it, and so does
/// what plays next by itself. What you open yourself does not: a channel's page, a playlist, history, your queue.
@MainActor
final class Sieve {
    private let library: Library
    private let labels: AILabels
    private var typed: [String] = []
    private var words: [BlockedWord] = []
    /// What was found out about a title. Titles come again on every step of scrolling.
    private var hasWord: [String: Bool] = [:]

    init(library: Library, labels: AILabels) {
        self.library = library
        self.labels = labels
    }

    /// Whether nothing in it is blocked. AI videos are another matter: see `look`.
    func allows(_ item: FeedItem) -> Bool {
        switch item {
        case .video(let video): allows(video)
        case .channel(let channel): !library.rules.blocks(channel) && !hasBlockedWord(channel.name)
        case .playlist(let list): !library.rules.blocks(channel: list.channelID, named: list.channel) && !hasBlockedWord(list.title + "\n" + list.channel)
        }
    }
    func allows(_ video: Video) -> Bool {
        !library.rules.blocks(channel: video.channelID, named: video.channel) && !hasBlockedWord(video.title + "\n" + video.channel)
    }

    var hidesAI: Bool { library.rules.hidesAI }
    /// The AI videos among these. Lists don't say it, so each list looks before it shows them, and keeps the answer.
    func look(at videos: some Sequence<Video>, patience: Double = 3) async -> Set<String> {
        guard hidesAI else { return [] }
        let ids = videos.filter(allows).map(\.id) // What is hidden anyway needs no question.
        // A task of its own: leaving the screen meanwhile must not look like "not made with AI".
        return await Task { await labels.look(at: ids, patience: patience) }.value
    }

    private func hasBlockedWord(_ text: String) -> Bool {
        if library.rules.blockedWords != typed {
            typed = library.rules.blockedWords
            words = typed.compactMap(BlockedWord.init)
            hasWord = [:]
        }
        if words.isEmpty { return false }
        if let known = hasWord[text] { return known }
        let parts = text.split(separator: "\n").map { BlockedWord.Text(BlockedWord.plain(String($0)).unicodeScalars) }
        let found = words.contains { word in parts.contains(where: word.isIn) }
        hasWord[text] = found
        return found
    }
}

/// Which videos YouTube itself labels as made with AI. Each one is asked about once, and only while you hide them.
@MainActor
final class AILabels {
    private struct Answer: Codable {
        var isAI: Bool
        var day: Date
        /// The label often comes later, but it hardly ever goes away.
        var isOld: Bool { !isAI && Date().timeIntervalSince(day) > 7 * 86400 }
    }
    private lazy var answers: [String: Answer] = (try? JSONDecoder().decode([String: Answer].self, from: Data(contentsOf: file))) ?? [:]
    private let file: URL
    private let ask: @Sendable (String) async throws -> Bool
    /// Questions on their way, so two lists with the same video ask once.
    private var asking: Set<String> = []
    /// After YouTube refused, it is left in peace for a while.
    private var restsUntil = Date.distantPast
    private var isSaving = false

    init(folder: URL = .cachesDirectory, ask: @escaping @Sendable (String) async throws -> Bool = { try await YouTube.isMadeWithAI($0) }) {
        self.ask = ask
        file = folder.appending(path: "ai-labels.json")
    }

    private func isKnown(_ video: String) -> Bool { answers[video].map { !$0.isOld } ?? false }

    /// Waits for the answers, but not longer than `patience`. What is not known by then doesn't count as AI.
    func look(at videos: [String], patience: Double = 3) async -> Set<String> {
        var (open, tried) = (videos, Set<String>())
        let end = Date().addingTimeInterval(patience)
        while Date() < end && Date() > restsUntil {
            open.removeAll { isKnown($0) || (tried.contains($0) && !asking.contains($0)) }
            if open.isEmpty { break }
            for video in open where asking.count < 30 && !asking.contains(video) && tried.insert(video).inserted { question(video) }
            try? await Task.sleep(for: .milliseconds(25))
        }
        return Set(videos.filter { answers[$0]?.isAI == true })
    }

    private func question(_ video: String) {
        asking.insert(video)
        Task {
            do {
                answers[video] = Answer(isAI: try await ask(video), day: Date())
                save()
            } catch YouTube.Problem.refused(let code) where [403, 429].contains(code) { restsUntil = Date().addingTimeInterval(600) } catch {}
            asking.remove(video)
        }
    }

    /// Once for many answers, and not on the main thread, where scrolling happens.
    private func save() {
        guard !isSaving else { return }
        isSaving = true
        Task {
            try? await Task.sleep(for: .seconds(1))
            isSaving = false
            // The newest few thousand are plenty: older ones are simply asked about again.
            if answers.count > 6000 { answers = Dictionary(uniqueKeysWithValues: answers.sorted { $0.value.day > $1.value.day }.prefix(5000).map { ($0.key, $0.value) }) }
            let (answers, file) = (answers, file)
            Task.detached(priority: .utility) { try? JSONEncoder().encode(answers).write(to: file, options: .atomic) }
        }
    }
}
