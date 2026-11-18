/// What the menu bar label and the menu show: a pure projection of the state,
/// tested like the reducer and rendered by the app.
package struct StatusMenuModel: Equatable, Sendable {
    /// One workspace in the menu.
    package struct WorkspaceRow: Hashable, Sendable {
        package let id: WorkspaceID
        package let title: String
        /// The active workspace has a checkmark.
        package let isChecked: Bool
        package let number: Int?

        package init(id: WorkspaceID, title: String, isChecked: Bool, number: Int?) {
            self.id = id
            self.title = title
            self.isChecked = isChecked
            self.number = number
        }

        /// The key pressed with ⌃⌥⌘ to switch to this workspace, or nil for an
        /// unnumbered one. Workspace numbers are 1...9, so the key is one digit.
        package var shortcutKey: Character? { number.flatMap { String($0).first } }

        /// The hotkey that switches to this workspace, or nil for an unnumbered one.
        package var shortcut: String? { shortcutKey.map { "⌃⌥⌘\($0)" } }
    }

    /// One entry in the menu, in the order it is drawn.
    package enum Item: Hashable, Sendable {
        case workspace(WorkspaceRow)
        case quit
    }

    /// The longest label the menu bar shows before shortening it, so the notch
    /// never hides the icon (story 15).
    package static let labelLimit = 12

    /// The active workspace's name, shortened past `labelLimit` characters.
    package let label: String
    /// The workspaces by number, then creation, unnumbered ones last; then Quit.
    package let items: [Item]

    package init(state: WorkspaceState) {
        let name = state.activeWorkspace?.name ?? ""
        label = name.count > Self.labelLimit ? name.prefix(Self.labelLimit - 1) + "…" : name

        let ordered = state.workspaces.sorted {
            ($0.number ?? Int.max, $0.id.rawValue) < ($1.number ?? Int.max, $1.id.rawValue)
        }
        items =
            ordered.map {
                .workspace(
                    WorkspaceRow(id: $0.id, title: $0.name, isChecked: $0.id == state.desk.active, number: $0.number))
            } + [.quit]
    }
}
