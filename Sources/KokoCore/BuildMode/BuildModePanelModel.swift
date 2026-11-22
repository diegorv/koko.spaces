/// What the build-mode panel shows: a projection of the state, tested like
/// the reducer and rendered by the app. Nil outside build mode and while the
/// name prompt is open, so the panel shows while the desk is being built,
/// once the new workspace has its name.
package struct BuildModePanelModel: Equatable, Sendable {
    /// The workspace being built, which the name field renames.
    package let workspace: WorkspaceID
    package let name: String
    package let number: Int?
    /// The main display, the one the template picker changes (MVP 01).
    package let display: DisplayID
    /// The built-in templates, then your own, in the order the picker lists them.
    package let templates: [Template]
    /// The index in `templates` of the one the zone layout of the workspace
    /// `display` shows equals, zone for zone; nil when it equals none. The
    /// first such one wins, so a template of yours with a built-in's zones
    /// never shows as current: the built-in does.
    package let current: Int?
    /// "Delete workspace…" is enabled only while there are more workspaces
    /// than connected displays (OQ-5).
    package let canDelete: Bool
    /// "Save as template…", and overwriting one of yours, are enabled only
    /// while the workspace `display` shows has zones to save.
    package let canSaveTemplate: Bool

    /// `userTemplates` are your own, from the settings, listed after the
    /// built-in ones. The panel shows the main display's workspace, not the
    /// focused display's, until MVP 03 Issue 14.
    package init?(_ state: WorkspaceState, userTemplates: [Template] = []) {
        guard state.desk.view == .building, state.namePrompt == nil, let main = state.mainDisplay,
            let workspace = state.shownWorkspace(on: main.id)
        else { return nil }
        let rects = state.activeZonesOnMainDisplay
        self.workspace = workspace.id
        name = workspace.name
        number = workspace.number
        display = main.id
        templates = BuiltInTemplates.all + userTemplates
        current = templates.firstIndex { $0.zones == rects }
        canDelete = state.workspaces.count > state.displays.count
        canSaveTemplate = !(rects ?? []).isEmpty
    }

    /// True when the template at `index` in `templates` is one of yours,
    /// which can be renamed and overwritten; a built-in one never is.
    package func isYours(_ index: Int) -> Bool {
        index >= BuiltInTemplates.all.count && templates.indices.contains(index)
    }
}
