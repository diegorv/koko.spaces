import AppKit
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

    /// Parks one of the app's windows with the park plan, then reads the
    /// top-left the window reports, in one call on its thread: macOS may
    /// refuse a park's y. Nil when that read fails.
    package func park(window windowID: UInt32, at position: CGPoint) async throws -> CGPoint? {
        try await run { [pid] app in
            let window = try AccessibilityElement.perform(
                AccessibilityPlan.park(at: position), onWindow: windowID, inApp: app, pid: pid)
            return AccessibilityElement.topLeft(of: window)
        }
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

    /// Activates the app without raising any of its windows, on its thread,
    /// as the focus plan's activation step does.
    package func activateApp() async throws {
        try await run { [pid] _ in
            guard let running = NSRunningApplication(processIdentifier: pid), running.activate() else {
                throw AccessibilityError(.failure)
            }
        }
    }

    private func perform(_ steps: [AccessibilityStep], onWindow windowID: UInt32) async throws {
        try await run { [pid] app in
            _ = try AccessibilityElement.perform(steps, onWindow: windowID, inApp: app, pid: pid)
        }
    }

    /// The CoreGraphics id of the app's focused window, read on its thread.
    package func focusedWindowID() async throws -> UInt32? {
        try await run { app in try AccessibilityElement.focusedWindowID(ofApp: app) }
    }
}
