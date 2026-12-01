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
    /// delete's display: the workspace's members join `into` (nil: its
    /// delete destination, `deleteDestination(of:on:)`), keeping their member
    /// ids and getting back what it remembers of them (`Workspace.recall`),
    /// with free placements at their last shown frames (their frames, when
    /// shown) on their own displays, and the workspace is removed with its
    /// waiting places, which `into` does not take (`dropPlace`). The delete
    /// is refused when `deleteDestination` is nil, whatever `into` is, and
    /// when `into` is the workspace itself or does not exist.
    ///
    /// Deleting a hidden workspace re-asserts every display: into the
    /// workspace a display shows, its members are restored there, at their
    /// last shown frames mapped into it when they were last shown on another
    /// display; into a hidden one they stay parked. During show all they
    /// are shown already, and only those on another display than the one
    /// showing `into` are restored, at once, onto it.
    ///
    /// Deleting the workspace a display shows switches that display alone to
    /// its delete destination, with the restores and parks of a switch there:
    /// its members, already on screen, stay when they joined that
    /// destination, are parked when they joined a hidden workspace, and go to
    /// the display that shows the one they joined. When that display is
    /// `display` the switch focuses as a switch does; otherwise nothing is
    /// focused and the focused display stays (owner answer 12).
    ///
    /// No display keeps the deleted workspace as its `previous` or
    /// `returning` one (invariant 1). A refused delete changes nothing.
    mutating func delete(_ workspace: WorkspaceID, into: WorkspaceID?, on display: DisplayID) -> [Effect] {
        guard let shownNext = deleteDestination(of: workspace, on: display) else { return [] }
        let destination = into ?? shownNext
        guard destination != workspace,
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
        dropPlaces(ownedBy: workspace)
        workspaces.remove(at: index)

        let effects: [Effect]
        if let shownOn = desk.shown.first(where: { $0.value == workspace })?.key {
            if shownOn == display {
                effects = switchTo(shownNext, on: shownOn)
            } else {
                let focused = focusedDisplay
                effects = switchDesk(to: shownNext, on: shownOn).moves
                focusedDisplay = focused
            }
        } else if desk.view == .showingAll {
            let showing = desk.shown.first { $0.value == destination }?.key
            let onto = displays.first { $0.id == showing }
            effects = onto.map { onto in moved.compactMap { bringOnto(onto, $0) } } ?? []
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
