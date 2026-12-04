extension WorkspaceState {
    /// Tracks `candidate` as a shown window on `display` and makes it a
    /// member of the workspace shown there, with a free placement on that
    /// display where it is now; nothing moves. Returns its new window key,
    /// nil when the display shows no workspace.
    @discardableResult
    mutating func joinWorkspace(shownOn display: Display, _ candidate: WindowCandidate, of app: ObservedApp)
        -> WindowKey?
    {
        guard let index = workspaces.firstIndex(where: { $0.id == desk.shown[display.id] }) else { return nil }
        return joinWorkspace(at: index, on: display, candidate, of: app)
    }

    /// Tracks `candidate` as a shown window on `display` and makes it a
    /// member of the workspace at `index`, shown there or not, with a free
    /// placement on that display where it is now; nothing moves. The member
    /// takes the id `member` when given (a window filling a waiting place),
    /// else a new one, and the window is then recorded as joined without a
    /// place in its process's restore burst (`RestoreBursts.join`). Returns
    /// its new window key.
    mutating func joinWorkspace(
        at index: Int, on display: Display, _ candidate: WindowCandidate, of app: ObservedApp,
        reusing member: MemberID? = nil
    ) -> WindowKey {
        let key = nextIDs.mintWindowKey()
        let binding = LiveBinding(pid: app.pid, processStart: app.processStart, windowID: candidate.windowID)
        windows[key] = TrackedWindow(
            key: key, binding: binding,
            fingerprint: Fingerprint(app: app.bundleID, title: candidate.title.flatMap { $0.isEmpty ? nil : $0 }),
            display: display.id, visibility: .shown(frame: candidate.frame), isLeftAlone: candidate.isLeftAlone)
        admit(key, of: app.bundleID, at: index, frame: candidate.frame, display: display.id, reusing: member)
        if member == nil { restoreBursts.join(key, of: RestoreBursts.Key(binding), to: workspaces[index].id) }
        return key
    }

    /// The extended give-back's move of the tracked window `key` from the
    /// workspace at `source` into `place`, whose workspace is at `target`:
    /// its member leaves `source`, every workspace forgets that member's
    /// placements, and it is no longer anyone's most recently focused member
    /// nor in the focus history. The window keeps its key and display and
    /// joins `target` with the place's member id and a free placement at its
    /// frame (its last shown one when parked), then gets back the placements
    /// `target` remembers for that member (`Workspace.recall`). Nothing moves.
    mutating func moveWindow(_ key: WindowKey, from source: Int, into place: WaitingPlace, at target: Int) {
        guard let window = windows[key], let old = workspaces[source].members.values.first(where: { $0.window == key })
        else { return }
        workspaces[source].members[old.id] = nil
        for index in workspaces.indices { workspaces[index].forgetPlacements(of: old.id) }
        if workspaces[source].lastFocused == old.id { workspaces[source].lastFocused = nil }
        focusHistory.removeAll { $0 == old.id }
        let frame =
            switch window.visibility {
            case .shown(let frame): frame
            case .parked(let lastShown): lastShown
            }
        admit(key, of: old.app, at: target, frame: frame, display: window.display, reusing: place.member)
        workspaces[target].recall(place.member)
    }

    /// Makes the window `key` of `app` a member of the workspace at `index`,
    /// with the id `member` when given, else a new one, and a free placement
    /// at `frame` on `display` in the current configuration.
    private mutating func admit(
        _ key: WindowKey, of app: BundleID, at index: Int, frame: Frame, display: DisplayID, reusing member: MemberID?
    ) {
        let joined = Member(id: member ?? nextIDs.mintMemberID(), app: app, window: key)
        workspaces[index].members[joined.id] = joined
        workspaces[index].arrangements[currentConfiguration, default: Arrangement(zoneLayout: nil, placements: [:])]
            .placements[joined.id] = .free(frame: frame, display: display)
    }

    enum SourcePlacements {
        case forget
        case rememberOthers
        case rememberAll
    }

    /// Moves the member `id` from the workspace at `source` to the one at
    /// `target`, keeping its member id: a send forgets its source placements, a crossing remembers the
    /// other arrangements, and a gather remembers all its source arrangements. `source` no longer remembers it as
    /// its most recently focused member. In `target` it gets back what
    /// `target` remembers of it (`Workspace.recall`), and it is placed at
    /// `placement` in `target`'s current configuration, in its active
    /// variant (the others place it when they are activated). Its window
    /// takes `display` as its display: the destination of a crossing, the
    /// window's own display for a send, the restoring display for a
    /// bring-in. No seat changes, in either workspace.
    mutating func moveMember(
        _ id: MemberID, from source: Int, to target: Int, placement: Placement, display: DisplayID,
        sourcePlacements: SourcePlacements = .forget
    ) {
        guard let member = workspaces[source].members[id] else { return }
        workspaces[source].members[id] = nil
        switch sourcePlacements {
        case .forget: workspaces[source].forgetPlacements(of: id)
        case .rememberOthers: workspaces[source].remember(id, except: currentConfiguration)
        case .rememberAll: workspaces[source].remember(id)
        }
        if workspaces[source].lastFocused == id { workspaces[source].lastFocused = nil }
        workspaces[target].members[id] = member
        workspaces[target].recall(id)
        workspaces[target].arrangements[currentConfiguration, default: Arrangement(zoneLayout: nil, placements: [:])]
            .placements[id] = placement
        windows[member.window]?.display = display
    }

    /// A shown window now at `frame`, centred on `display`, which is not
    /// its own: it is shown there, out of any park position, and its member
    /// moves to the workspace shown on `display` with a free placement at
    /// `frame` (ADR-0010); the workspace it left keeps its placements in its
    /// other variants and configurations (`moveMember`). During show all a member of a workspace no
    /// display shows keeps its workspace, as does a member of the workspace
    /// `display` already shows: it only takes `display` and the free
    /// placement. A crossing never seats a window and changes no seat.
    /// The focused window keeps the keyboard where it lands: it becomes the
    /// most recently focused member of the workspace it is now a member of
    /// and `display` the focused display, since no activation follows a
    /// move that keeps the same app and window in front (MVP 03 Issue 19).
    /// False, with nothing changed, when the window has no workspace or
    /// `display` shows none.
    @discardableResult
    mutating func cross(_ key: WindowKey, to display: Display, at frame: Frame) -> Bool {
        guard let source = owner(of: key),
            let member = workspaces[source].members.values.first(where: { $0.window == key })?.id,
            let target = workspaces.firstIndex(where: { $0.id == desk.shown[display.id] })
        else { return false }
        windows[key]?.visibility = .shown(frame: frame)
        windows[key]?.parkedTopLeft = nil
        let placement = Placement.free(frame: frame, display: display.id)
        if target == source || (desk.view == .showingAll && isHidden(workspaces[source].id)) {
            let configuration = currentConfiguration
            workspaces[source].arrangements[configuration, default: Arrangement(zoneLayout: nil, placements: [:])]
                .placements[member] = placement
            windows[key]?.display = display.id
        } else {
            moveMember(
                member, from: source, to: target, placement: placement, display: display.id,
                sourcePlacements: .rememberOthers)
        }
        if focusedWindow == key {
            markFocused(key)
            focusedDisplay = display.id
        }
        return true
    }

    /// The index of the workspace `key` is a member of.
    func owner(of key: WindowKey) -> Int? {
        workspaces.firstIndex { $0.members.values.contains { $0.window == key } }
    }

    /// Stops tracking the window: it leaves every workspace, with its
    /// placements in every variant, no workspace it crossed out of
    /// remembers it, and it is no longer anyone's most recently focused
    /// member nor in the focus history. A gone window of an app with a
    /// bundle id leaves a place instead (`leavePlace`, `capturePlace`).
    mutating func forgetWindow(_ key: WindowKey) {
        windows[key] = nil
        for index in workspaces.indices {
            for member in workspaces[index].members.values where member.window == key {
                workspaces[index].members[member.id] = nil
                for other in workspaces.indices { workspaces[other].forgetPlacements(of: member.id) }
                if workspaces[index].lastFocused == member.id { workspaces[index].lastFocused = nil }
                focusHistory.removeAll { $0 == member.id }
            }
        }
    }
}
