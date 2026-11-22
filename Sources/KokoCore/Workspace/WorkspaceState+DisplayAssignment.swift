extension WorkspaceState {
    /// Gives every connected display without a `shown` entry a workspace,
    /// in the order of `displays` (main first): its `returning` workspace
    /// when that exists, is hidden and has no members; else the
    /// lowest-numbered hidden workspace with no members; else a new empty
    /// one, minted as ⌃⌥⌘N mints it. A display that shows a workspace again
    /// loses its `returning` entry. With no main display nothing changes:
    /// the desk waits for one (`adoptDisplays`).
    package mutating func assignWorkspacesToDisplays() {
        guard mainDisplay != nil else { return }
        for display in displays where desk.shown[display.id] == nil {
            let returning = desk.returning[display.id].flatMap { id in workspaces.first { $0.id == id } }
            if let returning, isHidden(returning.id), returning.members.isEmpty {
                desk.shown[display.id] = returning.id
            } else if let empty = lowestHiddenWorkspace(where: { $0.members.isEmpty }) {
                desk.shown[display.id] = empty
            } else {
                desk.shown[display.id] = mintWorkspace()
            }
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
