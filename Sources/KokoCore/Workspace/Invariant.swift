/// The rules about the state that must hold after every event (the spec's
/// "Core rules"). Core tests check all of them after every step (SW-23).
package enum Invariant: Equatable, Sendable, CaseIterable {
    /// 1. Every value of `desk.shown`, `desk.previous` and `desk.returning` names an existing workspace.
    ///    After launch `desk.shown` has exactly one key per connected display, when there is a main
    ///    display, and no key otherwise. No `desk.returning` key is a connected display.
    case deskRefersToExistingWorkspaces
    /// 2. Every tracked window is a member of exactly one workspace, and every member points at a tracked window.
    case everyWindowInExactlyOneWorkspace
    /// 3. Every member has a placement in its workspace's arrangement for the current display configuration.
    case everyMemberPlaced
    /// 4. In the normal and building views, the active workspace's members are shown and every other
    ///    tracked window is parked; windows left alone are exempt. It holds while koko runs: after `quit`
    ///    (the clean-shutdown flag set) every window is shown.
    case deskShowsTheActiveWorkspace
    /// 5. In the showingAll view, no window is parked.
    case showAllParksNothing
    /// 6. Last shown frames and free placements have their centre on a known display.
    case framesOnAKnownDisplay
    /// 7. Workspace numbers are unique and between 1 and 9.
    case numbersUniqueAndInRange
    /// 8. Every tracked window's display is the main display.
    case windowsOnTheMainDisplay
    /// 9. No workspace is shown on two displays: the values of `desk.shown` are distinct.
    case noWorkspaceShownTwice
    /// 10. A workspace shown on a display other than the main display has no members: windows there
    ///     are not tracked yet. Temporary, until they are.
    case otherDisplaysShowEmptyWorkspaces
}
