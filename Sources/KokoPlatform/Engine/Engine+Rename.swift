import KokoCore

extension Engine {
    /// Rename…: opens the name prompt for the active workspace, pre-filled
    /// with its name, in place of an open template prompt; does nothing
    /// while no workspace is active. The main display's workspace, not the
    /// focused display's, until MVP 03 Issue 11.
    package func openRename() {
        guard let main = state.mainDisplay, let active = state.desk.shown[main.id] else { return }
        isNamingTemplate = false
        renamingTemplate = nil
        renaming = active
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
