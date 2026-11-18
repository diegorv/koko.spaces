import CoreGraphics
import KokoCore

extension AccessibilityWorker {
    /// The app's window candidates, read on its thread. While the app is
    /// watched, its windows not watched yet are registered on the way.
    ///
    /// - Parameter layers: the CoreGraphics layer of each of the app's listed
    ///   windows, by window id.
    package func windowCandidates(isAppHidden: Bool, layers: [UInt32: Int]) async throws -> [WindowCandidate] {
        try await run { [watching] app in
            let candidates = try AccessibilityElement.windowCandidates(
                ofApp: app, isAppHidden: isAppHidden, layers: layers)
            watching.watcher?.watchWindows()
            return candidates
        }
    }

    /// Moves one of the app's windows, by CoreGraphics id, on its thread: the
    /// position write that restore and park build on.
    package func setPosition(_ position: CGPoint, ofWindow windowID: UInt32) async throws {
        try await run { app in
            try AccessibilityElement.setPosition(position, ofWindow: windowID, inApp: app)
        }
    }

    /// The CoreGraphics id of the app's focused window, read on its thread.
    package func focusedWindowID() async throws -> UInt32? {
        try await run { app in try AccessibilityElement.focusedWindowID(ofApp: app) }
    }
}
