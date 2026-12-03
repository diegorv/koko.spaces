import AppKit
import CoreGraphics
import KokoCore

extension AccessibilityWorker {
    /// The app's window candidates, read on its thread. While the app is
    /// watched, its windows not watched yet are registered on the way. The
    /// windows the read left out are written when their counts change.
    ///
    /// - Parameter layers: the CoreGraphics layer of each of the app's listed
    ///   windows, by window id.
    package func windowCandidates(isAppHidden: Bool, layers: [UInt32: Int]) async throws -> [WindowCandidate] {
        try await run { [pid, watching, reports, eventLog] app in
            let read = try AccessibilityElement.windowCandidates(ofApp: app, isAppHidden: isAppHidden, layers: layers)
            if let line = reports.update({ $0.scanned(pid: pid, dropped: read.dropped) }) {
                Self.write(line, pid: pid, to: eventLog)
            }
            watching.watcher?.watchWindows()
            return read.candidates
        }
    }

    /// Moves one of the app's windows, by CoreGraphics id, on its thread, with
    /// the park plan: its size is left alone.
    package func setPosition(_ position: CGPoint, ofWindow windowID: UInt32) async throws {
        try await run { [pid] app in
            let isOn = try AccessibilityFailure.at(.enhancedUserInterfaceRead) { () throws(AccessibilityError) in
                try AccessibilityElement.isEnhancedUserInterfaceOn(ofApp: app)
            }
            _ = try AccessibilityElement.perform(
                AccessibilityPlan.park(at: position, isEnhancedUserInterfaceOn: isOn), onWindow: windowID, inApp: app,
                pid: pid)
        }
    }

    /// Parks one of the app's windows with the park plan, then reads the
    /// top-left the window reports, in one call on its thread: macOS may
    /// refuse a park's y. Nil when that read fails.
    package func park(window windowID: UInt32, at position: CGPoint) async throws -> CGPoint? {
        try await run { [pid] app in
            let isOn = try AccessibilityFailure.at(.enhancedUserInterfaceRead) { () throws(AccessibilityError) in
                try AccessibilityElement.isEnhancedUserInterfaceOn(ofApp: app)
            }
            let window = try AccessibilityElement.perform(
                AccessibilityPlan.park(at: position, isEnhancedUserInterfaceOn: isOn), onWindow: windowID,
                inApp: app, pid: pid)
            return AccessibilityElement.topLeft(of: window)
        }
    }

    /// Brings one of the app's windows to `frame` with the restore plan, read
    /// and carried out in one call on its thread. `displays` are the display
    /// frames the plan tells a move to another display by; a window whose
    /// frame cannot be read is restored as one that stays on its display.
    package func restore(window windowID: UInt32, to frame: Frame, displays: [Frame]) async throws {
        try await run { [pid] app in
            let isOn = try AccessibilityFailure.at(.enhancedUserInterfaceRead) { () throws(AccessibilityError) in
                try AccessibilityElement.isEnhancedUserInterfaceOn(ofApp: app)
            }
            let window = try AccessibilityElement.window(windowID, inApp: app)
            let current = try? AccessibilityElement.frame(of: window)
            try AccessibilityElement.perform(
                AccessibilityPlan.restore(
                    to: frame, from: current, displays: displays, isEnhancedUserInterfaceOn: isOn),
                onWindow: window, inApp: app, pid: pid)
        }
    }

    /// Raises one of the app's windows and activates the app.
    package func focus(window windowID: UInt32) async throws {
        try await run { [pid] app in
            let window = try AccessibilityElement.window(windowID, inApp: app)
            let isMinimized = try AccessibilityFailure.at(.minimizedRead) { () throws(AccessibilityError) in
                try AccessibilityElement.isMinimized(window)
            }
            try AccessibilityElement.perform(
                AccessibilityPlan.focus(isMinimized: isMinimized), onWindow: window, inApp: app, pid: pid)
        }
    }

    /// The CoreGraphics id of the app's focused window, read on its thread.
    package func focusedWindowID() async throws -> UInt32? {
        try await run { app in try AccessibilityElement.focusedWindowID(ofApp: app) }
    }
}
