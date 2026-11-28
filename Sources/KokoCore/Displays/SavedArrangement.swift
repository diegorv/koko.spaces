/// The desk `koko arrangement save` saved for one profile and one monitor
/// combination (`WorkspaceState.combination`): the workspace each slot
/// showed, and each workspace's arrangement there. It changes only by
/// another save (`.scratch/display-profiles/spec.md`).
package struct SavedArrangement: Codable, Equatable, Sendable {
    /// The workspace each slot showed, by slot (an unclassified display by its key).
    package var shown: [String: WorkspaceID]
    /// The display each slot was at the save: the placements name it, and
    /// an apply moves them to the display that has the slot then.
    package var displays: [String: DisplayID]
    /// Every workspace at the save, in the state's order.
    package var workspaces: [SavedWorkspace]

    package init(shown: [String: WorkspaceID], displays: [String: DisplayID], workspaces: [SavedWorkspace]) {
        self.shown = shown
        self.displays = displays
        self.workspaces = workspaces
    }
}
