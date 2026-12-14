/// The managed-window eligibility rule (the spec's "Managed-window
/// eligibility"), with the decisions it has made so far.
///
/// A "managed" decision is kept, and so is a refusal for good of a window
/// off the normal layer (`isRefusedFloating`). An "unmanaged" one is made
/// again on every observation for `settlingTime` after the window was first seen,
/// because Electron and Chrome windows can report a non-standard subrole or a
/// tiny size as they open. A window refused only ever because its position
/// cannot be set is decided again at every observation, for as long as it
/// exists: Windows App's remote session window stays unmovable while it
/// connects. When in doubt, the window is not managed: it stays visible in
/// every workspace.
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
    /// The windows off the normal layer an observation has refused for good.
    private var refusedFloating: Set<Sighting> = []
    /// The windows an observation has refused for a reason other than an
    /// unsettable position: only those stay refused for good once settled.
    private var refusedOtherwise: Set<Sighting> = []

    package init() {}

    /// What the rule decides about a window at an observation time.
    package enum Decision: Equatable, Sendable {
        /// Managed, or passes the rule within its settling time.
        case managed
        /// Not managed yet and minimized: decided once it is restored.
        case minimized
        /// Refused within its settling time, so decided again at the next observation.
        case settling
        /// Refused past its settling time: for good, until its id leaves the
        /// window list or its app quits, unless every refusal was `notSettable`.
        case unmanaged(UnmanagedReason)
    }

    /// Why a window is refused past its settling time: the first check of
    /// the rule it fails, or `settled` when it was refused within its settling time and
    /// passes the rule now.
    package enum UnmanagedReason: String, Sendable {
        case settled
        case role
        case subrole
        case layer
        case small
        case notSettable = "not settable"
        case windowIDZero = "window id 0"
        case notRegular = "not regular"
        case koko
    }

    /// What the rule decides about `candidate`, seen at observation time
    /// `time`, from the decisions made so far, without recording it. Asked
    /// after `isManaged` saw the same candidate at `time`, it is the decision
    /// `isManaged` made.
    package func decision(for candidate: WindowCandidate, of app: ObservedApp, at time: Duration) -> Decision {
        let sighting = Sighting(pid: app.pid, windowID: candidate.windowID)
        if managed.contains(sighting) { return .managed }
        if candidate.isMinimized { return .minimized }
        let refusal = Self.refusal(of: candidate, of: app)
        if time - firstSeen[sighting, default: time] < Self.settlingTime {
            return refusal == nil ? .managed : .settling
        }
        if refusal == nil, !refusedOtherwise.contains(sighting) { return .managed }
        return .unmanaged(refusal ?? .settled)
    }

    /// Whether koko manages `candidate`, seen at observation time `time`
    /// (`decision`), recording a managed decision and the first sighting of
    /// a window refused.
    ///
    /// A window not yet managed that is minimized is not registered and starts
    /// no clock, so it is decided once it is restored.
    package mutating func isManaged(_ candidate: WindowCandidate, of app: ObservedApp, at time: Duration) -> Bool {
        let sighting = Sighting(pid: app.pid, windowID: candidate.windowID)
        let decision = decision(for: candidate, of: app, at: time)
        if decision != .minimized, let refusal = Self.refusal(of: candidate, of: app), refusal != .notSettable {
            refusedOtherwise.insert(sighting)
        }
        switch decision {
        case .managed:
            managed.insert(sighting)
            firstSeen[sighting] = nil
            refusedOtherwise.remove(sighting)
            return true
        case .minimized:
            return false
        case .settling:
            firstSeen[sighting] = firstSeen[sighting, default: time]
            return false
        case .unmanaged:
            firstSeen[sighting] = firstSeen[sighting, default: time]
            if candidate.layer != 0 {
                refusedFloating.insert(sighting)
            } else {
                refusedFloating.remove(sighting)
            }
            return false
        }
    }

    /// Whether an observation has refused for good the window `windowID` of
    /// `pid`, at a layer other than the normal one (Meet's picture in
    /// picture): never one not yet seen or still settling, nor a dialog or a
    /// small window at the normal layer, nor one last seen at that layer.
    package func isRefusedFloating(pid: Int32, windowID: UInt32) -> Bool {
        refusedFloating.contains(Sighting(pid: pid, windowID: windowID))
    }

    /// Drops every decision about a window that is gone: its CoreGraphics id
    /// is not in `listed`, or its app is not in `running`.
    package mutating func forgetWindows(notListedIn listed: Set<UInt32>, running: Set<Int32>) {
        func isGone(_ sighting: Sighting) -> Bool {
            !listed.contains(sighting.windowID) || !running.contains(sighting.pid)
        }
        managed = managed.filter { !isGone($0) }
        firstSeen = firstSeen.filter { !isGone($0.key) }
        refusedFloating = refusedFloating.filter { !isGone($0) }
        refusedOtherwise = refusedOtherwise.filter { !isGone($0) }
    }

    /// The first check of the rule `candidate` fails; nil when it passes.
    private static func refusal(of candidate: WindowCandidate, of app: ObservedApp) -> UnmanagedReason? {
        if app.isKoko { return .koko }
        if app.activationPolicy != .regular { return .notRegular }
        if candidate.role != "AXWindow" { return .role }
        if candidate.subrole != "AXStandardWindow" { return .subrole }
        if candidate.windowID == 0 { return .windowIDZero }
        if candidate.layer != 0 { return .layer }
        if candidate.frame.width < minimumWidth || candidate.frame.height < minimumHeight { return .small }
        if !candidate.isPositionSettable { return .notSettable }
        return nil
    }
}
