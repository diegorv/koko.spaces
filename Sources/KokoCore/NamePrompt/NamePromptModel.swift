/// What the name prompt shows: a projection of the state, tested like the
/// reducer and rendered by the app. Nil while no prompt is open, so the
/// prompt shows exactly from `newWorkspace` until it is confirmed or cancelled.
package struct NamePromptModel: Equatable, Sendable {
    /// The new workspace, which confirming renames.
    package let workspace: WorkspaceID
    /// The pre-filled text, selected when the prompt opens: the workspace's name.
    package let text: String

    package init?(_ state: WorkspaceState) {
        guard let id = state.namePrompt, let workspace = state.workspaces.first(where: { $0.id == id }) else {
            return nil
        }
        self.workspace = workspace.id
        text = workspace.name
    }
}
