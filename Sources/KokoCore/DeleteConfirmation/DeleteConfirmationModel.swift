/// What the delete confirmation asks (story 74): a projection of the state,
/// tested like the reducer and shown by the app as an alert. Nil when the
/// core would refuse the delete (`deleteDestination(of:)` is nil), so nothing
/// is asked with one workspace left (OQ-5).
package struct DeleteConfirmationModel: Equatable, Sendable {
    /// The workspace that Delete deletes.
    package let workspace: WorkspaceID
    /// The workspace the alert names as the one its windows move to.
    package let destination: WorkspaceID
    package let message: String
    package let detail: String
    /// The active workspace when the alert opened: the main display's, as
    /// `deleteDestination(of:)` reads it, until MVP 03 Issue 10.
    private let active: WorkspaceID?

    package init?(_ state: WorkspaceState, deleting workspace: WorkspaceID) {
        guard let destination = state.deleteDestination(of: workspace),
            let deleted = state.workspaces.first(where: { $0.id == workspace }),
            let target = state.workspaces.first(where: { $0.id == destination })
        else { return nil }
        self.workspace = workspace
        self.destination = destination
        active = state.mainDisplay.flatMap { state.desk.shown[$0.id] }
        message = "Delete “\(deleted.name)”?"
        // The active workspace's windows are on screen, and during show all
        // every workspace's are; otherwise another one's are parked until the delete.
        detail =
            workspace == active || state.desk.view == .showingAll
            ? "Its windows stay on screen and move to “\(target.name)”."
            : "Its windows come back on screen and move to “\(target.name)”."
    }

    /// True while Delete still does what the alert said. Hotkeys still fire
    /// while the alert is open: after a switch the windows would go
    /// somewhere the alert did not name, and the workspace may be gone.
    package func isCurrent(in state: WorkspaceState) -> Bool {
        state.mainDisplay.flatMap { state.desk.shown[$0.id] } == active
            && state.deleteDestination(of: workspace) == destination
    }
}
