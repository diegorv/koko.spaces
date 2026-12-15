extension WorkspaceState {
    /// Turns the tracked window `key` into a place of `kind`. It does what
    /// `forgetWindow` does: the window is no longer tracked, its member
    /// leaves its workspace, `lastFocused` and `focusHistory` drop it, and
    /// every other workspace forgets its placements (its crossing memories).
    /// The owner workspace instead moves every placement of every variant
    /// and configuration into `remembered` (`Workspace.remember`). The place
    /// keeps the shown frame, or `lastShown` for a parked window, the
    /// window's display and its last non-empty title.
    package mutating func capturePlace(of key: WindowKey, as kind: WaitingPlace.Kind) {
        guard let (window, owner, member) = release(key) else { return }
        let frame =
            switch window.visibility {
            case .shown(let frame): frame
            case .parked(let lastShown): lastShown
            }
        let isProvisional: Bool
        switch kind {
        case .waiting(let validUntil):
            isProvisional = false
            placeClock.validUntil[member.id] = validUntil
        case .provisional(let closedAt):
            isProvisional = true
            placeClock.closedAt[member.id] = closedAt
        }
        waitingPlaces.append(
            WaitingPlace(
                member: member.id, bundleID: member.app, workspace: workspaces[owner].id, pid: window.binding.pid,
                processStart: window.binding.processStart, frame: frame, display: window.display,
                title: window.fingerprint.title, isProvisional: isProvisional))
    }

    /// Capture's first step, shared with the give-back: the window `key` is
    /// no longer tracked, its member leaves its workspace, every other
    /// workspace forgets its placements, the owner remembers them all
    /// (`Workspace.remember`), and `lastFocused` and `focusHistory` drop it.
    /// Returns the window, the owner's index and the member; nil, once the
    /// window is forgotten (`forgetWindow`), when it has no member.
    private mutating func release(_ key: WindowKey) -> (TrackedWindow, Int, Member)? {
        guard let window = windows[key], let owner = owner(of: key),
            let member = workspaces[owner].members.values.first(where: { $0.window == key })
        else {
            forgetWindow(key)
            return nil
        }
        windows[key] = nil
        workspaces[owner].members[member.id] = nil
        for other in workspaces.indices where other != owner { workspaces[other].forgetPlacements(of: member.id) }
        workspaces[owner].remember(member.id)
        if workspaces[owner].lastFocused == member.id { workspaces[owner].lastFocused = nil }
        focusHistory.removeAll { $0 == member.id }
        return (window, owner, member)
    }

    /// A place a gone window gave back (`leavePlace`), and the process of
    /// that window, for the extended give-back (`moveIntoReturnedPlaces`).
    struct GivenBack {
        let place: MemberID
        let process: RestoreBursts.Key
    }

    /// Whether the process `pid` started at `processStart` has ended: no app
    /// of `observation`, whatever its answer, has that pid with a start
    /// within `processStartTolerance`. A start of 0 means the kernel no
    /// longer knows the pid, so that process has ended. A running pid with
    /// no app in `observation` is an app koko no longer reads, such as
    /// Tailscale turned back into a menu-bar app: it has not ended, though
    /// its start cannot be checked.
    static func isProcessGone(pid: Int32, processStart: Double, in observation: Observation) -> Bool {
        if !observation.apps.contains(where: { $0.pid == pid }) {
            return !observation.runningPIDs.contains(pid)
        }
        return !observation.apps.contains {
            $0.pid == pid && $0.processStart != 0 && abs($0.processStart - processStart) <= processStartTolerance
        }
    }

    /// Removes the place of `member` and its clock entries, and forgets its
    /// placements in every workspace: every path that drops a place does.
    mutating func dropPlace(_ member: MemberID) {
        removePlace(member)
        for index in workspaces.indices { workspaces[index].forgetPlacements(of: member) }
    }

    /// Removes the place of `member` and its clock entries but keeps its
    /// placements: a fill removes the place this way, since the member is
    /// back.
    mutating func removePlace(_ member: MemberID) {
        waitingPlaces.removeAll { $0.member == member }
        placeClock.validUntil[member] = nil
        placeClock.closedAt[member] = nil
    }

    /// Drops every place `workspace` owns, before the workspace goes.
    mutating func dropPlaces(ownedBy workspace: WorkspaceID) {
        for place in waitingPlaces where place.workspace == workspace { dropPlace(place.member) }
    }

    /// A gone window that no native-tab swap explains: a window of an app
    /// with no bundle id is forgotten; one that filled a place in this run
    /// (`placeClock.filled`) gives the place back when its process still
    /// runs, its process's restore burst is open at this observation's time
    /// (`isRestoreBurstOpen`) and it is still the place's member in the
    /// place's workspace (`giveBack`); any other whose process is gone
    /// becomes a waiting place, valid for `WaitingPlaceSettings.validity`
    /// from this observation; one whose process still runs becomes a
    /// provisional place closed now. A filled window's departure before its
    /// place's validity passes is recorded in its burst
    /// (`RestoreBursts.depart`), and its copy goes. Returns the place given
    /// back, if any.
    @discardableResult
    mutating func leavePlace(for key: WindowKey, in observation: Observation) -> GivenBack? {
        guard let window = windows[key] else { return nil }
        let time = observation.time
        if let copy = placeClock.filled[key] {
            let process = RestoreBursts.Key(window.binding)
            // Read while the window is still tracked, so it still holds the burst open.
            let isGivenBack =
                !Self.isProcessGone(pid: process.pid, processStart: process.processStart, in: observation)
                && isRestoreBurstOpen(process, at: time)
                && workspaces.contains { $0.id == copy.place.workspace && $0.members[copy.place.member]?.window == key }
            placeClock.filled[key] = nil
            if time < copy.validUntil { restoreBursts.depart(process, at: time) }
            if isGivenBack {
                giveBack(copy, from: key)
                return GivenBack(place: copy.place.member, process: process)
            }
        }
        if window.fingerprint.app.rawValue.isEmpty {
            forgetWindow(key)
        } else if Self.isProcessGone(
            pid: window.binding.pid, processStart: window.binding.processStart, in: observation)
        {
            capturePlace(of: key, as: .waiting(validUntil: observation.time + waitingPlaceSettings.validity))
        } else {
            capturePlace(of: key, as: .provisional(closedAt: observation.time))
        }
        return nil
    }

    /// The give-back: the window `key` is released as Capture releases it
    /// (`release`), and the place it filled is waiting again exactly as
    /// `copy` kept it, with its old process, last shown frame, display,
    /// title and end of validity.
    private mutating func giveBack(_ copy: FilledPlace, from key: WindowKey) {
        guard release(key) != nil else { return }
        var place = copy.place
        place.isProvisional = false
        waitingPlaces.append(place)
        placeClock.validUntil[place.member] = copy.validUntil
    }

    /// The first two steps of an observation, before gone windows are
    /// captured. Each provisional place is settled: one whose process is
    /// seen running more than `WaitingPlaceSettings.provisionalWindow` after
    /// its close is dropped, one whose process is gone becomes waiting,
    /// valid for `WaitingPlaceSettings.validity` from this observation, and
    /// any other stays provisional. Then the places that were waiting before
    /// this observation and whose validity ends at or before its time are
    /// dropped; a place with no end of validity is kept.
    mutating func settlePlaces(at observation: Observation) {
        let time = observation.time
        let wasWaiting = waitingPlaces.filter { !$0.isProvisional }.map(\.member)
        for place in waitingPlaces where place.isProvisional {
            if Self.isProcessGone(pid: place.pid, processStart: place.processStart, in: observation) {
                makeWaiting(place.member, validUntil: time + waitingPlaceSettings.validity)
            } else if let closedAt = placeClock.closedAt[place.member],
                time - closedAt > waitingPlaceSettings.provisionalWindow
            {
                dropPlace(place.member)
            }
        }
        for member in wasWaiting {
            guard let end = placeClock.validUntil[member], end <= time else { continue }
            dropPlace(member)
        }
    }

    /// The provisional place of `member` becomes waiting until `validUntil`.
    private mutating func makeWaiting(_ member: MemberID, validUntil: Duration) {
        guard let index = waitingPlaces.firstIndex(where: { $0.member == member }) else { return }
        waitingPlaces[index].isProvisional = false
        placeClock.closedAt[member] = nil
        placeClock.validUntil[member] = validUntil
    }

    /// `relaunch`'s handling of a window record that did not re-match by
    /// live binding: a record of an app with no bundle id is forgotten; one
    /// from another boot session becomes a waiting place, with no process
    /// check, since pids repeat across boots; in the same boot, one whose
    /// process is gone becomes a waiting place, and one whose process runs
    /// without listing the window (closed, or swapped for a tab, while koko
    /// was stopped) is forgotten.
    mutating func leavePlaceAtLaunch(for key: WindowKey, isSameBoot: Bool, observation: Observation) {
        guard let window = windows[key] else { return }
        let validUntil = observation.time + waitingPlaceSettings.validity
        if window.fingerprint.app.rawValue.isEmpty {
            forgetWindow(key)
        } else if !isSameBoot
            || Self.isProcessGone(pid: window.binding.pid, processStart: window.binding.processStart, in: observation)
        {
            capturePlace(of: key, as: .waiting(validUntil: validUntil))
        } else {
            forgetWindow(key)
        }
    }

    /// `relaunch`'s settling of the provisional places it loaded: in another
    /// boot session each becomes waiting, with no process check; in the same
    /// boot one whose process is gone becomes waiting and one whose process
    /// runs is dropped. Then every place is valid until
    /// `WaitingPlaceSettings.validity` after the launch observation's time,
    /// whatever its validity before, and the clock holds nothing else.
    mutating func settlePlacesAtLaunch(isSameBoot: Bool, observation: Observation) {
        let validUntil = observation.time + waitingPlaceSettings.validity
        for place in waitingPlaces where place.isProvisional {
            if !isSameBoot || Self.isProcessGone(pid: place.pid, processStart: place.processStart, in: observation) {
                makeWaiting(place.member, validUntil: validUntil)
            } else {
                dropPlace(place.member)
            }
        }
        placeClock = PlaceClock(
            validUntil: Dictionary(waitingPlaces.map { ($0.member, validUntil) }) { first, _ in first })
    }
}
