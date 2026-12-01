/// The rules about the state that must hold after every event (the spec's
/// "Core rules"). Core tests check all of them after every step (SW-23).
package enum Invariant: Equatable, Sendable, CaseIterable {
    /// 1. Every value of `desk.shown`, `desk.previous` and `desk.returning` names an existing workspace.
    ///    After launch `desk.shown` has exactly one key per connected display, when there is a main
    ///    display, and no key otherwise. No `desk.returning` key is a connected display. Every
    ///    `desk.held` key is a connected display that shows that workspace, a gone display's
    ///    `returning` one.
    case deskRefersToExistingWorkspaces
    /// 2. Every tracked window is a member of exactly one workspace, and every member points at a tracked window.
    case everyWindowInExactlyOneWorkspace
    /// 3. Every member has a placement in its workspace's arrangement for the current display configuration.
    case everyMemberPlaced
    /// 4. In the normal and building views, a tracked window is shown exactly when its workspace is
    ///    shown on some display, and then its display is that one; windows left alone are exempt. It
    ///    holds while koko runs: after `quit` (the clean-shutdown flag set) every window is shown. It
    ///    waits while a desk re-assert is pending (`WorkspaceState.isDeskReassertPending`): a display
    ///    change seen with the button down hides a workspace before its windows are parked.
    case deskShowsTheActiveWorkspace
    /// 5. In the showingAll view, no window is parked.
    case showAllParksNothing
    /// 6. Last shown frames and free placements have their centre on a known display.
    case framesOnAKnownDisplay
    /// 7. Workspace numbers are unique and between 1 and 9.
    case numbersUniqueAndInRange
    /// 8. Every tracked window's display is a connected display.
    case windowsOnAConnectedDisplay
    /// 9. No workspace is shown on two displays: the values of `desk.shown` are distinct.
    case noWorkspaceShownTwice
    /// 10. `desk.buildDisplay` is set exactly when the view is building, and it names a connected display.
    case buildDisplayWhileBuilding
    /// 11. Every workspace has 1 to 9 variants and `activeVariant` names one of them. Variant names are
    ///     trimmed, not blank and unique ignoring case. No variant, in any configuration, places a member
    ///     the workspace does not have; what it remembers of a member that crossed out, or of a waiting
    ///     place's member (`Arrangement.remembered`), is not a placement.
    case variantsWellFormed
    /// 12. In every arrangement of every workspace (every variant, every configuration), each key of
    ///     `seats` is a zone of that arrangement's layout, no list is empty, and an app appears at most
    ///     once across the arrangement's lists.
    case seatsInTheLayout
    /// 13. Every waiting place, waiting or provisional, names an existing workspace, and its member id is
    ///     no workspace's member and no other place's. Every id in the `remembered` of every arrangement
    ///     of every workspace (every variant, every configuration) is a member or a place's member
    ///     somewhere. Saved arrangements are not checked: they keep ids that have left, by design.
    case waitingPlacesWellFormed
}
