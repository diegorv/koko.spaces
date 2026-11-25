extension WorkspaceState {
    /// The workspace that takes `workspace`'s windows when it is deleted
    /// from `display`, the delete's display. For a workspace a display
    /// shows, that display's `previous` if no display shows it, else the
    /// lowest-numbered hidden workspace (unnumbered ones last), never one
    /// another display shows. For a hidden workspace, the one `display`
    /// shows. Nil, which refuses the delete, while there are no more
    /// workspaces than connected displays (OQ-5), for a workspace that does
    /// not exist, or when `display` shows nothing. While the name prompt is
    /// open, the build display's `previous` is never deleted and never the
    /// destination for another display: Cancel switches the build display
    /// back to it, so it must stay hidden. Nil when it is the only hidden
    /// workspace left for another display.
    package func deleteDestination(of workspace: WorkspaceID, on display: DisplayID) -> WorkspaceID? {
        guard let here = desk.shown[display], workspaces.count > displays.count,
            workspaces.contains(where: { $0.id == workspace })
        else { return nil }
        let cancelDestination = namePrompt == nil ? nil : desk.buildDisplay.flatMap { desk.previous[$0] }
        guard let shownOn = desk.shown.first(where: { $0.value == workspace })?.key else {
            return workspace == cancelDestination ? nil : here
        }
        let keep = shownOn == desk.buildDisplay ? nil : cancelDestination
        if let previous = desk.previous[shownOn], previous != workspace, previous != keep, isHidden(previous) {
            return previous
        }
        return lowestHiddenWorkspace(where: { $0.id != keep })
    }

    /// The `delete` rule (the spec's "Core rules"), from `display`, the
    /// delete's display: the workspace's members join its delete
    /// destination, keeping their member ids and getting back what it
    /// remembers of them (`Workspace.recall`), with free placements at their
    /// last shown frames (their frames, when shown) on their own displays,
    /// and the workspace is removed.
    ///
    /// Deleting a hidden workspace restores its members on `display`, at
    /// their last shown frames mapped into it when they were last shown on
    /// another display; during show all they are shown already, and only
    /// those on another display are restored, at once, into `display`.
    ///
    /// Deleting the workspace a display shows switches that display alone to
    /// the destination, with the restores and parks of a switch there, and
    /// its members, already on screen, stay. When that display is `display`
    /// the switch focuses as a switch does; otherwise nothing is focused and
    /// the focused display stays (owner answer 12).
    ///
    /// No display keeps the deleted workspace as its `previous` or
    /// `returning` one (invariant 1). A refused delete changes nothing.
    mutating func delete(_ workspace: WorkspaceID, on display: DisplayID) -> [Effect] {
        guard let here = displays.first(where: { $0.id == display }),
            let destination = deleteDestination(of: workspace, on: display),
            let index = workspaces.firstIndex(where: { $0.id == workspace }),
            let target = workspaces.firstIndex(where: { $0.id == destination })
        else { return [] }
        let empty = Arrangement(zoneLayout: nil, placements: [:])
        let moved = workspaces[index].members.values.compactMap(\.window).sorted { $0.rawValue < $1.rawValue }
        for member in workspaces[index].members.values {
            guard let key = member.window, let window = windows[key] else { continue }
            let frame =
                switch window.visibility {
                case .shown(let frame): frame
                case .parked(let lastShown): lastShown
                }
            workspaces[target].members[member.id] = member
            workspaces[target].recall(member.id)
            workspaces[target].arrangements[currentConfiguration, default: empty].placements[member.id] =
                .free(frame: frame, display: window.display)
        }
        workspaces.remove(at: index)

        let effects: [Effect]
        if let shownOn = desk.shown.first(where: { $0.value == workspace })?.key {
            if shownOn == display {
                effects = switchTo(destination, on: shownOn)
            } else {
                let focused = focusedDisplay
                effects = switchDesk(to: destination, on: shownOn).moves
                focusedDisplay = focused
            }
        } else if desk.view == .showingAll {
            effects = moved.compactMap { bringOnto(here, $0) }
        } else {
            effects = reassertEveryDisplay()
        }
        desk.previous = desk.previous.filter { $0.value != workspace }
        desk.returning = desk.returning.filter { $0.value != workspace }
        return effects
    }

    /// During show all: the shown window `key`, when it is on another
    /// display than `display` and not left alone, is restored onto
    /// `display` at its frame mapped there, which becomes its display.
    private mutating func bringOnto(_ display: Display, _ key: WindowKey) -> Effect? {
        guard let window = windows[key], !window.isLeftAlone, window.display != display.id,
            case .shown(let frame) = window.visibility
        else { return nil }
        let mapped = self.frame(frame, mappedOnto: display)
        windows[key]?.visibility = .shown(frame: mapped)
        windows[key]?.display = display.id
        return .restore(window: key, binding: window.binding, frame: mapped)
    }
}
