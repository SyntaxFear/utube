import Foundation
import Observation

/// Stops the sound by itself, after some minutes or when what plays now has ended.
@MainActor @Observable
final class SleepTimer {
    enum Choice: Hashable { case minutes(Int), end }
    private(set) var choice: Choice?
    private(set) var ends: Date?
    /// Both players have to know. The YouTube page also counts itself, in case iOS puts the app to sleep.
    @ObservationIgnored var changed: () -> Void = {}
    @ObservationIgnored var stop: () -> Void = {}
    @ObservationIgnored private var wait: Task<Void, Never>?

    func set(_ new: Choice?, unit: Double = 60) {
        wait?.cancel()
        choice = new
        ends = nil
        if case .minutes(let minutes) = new {
            let end = Date().addingTimeInterval(Double(minutes) * unit)
            ends = end
            wait = Task { [weak self] in
                try? await Task.sleep(for: .seconds(max(0, end.timeIntervalSinceNow)))
                guard !Task.isCancelled, let self else { return }
                stop()
                finished()
            }
        }
        changed()
    }

    /// It did its work, here or in the page.
    func finished() {
        guard choice != nil else { return }
        Timings.note("sleep timer stopped the sound")
        set(nil)
    }

    func text(at now: Date) -> String? {
        switch choice {
        case .minutes: "\(max(1, Int(((ends ?? now).timeIntervalSince(now) / 60).rounded(.up)))) min"
        case .end: "At the end"
        case nil: nil
        }
    }
}
