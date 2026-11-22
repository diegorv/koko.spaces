extension WorkspaceState {
    /// Tracks `candidate` as a shown window on `main` and makes it a member of
    /// the active workspace with a free placement where it is now; nothing
    /// moves. Returns its new window key, nil without an active workspace.
    @discardableResult
    mutating func joinActiveWorkspace(_ candidate: WindowCandidate, of app: ObservedApp, on main: Display)
        -> WindowKey?
    {
        guard let index = workspaces.firstIndex(where: { $0.id == shownOnMainDisplay }) else { return nil }
        let key = nextIDs.mintWindowKey()
        windows[key] = TrackedWindow(
            key: key,
            binding: LiveBinding(pid: app.pid, processStart: app.processStart, windowID: candidate.windowID),
            fingerprint: Fingerprint(app: app.bundleID, title: candidate.title.flatMap { $0.isEmpty ? nil : $0 }),
            display: main.id, visibility: .shown(frame: candidate.frame), isLeftAlone: candidate.isLeftAlone)
        let member = Member(id: nextIDs.mintMemberID(), app: app.bundleID, window: key, fingerprint: nil)
        workspaces[index].members[member.id] = member
        workspaces[index].arrangements[currentConfiguration, default: Arrangement(zoneLayouts: [:], placements: [:])]
            .placements[member.id] = .free(frame: candidate.frame, display: main.id)
        return key
    }

    /// Stops tracking the window: it leaves every workspace, with its
    /// placements, and is no longer anyone's most recently focused member
    /// nor in the focus history.
    /// MVP 01 always forgets a closed window (`ClosedAppPolicy` is not read yet).
    mutating func forgetWindow(_ key: WindowKey) {
        windows[key] = nil
        for index in workspaces.indices {
            for member in workspaces[index].members.values where member.window == key {
                workspaces[index].members[member.id] = nil
                for configuration in workspaces[index].arrangements.keys {
                    workspaces[index].arrangements[configuration]?.placements[member.id] = nil
                }
                if workspaces[index].lastFocused == member.id { workspaces[index].lastFocused = nil }
                focusHistory.removeAll { $0 == member.id }
            }
        }
    }
}
