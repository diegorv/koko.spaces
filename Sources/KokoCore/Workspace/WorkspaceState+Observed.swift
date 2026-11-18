extension WorkspaceState {
    /// The `observed` rule (the spec's "Core rules"): diffs the observation
    /// against the state. New managed main-display windows join the active
    /// workspace once the left mouse button is up, gone windows and windows
    /// moved to another display leave, a native-tab swap re-binds its window
    /// key (ADR-0004), and titles and left-alone states refresh. It never
    /// returns an effect.
    ///
    /// A locked session, an observation with no display (sleep and wake
    /// glitches) or one before the first launch is ignored entirely.
    mutating func observe(_ observation: Observation) -> [Effect] {
        guard desk.active != nil, !observation.isSessionLocked, !observation.displays.isEmpty else { return [] }

        // A plug, an unplug, a closed lid, another main display, or a known
        // display's frame changing alone (a resolution change). The state
        // keeps the displays it knows, so every frame stays measured against
        // them (invariant 6), and no window leaves for being on another
        // display; remapping onto the new displays is Issue 21's.
        let isSameConfiguration =
            DisplayConfigurationID(displays: observation.displays.map(\.id)) == currentConfiguration
            && observation.displays.first(where: \.isMain)?.id == mainDisplay?.id
            && observation.displays.allSatisfy { observed in
                displays.first(where: { $0.id == observed.id })?.frame == observed.frame
            }
        if isSameConfiguration {
            displays = observation.displays.filter(\.isMain) + observation.displays.filter { !$0.isMain }
        }
        guard let main = mainDisplay else { return [] }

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
        for app in observation.apps {
            guard case .answered(let candidates) = app.answer else { continue }
            for candidate in candidates {
                if let key = tracked[Sighting(pid: app.pid, windowID: candidate.windowID)] {
                    guard !leaving.contains(key) else { continue }
                    if !refresh(
                        key, from: candidate, main: main, observation: observation,
                        isSameConfiguration: isSameConfiguration)
                    {
                        leaving.insert(key)
                    }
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
            _ = refresh(
                goneWindow.key, from: joining[index].candidate, main: main, observation: observation,
                isSameConfiguration: isSameConfiguration)
        }

        for key in leaving.sorted(by: { $0.rawValue < $1.rawValue }) {
            forgetWindow(key)
        }
        // A tab torn out of a browser is a new window while the button is
        // still down; it joins on the first observation after the drop (story 68).
        guard !observation.isLeftMouseDown else { return [] }
        for (index, entry) in joining.enumerated() where !swapped.contains(index) {
            joinActiveWorkspace(entry.candidate, of: entry.app, on: main)
        }
        return []
    }

    /// A window as macOS identifies it now: its app and its CoreGraphics id.
    private struct Sighting: Hashable {
        let pid: Int32
        let windowID: UInt32
    }

    /// Refreshes a tracked window from its app's answer. Returns false when
    /// the window has to leave: it is now centred on another display and the
    /// display configuration is unchanged.
    ///
    /// A parked window keeps its visibility; re-parking one that escaped is
    /// Issue 12's. A shown window's frame follows the answer only while its
    /// centre is on the main display, so a frame on no display is never kept.
    private mutating func refresh(
        _ key: WindowKey, from candidate: WindowCandidate, main: Display, observation: Observation,
        isSameConfiguration: Bool
    ) -> Bool {
        guard var window = windows[key] else { return true }
        defer { windows[key] = window }
        window.isLeftAlone = candidate.isLeftAlone
        if let title = candidate.title, !title.isEmpty { window.fingerprint.title = title }
        guard case .shown = window.visibility else { return true }

        let centre = candidate.frame.center
        if main.frame.rect.contains(centre) {
            window.visibility = .shown(frame: candidate.frame)
            return true
        }
        let isOnAnotherDisplay = observation.displays.contains { !$0.isMain && $0.frame.rect.contains(centre) }
        return !(isSameConfiguration && isOnAnotherDisplay)
    }
}
