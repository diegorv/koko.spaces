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

    /// Moves one of the app's windows, by CoreGraphics id, on its thread, with
    /// the park plan: its size is left alone.
    package func setPosition(_ position: CGPoint, ofWindow windowID: UInt32) async throws {
        try await perform(AccessibilityPlan.park(at: position), onWindow: windowID)
    }

    /// Brings one of the app's windows to `frame` with the restore plan, read
    /// and carried out in one call on its thread.
    package func restore(window windowID: UInt32, to frame: Frame) async throws {
        try await run { [pid] app in
            let isOn = try AccessibilityElement.isEnhancedUserInterfaceOn(ofApp: app)
            try AccessibilityElement.perform(
                AccessibilityPlan.restore(to: frame, isEnhancedUserInterfaceOn: isOn), onWindow: windowID, inApp: app,
                pid: pid)
        }
    }

    /// Raises one of the app's windows and activates the app.
    package func focus(window windowID: UInt32) async throws {
        try await perform(AccessibilityPlan.focus, onWindow: windowID)
    }

    private func perform(_ steps: [AccessibilityStep], onWindow windowID: UInt32) async throws {
        try await run { [pid] app in
            try AccessibilityElement.perform(steps, onWindow: windowID, inApp: app, pid: pid)
        }
    }

    /// The CoreGraphics id of the app's focused window, read on its thread.
    package func focusedWindowID() async throws -> UInt32? {
        try await run { app in try AccessibilityElement.focusedWindowID(ofApp: app) }
    }
}
