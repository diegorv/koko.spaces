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
    /// The built-in templates, in the order the picker lists them.
    package let templates: [Template]
    /// The index in `templates` of the one the zone layout on `display`
    /// equals, zone for zone; nil when it equals none.
    package let current: Int?
    /// "Delete workspace…" is enabled only while another workspace is left (OQ-5).
    package let canDelete: Bool

    package init?(_ state: WorkspaceState) {
        guard state.desk.view == .building, state.namePrompt == nil, let workspace = state.activeWorkspace,
            let main = state.mainDisplay
        else { return nil }
        let rects = workspace.arrangements[state.currentConfiguration]?.zoneLayouts[main.id]?.zones.map(\.rect)
        self.workspace = workspace.id
        name = workspace.name
        number = workspace.number
        display = main.id
        templates = BuiltInTemplates.all
        current = templates.firstIndex { $0.zones == rects }
        canDelete = state.workspaces.count > 1
    }
}
