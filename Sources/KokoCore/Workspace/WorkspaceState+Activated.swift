extension WorkspaceState {
    /// The `activated` rule (the spec's "Core rules"), for ⌘Tab, a Dock
    /// click or a click on an app, branch by branch:
    /// 1. A shown window becomes its workspace's most recently focused
    ///    member, and nothing moves.
    /// 2. A parked window whose app has a shown member window in the active
    ///    workspace: that one is focused instead, and nothing moves.
    /// 3. A parked window of another workspace while building: it moves into
    ///    the active workspace with a free placement at its last shown frame
    ///    and is restored there (OQ-2).
    /// 4. Otherwise the desk switches to the window's workspace and focuses it.
    ///
    /// Each branch makes the window it focuses the focused window.
    ///
    /// An untracked window changes nothing but clear the focused window, and
    /// a parked member of the active workspace changes nothing: it is parked
    /// only while left alone, and the `observed` rule restores it once that
    /// ends. koko's own focus effects name shown windows, so they take branch
    /// 1 and start no switch. koko's Finder activation names no window: the
    /// activation that follows it, Finder's next one while
    /// `isFinderActivationPending`, takes neither branch 3 nor 4, so a Finder
    /// window parked in another workspace that comes forward moves nothing
    /// and is not the focused window. Another app's activation leaves the
    /// flag set.
    mutating func activate(pid: Int32, focusedWindow: UInt32?) -> [Effect] {
        let isFinder = windows.values.contains { $0.binding.pid == pid && $0.fingerprint.app == .finder }
        let followsFinderActivation = isFinderActivationPending && isFinder
        if isFinder { isFinderActivationPending = false }
        guard let focusedWindow,
            let window = windows.values.first(where: {
                $0.binding.pid == pid && $0.binding.windowID == focusedWindow
            })
        else {
            self.focusedWindow = nil
            return []
        }
        guard case .parked(let lastShown) = window.visibility else {
            markFocused(window.key)
            self.focusedWindow = window.key
            return []
        }
        if let sibling = shownActiveMember(of: pid) {
            markFocused(sibling.key)
            self.focusedWindow = sibling.key
            return [.focus(window: sibling.key, binding: sibling.binding)]
        }
        guard let owner = workspaces.firstIndex(where: { $0.members.values.contains { $0.window == window.key } }),
            workspaces[owner].id != desk.active
        else { return [] }
        if followsFinderActivation {
            self.focusedWindow = nil
            return []
        }
        if desk.view == .building {
            return bringIntoActiveWorkspace(window, from: owner, at: lastShown)
        }
        markFocused(window.key)
        self.focusedWindow = window.key
        return switchTo(workspaces[owner].id)
    }

    /// Makes the window's member its workspace's most recently focused one
    /// and puts it at the head of the focus history.
    mutating func markFocused(_ key: WindowKey) {
        for index in workspaces.indices {
            if let member = workspaces[index].members.values.first(where: { $0.window == key }) {
                workspaces[index].lastFocused = member.id
                focusHistory.removeAll { $0 == member.id }
                focusHistory.insert(member.id, at: 0)
            }
        }
    }

    /// The active workspace's shown window of the app `pid` that is not left
    /// alone, first in the focus history, else the one with the lowest
    /// window key; nil when it has none.
    private func shownActiveMember(of pid: Int32) -> TrackedWindow? {
        guard let workspace = activeWorkspace else { return nil }
        var shown: [MemberID: TrackedWindow] = [:]
        for member in workspace.members.values {
            guard let key = member.window, let window = windows[key], window.binding.pid == pid,
                !window.isLeftAlone, case .shown = window.visibility
            else { continue }
            shown[member.id] = window
        }
        if let recent = focusHistory.first(where: { shown[$0] != nil }) { return shown[recent] }
        return shown.values.min { $0.key.rawValue < $1.key.rawValue }
    }

    /// Branch 3: the member leaves the workspace at `source`, with its
    /// placements, and joins the active one with a free placement at
    /// `frame`, where the window is restored. It keeps its member id, and
    /// becomes the active workspace's most recently focused member. The app
    /// is already active with this window focused, so no focus is returned.
    private mutating func bringIntoActiveWorkspace(_ window: TrackedWindow, from source: Int, at frame: Frame)
        -> [Effect]
    {
        guard let main = mainDisplay, let target = workspaces.firstIndex(where: { $0.id == desk.active }),
            let member = workspaces[source].members.values.first(where: { $0.window == window.key })
        else { return [] }
        workspaces[source].members[member.id] = nil
        for configuration in workspaces[source].arrangements.keys {
            workspaces[source].arrangements[configuration]?.placements[member.id] = nil
        }
        if workspaces[source].lastFocused == member.id { workspaces[source].lastFocused = nil }
        workspaces[target].members[member.id] = member
        workspaces[target].arrangements[currentConfiguration, default: Arrangement(zoneLayouts: [:], placements: [:])]
            .placements[member.id] = .free(frame: frame, display: main.id)
        windows[window.key]?.visibility = .shown(frame: frame)
        markFocused(window.key)
        focusedWindow = window.key
        return [.restore(window: window.key, binding: window.binding, frame: frame)]
    }
}
