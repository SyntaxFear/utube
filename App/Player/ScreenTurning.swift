import UIKit

/// Like the YouTube app: only an open video may turn sideways.
@MainActor
enum ScreenTurning {
    private(set) static var allowed: UIInterfaceOrientationMask = .portrait

    static func allow(_ turning: Bool) {
        allowed = turning ? .allButUpsideDown : .portrait
        refresh()
        if !turning { turn(sideways: false) }
    }

    static func turn(sideways: Bool) {
        scene?.requestGeometryUpdate(.iOS(interfaceOrientations: sideways ? .landscapeRight : .portrait)) { problem in
            NSLog("QuietTube: could not turn: \(problem.localizedDescription)")
        }
    }

