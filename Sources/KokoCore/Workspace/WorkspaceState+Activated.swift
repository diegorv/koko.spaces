extension WorkspaceState {
    /// The `activated` rule, first branch: when the focused window is a shown
    /// member, it becomes its workspace's most recently focused member and
    /// heads the focus history.
    /// Activating any other window changes nothing yet (the other ⌘Tab
    /// branches are Issue 18's).
    mutating func activate(pid: Int32, focusedWindow: UInt32?) -> [Effect] {
        guard let focusedWindow,
            let window = windows.values.first(where: {
                $0.binding.pid == pid && $0.binding.windowID == focusedWindow
            }),
            case .shown = window.visibility
        else { return [] }
        for index in workspaces.indices {
            if let member = workspaces[index].members.values.first(where: { $0.window == window.key }) {
                workspaces[index].lastFocused = member.id
                focusHistory.removeAll { $0 == member.id }
                focusHistory.insert(member.id, at: 0)
            }
        }
        return []
    }
}
