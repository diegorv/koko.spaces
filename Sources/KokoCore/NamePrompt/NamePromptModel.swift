/// What the name prompt shows: a projection of the state, tested like the
/// reducer and rendered by the app. It asks for a new workspace's name from
/// `newWorkspace` until it is confirmed or cancelled, and otherwise for a new
/// name for the workspace the app is renaming (Rename… in the menu).
package struct NamePromptModel: Equatable, Sendable {
    /// The workspace that confirming renames.
    package let workspace: WorkspaceID
    /// The pre-filled text, selected when the prompt opens: the workspace's name.
    package let text: String
    /// True for a new workspace, whose Cancel discards it; false for a
    /// rename, whose Cancel only closes the prompt.
    package let isNewWorkspace: Bool

    /// Nil while no new workspace asks for its name and `renaming` is nil or
    /// names no workspace. A new workspace's prompt wins over a rename.
    package init?(_ state: WorkspaceState, renaming: WorkspaceID? = nil) {
        let isNewWorkspace = state.namePrompt != nil
        guard let id = state.namePrompt ?? renaming, let workspace = state.workspaces.first(where: { $0.id == id })
        else { return nil }
        self.workspace = workspace.id
        text = workspace.name
        self.isNewWorkspace = isNewWorkspace
    }
}
