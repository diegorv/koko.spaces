extension WorkspaceState {
    /// Gives every connected display without a `shown` entry a workspace,
    /// in the order of `displays` (main first). First, each one gets its
    /// `returning` workspace back when that still exists, with or without
    /// members, when it is hidden or when the display showing it holds it
    /// (`Desk.held`, the survivor that took it by itself at the unplug):
    /// that display then shows its `previous` workspace when it is hidden,
    /// and remembers the one taken from it as its `previous`, as a switch
    /// does. A returning workspace another display shows without holding
    /// it (the owner switched or moved it there) stays there, and the
    /// display coming back is filled as a workspace move fills the display
    /// it left (`fillerWorkspace(for:excluding:)`), else with a new empty
    /// one. Every display still without one, a monitor that has just
    /// arrived, gets the lowest-numbered hidden workspace whose preferred
    /// slot (`preferredSlots`) is the display's slot, read only when the
    /// active profile has no saved arrangement for the combination (which
    /// then decides, `restoreSavedArrangementOnDisplayChange`); else the
    /// lowest-numbered empty hidden workspace (`isEmpty`); else a new empty
    /// one, minted as ⌃⌥⌘N mints it. No pick is a `returning` workspace:
    /// shown without the owner putting it there or a hold, its display could
    /// not take it back.
    /// A display that shows a workspace again loses its
    /// `returning` entry. With no main display nothing changes: the desk
    /// waits for one (`adoptDisplays`).
    package mutating func assignWorkspacesToDisplays() {
        guard mainDisplay != nil else { return }
        var takenFrom: [DisplayID: WorkspaceID] = [:]
        var keptElsewhere: Set<DisplayID> = []
        let preferred = savedArrangement == nil ? preferredSlots : [:]
        let slots = preferred.isEmpty ? [:] : self.slots
        for display in displays where desk.shown[display.id] == nil {
            guard let returning = desk.returning[display.id], workspaces.contains(where: { $0.id == returning })
            else { continue }
            if let other = desk.shown.first(where: { $0.value == returning })?.key {
                guard desk.held[other] == returning else {
                    keptElsewhere.insert(display.id)
                    continue
                }
                desk.held[other] = nil
                desk.shown[other] = nil
                takenFrom[other] = returning
            }
            desk.shown[display.id] = returning
        }
        for display in displays where desk.shown[display.id] == nil {
            if keptElsewhere.contains(display.id) {
                desk.shown[display.id] = fillerWorkspace(for: display.id) ?? mintWorkspace()
                continue
            }
            if let taken = takenFrom[display.id] {
                let previous = desk.previous[display.id]
                desk.previous[display.id] = taken
                if let previous, workspaces.contains(where: { $0.id == previous }), isHidden(previous) {
                    desk.shown[display.id] = previous
                    continue
                }
            }
            let slot = slots[display.id]
            desk.shown[display.id] =
                lowestHiddenWorkspace(where: { workspace in
                    slot != nil && !isReturning(workspace.id) && workspace.number.flatMap { preferred[$0] } == slot
                })
                ?? lowestHiddenWorkspace(where: { isEmpty($0) && !isReturning($0.id) }) ?? mintWorkspace()
        }
        for display in desk.shown.keys { desk.returning[display] = nil }
        // The build panel belongs to the workspace the survivor was holding.
        // A returning display took it back, so edits there are finished.
        if let build = desk.buildDisplay, takenFrom[build] != nil { endBuildMode() }
    }

    /// The hidden workspace a display left without one by a workspace move
    /// shows (ADR-0014), never `excluded`: the lowest-numbered one whose
    /// preferred display (`preferredDisplays`) is `display`, else the
    /// lowest-numbered empty one (`isEmpty`) that prefers no other connected
    /// display.
    /// Never a `returning` workspace, which its display gets back. Nil when
    /// there is none, for the caller to mint one.
    func fillerWorkspace(for display: DisplayID, excluding excluded: WorkspaceID? = nil) -> WorkspaceID? {
        let connected = Set(displays.map(\.id))
        // Computed from the slots, so once rather than per workspace.
        let preferredDisplays = self.preferredDisplays
        let preferred = { (workspace: Workspace) in workspace.number.flatMap { preferredDisplays[$0] } }
        return lowestHiddenWorkspace(where: { $0.id != excluded && !isReturning($0.id) && preferred($0) == display })
            ?? lowestHiddenWorkspace(where: { workspace in
                guard workspace.id != excluded, !isReturning(workspace.id), isEmpty(workspace)
                else { return false }
                return preferred(workspace).map { $0 == display || !connected.contains($0) } ?? true
            })
    }

    /// True when `workspace` has no members and no place, waiting or
    /// provisional (ADR-0015): no window of it is on the desk or coming
    /// back, so a display may take it.
    func isEmpty(_ workspace: Workspace) -> Bool {
        workspace.members.isEmpty && !waitingPlaces.contains { $0.workspace == workspace.id }
    }

    /// True when `workspace` is a display's `returning` one.
    func isReturning(_ workspace: WorkspaceID) -> Bool {
        desk.returning.values.contains(workspace)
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
