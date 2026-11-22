/// What the build-mode panel shows: a projection of the state, tested like
/// the reducer and rendered by the app. Nil outside build mode and while the
/// name prompt is open, so the panel shows while the desk is being built,
/// once the new workspace has its name.
package struct BuildModePanelModel: Equatable, Sendable {
    /// The workspace being built, which the name field renames.
    package let workspace: WorkspaceID
    package let name: String
    package let number: Int?
    /// The build display, the one the template picker changes.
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
    /// The names of the variants of the workspace `display` shows, in order.
    package let variants: [String]
    /// The index in `variants` of the active one, drawn filled.
    package let activeVariant: Int
    /// "New variant…" is enabled only below nine variants.
    package let canAddVariant: Bool
    /// A variant's "Delete…" is enabled only while there is another one.
    package let canDeleteVariant: Bool

    /// `userTemplates` are your own, from the settings, listed after the
    /// built-in ones. The panel shows the workspace on the build display.
    package init?(_ state: WorkspaceState, userTemplates: [Template] = []) {
        guard state.desk.view == .building, state.namePrompt == nil, let build = state.desk.buildDisplay,
            let workspace = state.shownWorkspace(on: build)
        else { return nil }
        let rects = state.activeZonesOnBuildDisplay
        self.workspace = workspace.id
        name = workspace.name
        number = workspace.number
        display = build
        templates = BuiltInTemplates.all + userTemplates
        current = templates.firstIndex { $0.zones == rects }
        canDelete = state.workspaces.count > state.displays.count
        canSaveTemplate = !(rects ?? []).isEmpty
        variants = workspace.variants.map(\.name)
        activeVariant = workspace.activeVariant
        canAddVariant = workspace.variants.count < Workspace.maximumVariants
        canDeleteVariant = workspace.variants.count > 1
    }

    /// True when the template at `index` in `templates` is one of yours,
    /// which can be renamed and overwritten; a built-in one never is.
    package func isYours(_ index: Int) -> Bool {
        index >= BuiltInTemplates.all.count && templates.indices.contains(index)
    }
}
