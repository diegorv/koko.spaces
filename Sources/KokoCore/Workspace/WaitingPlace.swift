/// Where a window was when its app's process ended, kept so a window of the
/// app's next process can go back there (ADR-0015). It is not a member: its
/// placements stay in the owner workspace's `Arrangement.remembered` until
/// the place is filled or dropped.
package struct WaitingPlace: Codable, Equatable, Sendable {
    /// The member id the window had, kept for the window that fills the place.
    package var member: MemberID
    package var bundleID: BundleID
    /// The owner workspace, the one the window was a member of.
    package var workspace: WorkspaceID
    /// The process that owned the window.
    package var pid: Int32
    package var processStart: Double
    /// The window's last shown frame: a match key only, never remapped on a
    /// display change and not under invariant 6.
    package var frame: Frame
    /// The display `frame` was shown on.
    package var display: DisplayID
    /// The window's last non-empty title.
    package var title: String?
    /// True for a place whose window went while its process still ran,
    /// until it is settled: it becomes waiting once its process is seen
    /// gone, and is deleted once its process is seen running after the
    /// provisional window (`WaitingPlaceSettings.provisionalWindow`).
    package var isProvisional: Bool

    package init(
        member: MemberID, bundleID: BundleID, workspace: WorkspaceID, pid: Int32, processStart: Double, frame: Frame,
        display: DisplayID, title: String?, isProvisional: Bool
    ) {
        self.member = member
        self.bundleID = bundleID
        self.workspace = workspace
        self.pid = pid
        self.processStart = processStart
        self.frame = frame
        self.display = display
        self.title = title
        self.isProvisional = isProvisional
    }

    /// What a capture makes of a window (`WorkspaceState.capturePlace`).
    package enum Kind: Equatable, Sendable {
        /// A waiting place, valid until that observation time.
        case waiting(validUntil: Duration)
        /// A provisional place, its window closed at that observation time.
        case provisional(closedAt: Duration)
    }
}

/// A place as it was just before a window filled it, kept so that window's
/// departure inside its process's restore burst can give it back.
package struct FilledPlace: Equatable, Sendable {
    package var place: WaitingPlace
    /// The place's end of validity before the fill.
    package var validUntil: Duration

    package init(place: WaitingPlace, validUntil: Duration) {
        self.place = place
        self.validUntil = validUntil
    }
}

/// The places' times, by member id, and the places filled in this run.
/// Transient: observation time restarts with every Engine run, so it is
/// never written to the runtime state.
package struct PlaceClock: Equatable, Sendable {
    /// Each waiting place's end of validity.
    package var validUntil: [MemberID: Duration]
    /// Each provisional place's close time.
    package var closedAt: [MemberID: Duration]
    /// The places filled in this run, by the filling window's key. Window
    /// keys are never reused, so an entry whose window is gone matches no
    /// other window.
    package var filled: [WindowKey: FilledPlace]

    package init(
        validUntil: [MemberID: Duration] = [:], closedAt: [MemberID: Duration] = [:],
        filled: [WindowKey: FilledPlace] = [:]
    ) {
        self.validUntil = validUntil
        self.closedAt = closedAt
        self.filled = filled
    }
}
