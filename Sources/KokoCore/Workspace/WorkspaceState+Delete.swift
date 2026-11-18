extension WorkspaceState {
    /// The workspace that takes `workspace`'s windows when it is deleted:
    /// the active one, or, when `workspace` is the active one, `previous`,
    /// else the lowest-numbered other workspace (unnumbered ones last). Nil
    /// when `workspace` is the only one (OQ-5) or does not exist, which
    /// refuses the delete. Nil too for `previous` while the name prompt is
    /// open: Cancel switches back to `previous`, so it must stay.
    package func deleteDestination(of workspace: WorkspaceID) -> WorkspaceID? {
        guard let active = desk.active, workspaces.count > 1, workspaces.contains(where: { $0.id == workspace })
        else { return nil }
        guard workspace == active else { return namePrompt != nil && workspace == desk.previous ? nil : active }
        if let previous = desk.previous, previous != workspace { return previous }
        return workspaces.filter { $0.id != workspace }
            .min { ($0.number ?? .max, $0.id.rawValue) < ($1.number ?? .max, $1.id.rawValue) }?.id
    }

    /// The `delete` rule (the spec's "Core rules"): the workspace's members
    /// join its delete destination, keeping their member ids, with free
    /// placements at their last shown frames (their frames, when shown), and
    /// the workspace is removed. Deleting another workspace restores its
    /// members where they were last shown; during show all they are shown
    /// already. Deleting the active one switches to the destination, with
    /// the effects of a switch, and its members, already on screen, stay.
    /// `previous` is nil whenever it was the deleted workspace (invariant 1).
    /// A refused delete changes nothing.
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
                .free(frame: frame, display: main.id)
        }
        workspaces.remove(at: index)

        guard workspace != desk.active else {
            let effects = switchTo(destination)
            desk.previous = nil
            return effects
        }
        if desk.previous == workspace { desk.previous = nil }
        return desk.view == .showingAll ? [] : assertDesk()
    }
}
