// Copied from Plonk (MIT, Copyright (c) 2026 ostapondo), App/Sources/plonk/WindowServer.swift.
import CoreGraphics
import KokoCore

/// Reads the window server's list of windows. It knows what Accessibility does
/// not (layer, every app's windows on and off screen), and asking it is one
/// call with no round trip into any app. Titles are not read here: without
/// Screen Recording they can be empty, so they come from Accessibility.
package enum WindowListReader {
    /// Every window CoreGraphics lists, on and off screen, of every app and
    /// layer; nil when the query fails.
    @concurrent package static func entries() async -> [WindowListEntry]? {
        entries(fromAnswer: CGWindowListCopyWindowInfo(.optionAll, kCGNullWindowID))
    }

    /// The entries of a `CGWindowListCopyWindowInfo` answer, nil when there is
    /// none or it is not a list of windows. A failed query must not read as a
    /// desk with no windows: every tracked window would then count as closed.
    package static func entries(fromAnswer answer: CFArray?) -> [WindowListEntry]? {
        guard let info = answer as? [[String: Any]] else { return nil }
        return entries(from: info)
    }

    /// The windows on screen, front to back: the order the window server
    /// lists them in with `optionOnScreenOnly`.
    @concurrent package static func onScreenEntries() async -> [WindowListEntry] {
        let info = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
        return entries(from: info)
    }

    /// The entries of a `CGWindowListCopyWindowInfo` answer; one missing its
    /// id, owner, layer or bounds is skipped.
    package static func entries(from info: [[String: Any]]) -> [WindowListEntry] {
        info.compactMap { entry in
            guard let id = entry[kCGWindowNumber as String] as? UInt32,
                let pid = entry[kCGWindowOwnerPID as String] as? Int32,
                let layer = entry[kCGWindowLayer as String] as? Int,
                let boundsDictionary = entry[kCGWindowBounds as String] as? [String: Any],
                let bounds = CGRect(dictionaryRepresentation: boundsDictionary as CFDictionary)
            else { return nil }
            return WindowListEntry(windowID: id, pid: pid, layer: layer, bounds: Frame(bounds))
        }
    }

    /// Whether two frames are the same window's, one read through the window
    /// server and one through Accessibility: the window server rounds to whole
    /// points, so within one point is the same frame.
    package static func isSameFrame(_ a: Frame, _ b: Frame) -> Bool {
        abs(a.x - b.x) < 1 && abs(a.y - b.y) < 1 && abs(a.width - b.width) < 1 && abs(a.height - b.height) < 1
    }
}
