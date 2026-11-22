import KokoCore

extension Engine {
    /// Rename…: opens the name prompt for the workspace shown on the target
    /// display (the focused display, else the main one), pre-filled with
    /// its name, in place of an open template prompt; does nothing while
    /// that display shows no workspace. Opening the status menu is a
    /// mouse-down in one display's menu bar, so from the menu this is the
    /// workspace of the display whose menu bar was clicked.
    package func openRename() {
        guard let target = state.targetWorkspace else { return }
        isNamingTemplate = false
        renamingTemplate = nil
        renaming = target.id
    }

    /// Sends the typed name as a rename of the workspace being renamed and
    /// closes the prompt; does nothing while no rename prompt is open.
    package func confirmRename(to name: String) {
        guard let workspace = renaming else { return }
        send(.rename(workspace, to: name))
        renaming = nil
    }

    /// Closes the rename prompt without renaming anything.
    package func cancelRename() {
        renaming = nil
    }
}
