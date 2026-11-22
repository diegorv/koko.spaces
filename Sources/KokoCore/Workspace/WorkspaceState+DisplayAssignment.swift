extension WorkspaceState {
    /// Gives every connected display without a `shown` entry a workspace,
    /// in the order of `displays` (main first). First, each one gets its
    /// `returning` workspace back when that still exists, with or without
    /// members, even when another display shows it: that display then shows
    /// its `previous` workspace when it is hidden, and remembers the one
    /// taken from it as its `previous`, as a switch does. Every display still
    /// without one gets the lowest-numbered hidden workspace with no members,
    /// else a new empty one, minted as ⌃⌥⌘N mints it. A display that shows a
    /// workspace again loses its `returning` entry. With no main display
    /// nothing changes: the desk waits for one (`adoptDisplays`).
    package mutating func assignWorkspacesToDisplays() {
        guard mainDisplay != nil else { return }
        var takenFrom: [DisplayID: WorkspaceID] = [:]
        for display in displays where desk.shown[display.id] == nil {
            guard let returning = desk.returning[display.id], workspaces.contains(where: { $0.id == returning })
            else { continue }
            if let other = desk.shown.first(where: { $0.value == returning })?.key {
                desk.shown[other] = nil
                takenFrom[other] = returning
            }
            desk.shown[display.id] = returning
        }
        for display in displays where desk.shown[display.id] == nil {
            if let taken = takenFrom[display.id] {
                let previous = desk.previous[display.id]
                desk.previous[display.id] = taken
                if let previous, workspaces.contains(where: { $0.id == previous }), isHidden(previous) {
                    desk.shown[display.id] = previous
                    continue
                }
            }
            desk.shown[display.id] = lowestHiddenWorkspace(where: { $0.members.isEmpty }) ?? mintWorkspace()
        }
        for display in desk.shown.keys { desk.returning[display] = nil }
    }

    /// True when no display shows `workspace`.
    func isHidden(_ workspace: WorkspaceID) -> Bool {
        !desk.shown.values.contains(workspace)
    }

    /// The lowest-numbered hidden workspace that passes `isIncluded`;
    /// unnumbered ones come last, in creation order.
    func lowestHiddenWorkspace(where isIncluded: (Workspace) -> Bool = { _ in true }) -> WorkspaceID? {
        workspaces.filter { isHidden($0.id) && isIncluded($0) }
            .min { ($0.number ?? .max, $0.id.rawValue) < ($1.number ?? .max, $1.id.rawValue) }?.id
    }
}
