/// What the delete confirmation asks (story 74): a projection of the state,
/// tested like the reducer and shown by the app as an alert. Nil when the
/// core would refuse the delete (`deleteDestination(of:on:)` is nil), so
/// nothing is asked while there are no more workspaces than displays (OQ-5).
package struct DeleteConfirmationModel: Equatable, Sendable {
    /// The workspace that Delete deletes.
    package let workspace: WorkspaceID
    /// The workspace the alert names as the one its windows move to.
    package let destination: WorkspaceID
    /// The delete's display: for the alert, the target display when it
    /// opened. The click on Delete focuses the display under it, which must
    /// not change what Delete does.
    package let display: DisplayID
    package let message: String
    package let detail: String
    /// Every display's shown workspace when the alert opened.
    private let shown: [DisplayID: WorkspaceID]

    /// The alert's model: the delete's display is the target display.
    package init?(_ state: WorkspaceState, deleting workspace: WorkspaceID) {
        guard let display = state.targetDisplay else { return nil }
        self.init(state, deleting: workspace, on: display)
    }

    /// The model for a delete from `display`; `koko delete --display` uses
    /// its `detail` as the reply's destination line.
    package init?(_ state: WorkspaceState, deleting workspace: WorkspaceID, on display: DisplayID) {
        guard let destination = state.deleteDestination(of: workspace, on: display),
            let deleted = state.workspaces.first(where: { $0.id == workspace }),
            let target = state.workspaces.first(where: { $0.id == destination })
        else { return nil }
        self.workspace = workspace
        self.destination = destination
        self.display = display
        shown = state.desk.shown
        message = "Delete “\(deleted.name)”?"
        // A shown workspace's windows are on screen, and during show all
        // every workspace's are; otherwise they are parked until the delete.
        detail =
            state.desk.shown.values.contains(workspace) || state.desk.view == .showingAll
            ? "Its windows stay on screen and move to “\(target.name)”."
            : "Its windows come back on screen and move to “\(target.name)”."
    }

    /// True while Delete still does what the alert said. Hotkeys still fire
    /// while the alert is open: after a switch on any display the windows
    /// would go somewhere the alert did not name, and the workspace may be gone.
    package func isCurrent(in state: WorkspaceState) -> Bool {
        state.desk.shown == shown && state.deleteDestination(of: workspace, on: display) == destination
    }
}
