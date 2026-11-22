/// What the name prompt shows: a projection of the state, tested like the
/// reducer and rendered by the app. It asks for a new workspace's name from
/// `newWorkspace` until it is confirmed or cancelled, and otherwise for a new
/// name for the workspace the Engine is renaming (Rename…), for the name
/// of the template the Engine is saving (Save as template…), or for a new
/// name for the template of yours the Engine is renaming.
package struct NamePromptModel: Equatable, Sendable {
    /// What confirming the prompt does.
    package enum Kind: Equatable, Sendable {
        /// Names the new workspace; Cancel discards it.
        case newWorkspace
        /// Renames the workspace; Cancel only closes the prompt.
        case rename
        /// Saves the workspace's zones under the name; Cancel only closes the prompt.
        case saveTemplate
        /// Renames a template of yours; Cancel only closes the prompt.
        case renameTemplate
    }

    /// The workspace that confirming renames, or whose zones it saves; the
    /// one shown on the build display while a template is renamed.
    package let workspace: WorkspaceID
    /// The pre-filled text, selected when the prompt opens: the workspace's
    /// name, or the name of the template being renamed.
    package let text: String
    package let kind: Kind
    /// The display the prompt is about: the build display for a new
    /// workspace and the template prompts, the target display
    /// (`targetDisplay`) for a rename. The template prompts fall back to the
    /// target display outside build mode, where the Engine never opens them.
    package let display: DisplayID

    /// True for a new workspace, whose Cancel discards it.
    package var isNewWorkspace: Bool { kind == .newWorkspace }

    /// Nil while no new workspace asks for its name, `renaming` is nil or
    /// names no workspace, no template is being named for the workspace on
    /// the build display and `renamingTemplate` is nil, or no display is
    /// known. A new workspace's prompt wins over a rename, a rename over a
    /// template's name, and that over a template's new name.
    package init?(
        _ state: WorkspaceState, renaming: WorkspaceID? = nil, isNamingTemplate: Bool = false,
        renamingTemplate: String? = nil
    ) {
        let build = state.desk.buildDisplay ?? state.targetDisplay
        let kind: Kind
        let id: WorkspaceID?
        let display: DisplayID?
        if let prompt = state.namePrompt {
            (kind, id, display) = (.newWorkspace, prompt, build)
        } else if let renaming, state.workspaces.contains(where: { $0.id == renaming }) {
            (kind, id, display) = (.rename, renaming, state.targetDisplay)
        } else if isNamingTemplate {
            (kind, id, display) = (.saveTemplate, build.flatMap { state.desk.shown[$0] }, build)
        } else if renamingTemplate != nil {
            (kind, id, display) = (.renameTemplate, build.flatMap { state.desk.shown[$0] }, build)
        } else {
            return nil
        }
        guard let workspace = state.workspaces.first(where: { $0.id == id }), let display else { return nil }
        self.workspace = workspace.id
        text = kind == .renameTemplate ? renamingTemplate ?? "" : workspace.name
        self.kind = kind
        self.display = display
    }
}
