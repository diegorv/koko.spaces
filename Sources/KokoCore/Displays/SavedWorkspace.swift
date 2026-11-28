/// One workspace of a saved arrangement: its active variant's arrangement
/// for the combination, which variant that was (its index at the save and
/// its name, by which an apply finds it), and the workspace's name for
/// the HUD line when it is gone.
package struct SavedWorkspace: Codable, Equatable, Sendable {
    package var id: WorkspaceID
    package var name: String
    package var variant: Int
    package var variantName: String
    package var arrangement: Arrangement

    package init(id: WorkspaceID, name: String, variant: Int, variantName: String, arrangement: Arrangement) {
        self.id = id
        self.name = name
        self.variant = variant
        self.variantName = variantName
        self.arrangement = arrangement
    }
}
