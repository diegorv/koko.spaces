import CoreGraphics

extension WorkspaceState {
    /// The `observed` rule (the spec's "Core rules"): diffs the observation
    /// against the state. New managed main-display windows join the active
    /// workspace once the left mouse button is up, gone windows and windows
    /// moved to another display leave unless shown at their own park point
    /// or still being moved by koko, a native-tab swap re-binds its window
    /// key (ADR-0004), and titles and left-alone states refresh. A window
    /// whose left-alone state ends out of place takes the desk with it (see
    /// `followComebacks`). A parked window seen back on the main display is
    /// parked again once the left mouse button is up. Returns the comeback's
    /// restores and parks, then those re-parks, then the comeback's focus.
    /// After a display change the state takes the new displays
    /// (`adoptDisplays`), and once the left mouse button is up the desk
    /// re-assert's restores and parks (`reassertDeskOnNewDisplays`) take the
    /// place of the comeback's.
    ///
    /// A locked session, an observation with no display (sleep and wake
    /// glitches) or one before the first launch is ignored entirely.
    mutating func observe(_ observation: Observation) -> [Effect] {
        guard desk.active != nil, !observation.isSessionLocked, !observation.displays.isEmpty else { return [] }

        // A plug, an unplug, a closed lid, another main display, or a known
        // display's frame changing alone (a resolution change): every frame
        // the state keeps follows the new displays first, no window leaves
        // for being on another display, and the desk is re-asserted on the
        // new main display below.
        let isSameConfiguration =
            DisplayConfigurationID(displays: observation.displays.map(\.id)) == currentConfiguration
            && observation.displays.first(where: \.isMain)?.id == mainDisplay?.id
            && observation.displays.allSatisfy { observed in
                displays.first(where: { $0.id == observed.id })?.frame == observed.frame
            }
        if isSameConfiguration {
            displays = observation.displays.filter(\.isMain) + observation.displays.filter { !$0.isMain }
        } else {
            adoptDisplays(observation.displays)
        }
        guard let main = mainDisplay else { return [] }
        // Until a display change's re-assert has run, the observation counts
        // as one after a change: no window leaves or escapes.
        let isSettled = isSameConfiguration && !isDeskReassertPending

        let wasLeftAlone = windows.values.filter(\.isLeftAlone).map(\.key)
        let listed = Set(observation.windowList.map(\.windowID))
        eligibility.forgetWindows(notListedIn: listed, running: observation.runningPIDs)

        // A tracked window is gone only on CoreGraphics' or the process's word,
        // never because an app's Accessibility answer left it out.
        let gone = windows.values.filter {
            !listed.contains($0.binding.windowID) || !observation.runningPIDs.contains($0.binding.pid)
        }
        var leaving = Set(gone.map(\.key))
        let tracked = Dictionary(
            windows.values.map { (Sighting(pid: $0.binding.pid, windowID: $0.binding.windowID), $0.key) },
            uniquingKeysWith: { first, _ in first })

        var joining: [(app: ObservedApp, candidate: WindowCandidate)] = []
        var escaped: Set<WindowKey> = []
        func record(_ outcome: Refresh, of key: WindowKey) {
            switch outcome {
            case .stays: break
            case .leaves: leaving.insert(key)
            case .escaped: escaped.insert(key)
            }
        }
        for app in observation.apps {
            guard case .answered(let candidates) = app.answer else { continue }
            for candidate in candidates {
                if let key = tracked[Sighting(pid: app.pid, windowID: candidate.windowID)] {
                    guard !leaving.contains(key) else { continue }
                    record(
                        refresh(
                            key, from: candidate, main: main, observation: observation,
                            isSettled: isSettled),
                        of: key)
                } else if eligibility.isManaged(candidate, of: app, at: observation.time),
                    main.frame.rect.contains(candidate.frame.center)
                {
                    joining.append((app, candidate))
                }
            }
        }

        // A native-tab swap: exactly one window of an app gone and exactly one
        // new in the same observation is the same window with a new id.
        let goneByPID = Dictionary(grouping: gone.filter { observation.runningPIDs.contains($0.binding.pid) }) {
            $0.binding.pid
        }
        let joiningByPID = Dictionary(grouping: joining.indices) { joining[$0].app.pid }
        var swapped: Set<Int> = []
        for (pid, goneWindows) in goneByPID {
            guard goneWindows.count == 1, let goneWindow = goneWindows.first, let indices = joiningByPID[pid],
                indices.count == 1, let index = indices.first
            else { continue }
            windows[goneWindow.key]?.binding.windowID = joining[index].candidate.windowID
            leaving.remove(goneWindow.key)
            swapped.insert(index)
            let outcome = refresh(
                goneWindow.key, from: joining[index].candidate, main: main, observation: observation,
                isSettled: isSettled)
            if outcome == .escaped { escaped.insert(goneWindow.key) }
        }

        for key in leaving.sorted(by: { $0.rawValue < $1.rawValue }) {
            forgetWindow(key)
        }
        // Followed whatever the button, since the left-alone states are
        // already refreshed, and before new windows join, so that they join
        // the workspace the desk switches to.
        let comeback = followComebacks(wasLeftAlone.filter { windows[$0]?.isLeftAlone == false })
        // After a display change the re-assert puts every window in place,
        // the comeback's included, once the button is up (story 55); until
        // then it is pending and the comeback's moves stand.
        isDeskReassertPending = !isSettled && observation.isLeftMouseDown
        let moves = isSettled || isDeskReassertPending ? comeback.moves : reassertDeskOnNewDisplays()
        // A tab torn out of a browser is a new window while the button is
        // still down; it joins on the first observation after the drop (story 68).
        // Story 55: nothing is pulled from the user's hand.
        guard !observation.isLeftMouseDown else { return moves + comeback.focus }
        for (index, entry) in joining.enumerated() where !swapped.contains(index) {
            joinActiveWorkspace(entry.candidate, of: entry.app, on: main)
        }
        // A comeback's switch may have restored an escaped window already.
        let reparks = escaped.sorted(by: { $0.rawValue < $1.rawValue }).compactMap { key -> Effect? in
            guard let window = windows[key], case .parked = window.visibility else { return nil }
            return .park(window: key, binding: window.binding, position: parkPosition(of: window, on: main))
        }
        return moves + reparks + comeback.focus
    }

    /// The desk follows windows whose left-alone state just ended (restored
    /// from the Dock, their app unhidden), so that none stays out of place
    /// (invariant 4). A shown member of another workspace, which a switch
    /// left in place while it was left alone, switches the desk to its
    /// workspace and is focused, as ⌘Tab would; with several, the lowest
    /// window key wins and the switch parks the others. Otherwise a parked
    /// member of the active workspace is restored to its placement. Windows
    /// already in place change nothing, and during show all every window is.
    private mutating func followComebacks(_ keys: [WindowKey]) -> (moves: [Effect], focus: [Effect]) {
        guard desk.view != .showingAll else { return ([], []) }
        let active = Set(activeWorkspace?.members.values.compactMap(\.window) ?? [])
        let outOfPlace = keys.sorted(by: { $0.rawValue < $1.rawValue }).filter { key in
            guard let window = windows[key] else { return false }
            let isParked = if case .parked = window.visibility { true } else { false }
            return active.contains(key) == isParked
        }
        if let key = outOfPlace.first(where: { !active.contains($0) }),
            let owner = workspaces.first(where: { $0.members.values.contains { $0.window == key } })
        {
            markFocused(key)
            return switchDesk(to: owner.id)
        }
        return (outOfPlace.isEmpty ? [] : assertDesk(), [])
    }

    /// What an observation means for one tracked window.
    private enum Refresh {
        case stays
        /// It is now centred on another display, with the displays settled,
        /// and not a shown window at its own park point or one koko is still moving.
        case leaves
        /// It is parked, yet centred on the main display again.
        case escaped
    }

    /// A window as macOS identifies it now: its app and its CoreGraphics id.
    private struct Sighting: Hashable {
        let pid: Int32
        let windowID: UInt32
    }

    /// Refreshes a tracked window from its app's answer and says whether it
    /// stays, leaves, or escaped its parked position.
    ///
    /// A parked window keeps its visibility and last shown frame. It escaped
    /// when its centre is on the main display again while it is not left
    /// alone and the displays are settled (unchanged, with no re-assert
    /// pending); one that shows on another display (the OQ-1 limitation) is
    /// not on the main display, so it causes no re-park loop, and after a
    /// display change only the desk re-assert moves windows. A shown window's
    /// frame follows the answer only while its centre is on the main display,
    /// so a frame on no display is never kept, and never while koko is still
    /// moving it (`Observation.windowsBeingMoved`), when it stays whatever its position.
    private mutating func refresh(
        _ key: WindowKey, from candidate: WindowCandidate, main: Display, observation: Observation,
        isSettled: Bool
    ) -> Refresh {
        guard var window = windows[key] else { return .stays }
        defer { windows[key] = window }
        window.isLeftAlone = candidate.isLeftAlone
        if let title = candidate.title, !title.isEmpty { window.fingerprint.title = title }

        let centre = candidate.frame.center
        guard case .shown = window.visibility else {
            let isBackOnScreen = isSettled && !window.isLeftAlone && main.frame.rect.contains(centre)
            return isBackOnScreen ? .escaped : .stays
        }
        // The answer may predate koko's move of this window: its position
        // says nothing yet, so the recorded frame stands.
        if observation.windowsBeingMoved.contains(key) { return .stays }
        if main.frame.rect.contains(centre) {
            window.visibility = .shown(frame: candidate.frame)
            return .stays
        }
        // A restore in flight, or one that failed, leaves the window at its
        // park point, whose centre a display beyond the main display's
        // bottom-right corner can hold; it has not left. Its frame is not adopted.
        if !window.isLeftAlone,
            isAtParkPoint(window, topLeft: CGPoint(x: candidate.frame.x, y: candidate.frame.y), on: main)
        {
            return .stays
        }
        let isOnAnotherDisplay = observation.displays.contains { !$0.isMain && $0.frame.rect.contains(centre) }
        return isSettled && isOnAnotherDisplay ? .leaves : .stays
    }

    /// How far, in points on each axis, an observed top-left may be from a
    /// window's park point and still count as at it. A tuning guess until
    /// parked positions are measured on a real Mac.
    package static let parkPointTolerance: Double = 2

    /// Whether `topLeft` is within `parkPointTolerance` of where `window` is
    /// parked on `main`.
    func isAtParkPoint(_ window: TrackedWindow, topLeft: CGPoint, on main: Display) -> Bool {
        let point = parkPosition(of: window, on: main)
        return abs(topLeft.x - point.x) <= Self.parkPointTolerance
            && abs(topLeft.y - point.y) <= Self.parkPointTolerance
    }

    /// The windows this state holds as shown that `observation` sees at
    /// their own park point: a restore that failed or that the app ignored
    /// left them there. Not those left alone in the observation, nor those
    /// koko is still moving (`Observation.windowsBeingMoved`). Asked of the
    /// state from before the observation, so a window the observation itself
    /// restores, parked until then, is not one. Sorted by key; moves nothing.
    package func windowsLeftAtParkPoint(in observation: Observation) -> [WindowKey] {
        guard !observation.isSessionLocked, !observation.displays.isEmpty, let main = mainDisplay else { return [] }
        let tracked = Dictionary(
            windows.values.map { (Sighting(pid: $0.binding.pid, windowID: $0.binding.windowID), $0) },
            uniquingKeysWith: { first, _ in first })
        var keys: [WindowKey] = []
        for app in observation.apps {
            guard case .answered(let candidates) = app.answer else { continue }
            for candidate in candidates {
                guard let window = tracked[Sighting(pid: app.pid, windowID: candidate.windowID)],
                    case .shown = window.visibility, !candidate.isLeftAlone,
                    !observation.windowsBeingMoved.contains(window.key),
                    isAtParkPoint(window, topLeft: CGPoint(x: candidate.frame.x, y: candidate.frame.y), on: main)
                else { continue }
                keys.append(window.key)
            }
        }
        return keys.sorted { $0.rawValue < $1.rawValue }
    }
}
