/// The managed-window eligibility rule (the spec's "Managed-window
/// eligibility"), with the decisions it has made so far.
///
/// Only a "managed" decision is kept. An "unmanaged" one is made again on
/// every observation for `settlingTime` after the window was first seen,
/// because Electron and Chrome windows can report a non-standard subrole or a
/// tiny size as they open. When in doubt, the window is not managed: it stays
/// visible in every workspace.
package struct Eligibility: Equatable, Sendable {
    package static let settlingTime = Duration.seconds(5)
    package static let minimumWidth = 100.0
    package static let minimumHeight = 50.0

    /// A window before it has a window key: its app and its CoreGraphics id.
    private struct Sighting: Hashable, Sendable {
        let pid: Int32
        let windowID: UInt32
    }

    private var managed: Set<Sighting> = []
    /// When each window not yet managed was first seen, by observation time.
    private var firstSeen: [Sighting: Duration] = [:]

    package init() {}

    /// Whether koko manages `candidate`, seen at observation time `time`.
    ///
    /// A window not yet managed that is minimized is not registered and starts
    /// no clock, so it is decided once it is restored.
    package mutating func isManaged(_ candidate: WindowCandidate, of app: ObservedApp, at time: Duration) -> Bool {
        let sighting = Sighting(pid: app.pid, windowID: candidate.windowID)
        if managed.contains(sighting) { return true }
        guard !candidate.isMinimized else { return false }

        let first = firstSeen[sighting, default: time]
        guard time - first < Self.settlingTime, Self.passesRule(candidate, of: app) else {
            firstSeen[sighting] = first
            return false
        }
        managed.insert(sighting)
        firstSeen[sighting] = nil
        return true
    }

    /// Drops every decision about a window that is gone: its CoreGraphics id
    /// is not in `listed`, or its app is not in `running`.
    package mutating func forgetWindows(notListedIn listed: Set<UInt32>, running: Set<Int32>) {
        func isGone(_ sighting: Sighting) -> Bool {
            !listed.contains(sighting.windowID) || !running.contains(sighting.pid)
        }
        managed = managed.filter { !isGone($0) }
        firstSeen = firstSeen.filter { !isGone($0.key) }
    }

    private static func passesRule(_ candidate: WindowCandidate, of app: ObservedApp) -> Bool {
        app.activationPolicy == .regular && !app.isKoko
            && candidate.role == "AXWindow" && candidate.subrole == "AXStandardWindow"
            && candidate.windowID != 0
            && candidate.layer == 0
            && candidate.frame.width >= minimumWidth && candidate.frame.height >= minimumHeight
            && candidate.isPositionSettable
    }
}
