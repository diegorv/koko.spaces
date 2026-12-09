extension WorkspaceState {
    /// The `activated` rule (the spec's "Core rules"), for ⌘Tab, a Dock
    /// click or a click on an app, branch by branch:
    /// 1. A shown window becomes its workspace's most recently focused
    ///    member, and nothing moves.
    /// 1a. A parked window of the app whose focused window is now left alone
    ///    (just minimized), or was found closed while it still is the
    ///    focused window (`closedFocus`): macOS handed the app's focus on, so
    ///    nothing switches, and the workspace that window's display shows
    ///    takes the keyboard as after a switch (`focusEffect`), after a close
    ///    on its shown member first in the focus history, koko when it shows
    ///    none.
    /// 2. A parked window whose app has a shown member window in a workspace
    ///    some display shows: that one is focused instead, and nothing moves
    ///    (`shownActiveMember`).
    /// 3. A parked window of a hidden workspace while building: it moves into
    ///    the build display's workspace and is restored there (OQ-2), and the
    ///    HUD names it.
    /// 4. A parked window of another hidden workspace: the target display
    ///    (`targetDisplay`) switches to its workspace and focuses it, wherever
    ///    the window was last shown; a workspace has no home display
    ///    (ADR-0010).
    ///
    /// Each branch makes the window it focuses the focused window, and its
    /// display the focused display: branches 1 and 2 the focused window's,
    /// branch 3 the build display, branches 1a and 4 through the activation
    /// their focus causes.
    ///
    /// An untracked window the app floats over its parked windows (Meet's
    /// picture in picture, `followedParkedWindow`) is taken as an activation
    /// of the parked window it stands for. Any other untracked window changes
    /// nothing but clear the focused window and,
    /// while the readings a click on the bare desktop causes last, focus
    /// that display again (`desktopClickDisplay`). A parked member of a workspace shown on any
    /// display changes nothing:
    /// it is parked only while left alone, and the `observed` rule restores
    /// it once that ends. koko's own focus effects name shown windows, so they take branch
    /// 1 and start no switch; `koko focus` (`focusWindow`) names only shown
    /// windows too. koko's own activation (`activateKoko`) is that
    /// of an app with no tracked window: it starts no switch either.
    mutating func activate(pid: Int32, focusedWindow: UInt32?) -> [Effect] {
        guard let focusedWindow,
            let window = windows.values.first(where: {
                $0.binding.pid == pid && $0.binding.windowID == focusedWindow
            })
        else {
            if let followed = followedParkedWindow(pid: pid, focusedWindow: focusedWindow) {
                let effects = activate(pid: pid, focusedWindow: followed.binding.windowID)
                // The keyboard is in the floating window: a branch that counts
                // on macOS having focused the window it names gets a focus.
                let focuses = effects.contains { if case .focus = $0 { true } else { false } }
                guard self.focusedWindow == followed.key, !focuses, let brought = windows[followed.key] else {
                    return effects
                }
                return effects + [.focus(window: brought.key, binding: brought.binding)]
            }
            // An activation naming no window (Finder with none open, the lock
            // screen) says nothing about the clicked window.
            if let focusedWindow, !unfollowedWindows.contains(focusedWindow) { unfollowedWindows = [] }
            if let focusedWindow, eligibility.isRefusedFloating(pid: pid, windowID: focusedWindow),
                let previous = self.focusedWindow.flatMap({ windows[$0] }), previous.binding.pid == pid
            {
                unfollowedWindows.insert(focusedWindow)
            }
            self.focusedWindow = nil
            if let desktopClickDisplay { focusedDisplay = desktopClickDisplay }
            return []
        }
        unfollowedWindows = []
        guard case .parked(let lastShown) = window.visibility else {
            markFocused(window.key)
            self.focusedWindow = window.key
            focusedDisplay = window.display
            return []
        }
        if let previous = self.focusedWindow.flatMap({ windows[$0] }), previous.key != window.key,
            previous.binding.pid == pid, previous.isLeftAlone
        {
            return focusEffect(on: previous.display)
        }
        if let closed = closedFocus, closed.window == self.focusedWindow, closed.pid == pid {
            // The close cleared the shown workspace's `lastFocused`, so the
            // focus history picks its member instead of the lowest key.
            guard let index = workspaces.firstIndex(where: { $0.id == desk.shown[closed.display] }) else {
                return []
            }
            let focus = focusShownMember(ofWorkspaceAt: index, preferring: focusHistory)
            return focus.isEmpty ? [.activateKoko] : focus
        }
        if let sibling = shownActiveMember(of: pid) {
            markFocused(sibling.key)
            self.focusedWindow = sibling.key
            focusedDisplay = sibling.display
            return [.focus(window: sibling.key, binding: sibling.binding)]
        }
        guard let owner = owner(of: window.key), isHidden(workspaces[owner].id) else { return [] }
        if desk.view == .building {
            return bringIntoActiveWorkspace(window, from: owner, at: lastShown)
        }
        markFocused(window.key)
        self.focusedWindow = window.key
        return targetDisplay.map { switchTo(workspaces[owner].id, on: $0) } ?? []
    }

    /// The `focusWindow` rule (`koko focus`): raise the window `key` and
    /// activate its app when it is tracked, not left alone and shown, else
    /// nothing. It changes no state, which `func` (not `mutating`) keeps
    /// true: macOS can refuse the activation or the raise can fail, so the
    /// focus bookkeeping waits for the `activated` its report causes, which
    /// takes branch 1 as after a click.
    func focusWindow(_ key: WindowKey) -> [Effect] {
        guard let window = windows[key], !window.isLeftAlone, isShown(key) else { return [] }
        return [.focus(window: key, binding: window.binding)]
    }

    /// Whether the window `key` is tracked and shown (`.shown` visibility):
    /// the test `focusWindow` and the CLI's refusal share. During show all a
    /// window of a hidden workspace is shown; while a desk re-assert is
    /// pending, one of a workspace just hidden can still be.
    func isShown(_ key: WindowKey) -> Bool {
        guard case .shown = windows[key]?.visibility else { return false }
        return true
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

    /// The parked window an activation naming the untracked window
    /// `focusedWindow` of `pid` stands for. macOS focuses a floating window
    /// koko refused, such as Meet's picture in picture, when the Dock or ⌘Tab
    /// brings its app forward while the app's other windows are parked.
    /// Only for a window off the normal layer refused for good (a new window
    /// may still join the shown workspace; a dialog or a small window at the
    /// normal layer is not one the app floats over its parked windows), not among
    /// `unfollowedWindows` (a click in it keeps the owner where they are, and
    /// a close or a minimize hands the focus on without an app switch), of
    /// an app with no shown window in a shown workspace. It is the app's parked, not left-alone window of a hidden
    /// workspace first in the focus history, else the one with the lowest
    /// window key; nil when there is none.
    package func followedParkedWindow(pid: Int32, focusedWindow: UInt32?) -> TrackedWindow? {
        guard let focusedWindow, eligibility.isRefusedFloating(pid: pid, windowID: focusedWindow),
            !unfollowedWindows.contains(focusedWindow), shownActiveMember(of: pid) == nil
        else { return nil }
        let parked = windows.values.filter { window in
            guard window.binding.pid == pid, !window.isLeftAlone, case .parked = window.visibility,
                let owner = owner(of: window.key)
            else { return false }
            return isHidden(workspaces[owner].id)
        }
        for member in focusHistory {
            if let key = workspaces.lazy.compactMap({ $0.members[member]?.window }).first,
                let window = parked.first(where: { $0.key == key })
            {
                return window
            }
        }
        return parked.min { $0.key.rawValue < $1.key.rawValue }
    }

    /// A shown window of the app `pid` that is not left alone, in the
    /// workspace the target display shows, else in those the other displays
    /// show, in display order (main first): in the first of them that has
    /// one, the one first in the focus history, else the one with the lowest
    /// window key. Nil when no shown workspace has one.
    private func shownActiveMember(of pid: Int32) -> TrackedWindow? {
        let target = targetDisplay
        let order = (target.map { [$0] } ?? []) + displays.map(\.id).filter { $0 != target }
        for display in order {
            guard let workspace = shownWorkspace(on: display) else { continue }
            var shown: [MemberID: TrackedWindow] = [:]
            for member in workspace.members.values {
                guard let window = windows[member.window], window.binding.pid == pid,
                    !window.isLeftAlone, case .shown = window.visibility
                else { continue }
                shown[member.id] = window
            }
            if let recent = focusHistory.first(where: { shown[$0] != nil }) { return shown[recent] }
            if let lowest = shown.values.min(by: { $0.key.rawValue < $1.key.rawValue }) { return lowest }
        }
        return nil
    }

    /// Branch 3: the member leaves the workspace at `source`, with its
    /// placements, and joins the workspace shown on the build display with
    /// a free placement there at `frame` mapped onto that display
    /// (`frame(_:mappedOnto:)`, for a window last shown on another one), or
    /// in its app's seat there, at its `zoneFrame`, when that workspace seats
    /// it. The window is restored at that frame and the build display becomes its
    /// display, so a later observation keeps its membership. It keeps its
    /// member id, and becomes that workspace's most recently focused member.
    /// The app is already active with this window focused, so no focus is
    /// returned. "<app> brought into <workspace name>" is announced, the app
    /// named by its bundle id (the event carries no app name).
    private mutating func bringIntoActiveWorkspace(_ window: TrackedWindow, from source: Int, at frame: Frame)
        -> [Effect]
    {
        guard let build = displays.first(where: { $0.id == desk.buildDisplay }),
            let target = workspaces.firstIndex(where: { $0.id == desk.shown[build.id] }),
            let member = workspaces[source].members.values.first(where: { $0.window == window.key })
        else { return [] }
        var restored = self.frame(frame, mappedOnto: build)
        let placement =
            seatedZone(of: member.app, inWorkspaceAt: target).map { Placement.zone(id: $0, display: build.id) }
            ?? .free(frame: restored, display: build.id)
        moveMember(member.id, from: source, to: target, placement: placement, display: build.id)
        if case .zone = placement,
            let zoned = self.frame(of: placement, window: window.key, in: workspaces[target], on: build)
        {
            restored = zoned
        }
        windows[window.key]?.visibility = .shown(frame: restored)
        markFocused(window.key)
        focusedWindow = window.key
        focusedDisplay = build.id
        return [
            .restore(window: window.key, binding: window.binding, frame: restored),
            .announce("\(member.app.rawValue) brought into \(workspaces[target].name)"),
        ]
    }
}
