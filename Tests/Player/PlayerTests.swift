import WebKit
import XCTest
@testable import QuietTube2

/// Stands in for YouTube's page: notes what the app asks for, and the tests say what the page answers.
@MainActor private final class FakePage: PlayerPage {
    var asked: [String] = []
    var opened: [String] = []
    override func run(_ code: String) { asked.append(code) }
    override func open(_ id: String) { opened.append(id); isReady = false; hasFailed = false }
    override func warmUp(with id: String) {}
    override func tellPage(_ code: String) {}

    func says(_ message: [String: Any]) { received(message) }
