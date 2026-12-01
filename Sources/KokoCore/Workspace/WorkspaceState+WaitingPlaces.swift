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
        guard let window = windows[key], let owner = owner(of: key),
            let member = workspaces[owner].members.values.first(where: { $0.window == key })
        else {
            forgetWindow(key)
            return
        }
        windows[key] = nil
        workspaces[owner].members[member.id] = nil
        for other in workspaces.indices where other != owner { workspaces[other].forgetPlacements(of: member.id) }
        workspaces[owner].remember(member.id)
        if workspaces[owner].lastFocused == member.id { workspaces[owner].lastFocused = nil }
        focusHistory.removeAll { $0 == member.id }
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

    /// Whether the process `pid` started at `processStart` has ended: no app
    /// of `observation`, whatever its answer, has that pid with a start
    /// within `processStartTolerance`. A start of 0 means the kernel no
    /// longer knows the pid, so that process has ended.
    static func isProcessGone(pid: Int32, processStart: Double, in observation: Observation) -> Bool {
        !observation.apps.contains {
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
    /// with no bundle id is forgotten; one whose process is gone becomes a
    /// waiting place, valid for `WaitingPlaceSettings.validity` from this
    /// observation; one whose process still runs becomes a provisional place
    /// closed now.
    mutating func leavePlace(for key: WindowKey, in observation: Observation) {
        guard let window = windows[key] else { return }
        if window.fingerprint.app.rawValue.isEmpty {
            forgetWindow(key)
        } else if Self.isProcessGone(
            pid: window.binding.pid, processStart: window.binding.processStart, in: observation)
        {
            capturePlace(of: key, as: .waiting(validUntil: observation.time + waitingPlaceSettings.validity))
        } else {
            capturePlace(of: key, as: .provisional(closedAt: observation.time))
        }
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
