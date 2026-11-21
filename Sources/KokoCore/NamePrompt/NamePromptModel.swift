/// What the name prompt shows: a projection of the state, tested like the
/// reducer and rendered by the app. It asks for a new workspace's name from
/// `newWorkspace` until it is confirmed or cancelled, and otherwise for a new
/// name for the workspace the Engine is renaming (Rename…), or for the name
/// of the template the Engine is saving (Save as template…).
package struct NamePromptModel: Equatable, Sendable {
    /// What confirming the prompt does.
    package enum Kind: Equatable, Sendable {
        /// Names the new workspace; Cancel discards it.
        case newWorkspace
        /// Renames the workspace; Cancel only closes the prompt.
        case rename
        /// Saves the workspace's zones under the name; Cancel only closes the prompt.
        case saveTemplate
    }

    /// The workspace that confirming renames, or whose zones it saves.
    package let workspace: WorkspaceID
    /// The pre-filled text, selected when the prompt opens: the workspace's name.
    package let text: String
    package let kind: Kind

    /// True for a new workspace, whose Cancel discards it.
    package var isNewWorkspace: Bool { kind == .newWorkspace }

    /// Nil while no new workspace asks for its name, `renaming` is nil or
    /// names no workspace, and no template is being named for the active
    /// workspace. A new workspace's prompt wins over a rename, and a rename
    /// over a template's name.
    package init?(_ state: WorkspaceState, renaming: WorkspaceID? = nil, isNamingTemplate: Bool = false) {
        let kind: Kind
        let id: WorkspaceID?
        if let prompt = state.namePrompt {
            (kind, id) = (.newWorkspace, prompt)
        } else if let renaming, state.workspaces.contains(where: { $0.id == renaming }) {
            (kind, id) = (.rename, renaming)
        } else if isNamingTemplate {
            (kind, id) = (.saveTemplate, state.desk.active)
        } else {
            return nil
        }
        guard let workspace = state.workspaces.first(where: { $0.id == id }) else { return nil }
        self.workspace = workspace.id
        text = workspace.name
        self.kind = kind
    }
}
