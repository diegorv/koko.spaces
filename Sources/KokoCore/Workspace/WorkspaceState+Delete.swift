extension WorkspaceState {
    /// The workspace that takes `workspace`'s windows when it is deleted:
    /// the one shown on the main display (not the focused display, until MVP
    /// 03 Issue 10), or, when it is `workspace`, the
    /// main display's `previous` if no display shows it, else the
    /// lowest-numbered hidden workspace (unnumbered ones last). Nil, which
    /// refuses the delete, while there are no more workspaces than
    /// connected displays (OQ-5), for a workspace shown on another display
    /// or one that does not exist. Nil too for `previous` while the name
    /// prompt is open: Cancel switches back to `previous`, so it must stay.
    package func deleteDestination(of workspace: WorkspaceID) -> WorkspaceID? {
        guard let main = mainDisplay?.id, let active = desk.shown[main], workspaces.count > displays.count,
            workspaces.contains(where: { $0.id == workspace })
        else { return nil }
        guard workspace == active else {
            guard isHidden(workspace) else { return nil }
            return namePrompt != nil && workspace == desk.previous[main] ? nil : active
        }
        if let previous = desk.previous[main], previous != workspace, isHidden(previous) { return previous }
        return lowestHiddenWorkspace()
    }

    /// The `delete` rule (the spec's "Core rules"): the workspace's members
    /// join its delete destination, keeping their member ids, with free
    /// placements at their last shown frames (their frames, when shown) on
    /// their own displays, and the workspace is removed. Deleting another
    /// workspace restores its members where they were last shown, mapped onto
    /// the display that shows the destination; during show all they are shown
    /// already. Deleting the active one switches to the destination, with
    /// the effects of a switch on the main display, and its members, already
    /// on screen, stay.
    /// No display keeps the deleted workspace as its `previous` or
    /// `returning` one (invariant 1). A refused delete changes nothing.
    mutating func delete(_ workspace: WorkspaceID) -> [Effect] {
        guard let main = mainDisplay, let destination = deleteDestination(of: workspace),
            let index = workspaces.firstIndex(where: { $0.id == workspace }),
            let target = workspaces.firstIndex(where: { $0.id == destination })
        else { return [] }
        let empty = Arrangement(zoneLayouts: [:], placements: [:])
        for member in workspaces[index].members.values {
            guard let key = member.window, let window = windows[key] else { continue }
            let frame =
                switch window.visibility {
                case .shown(let frame): frame
                case .parked(let lastShown): lastShown
                }
            workspaces[target].members[member.id] = member
            workspaces[target].arrangements[currentConfiguration, default: empty].placements[member.id] =
                .free(frame: frame, display: window.display)
        }
        workspaces.remove(at: index)

        let effects: [Effect]
        if workspace == desk.shown[main.id] {
            effects = switchTo(destination, on: main.id)
        } else {
            effects = desk.view == .showingAll ? [] : reassertEveryDisplay()
        }
        desk.previous = desk.previous.filter { $0.value != workspace }
        desk.returning = desk.returning.filter { $0.value != workspace }
        return effects
    }
}
