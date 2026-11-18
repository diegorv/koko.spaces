extension WorkspaceState {
    /// How far an observed process start may drift from the recorded one, in
    /// seconds, for the live binding to still match.
    package static let processStartTolerance = 0.5

    /// The `launched(persisted, …)` rows of the spec's "Core rules": the
    /// persisted workspaces, numbers, names, zone layouts and desk are kept.
    ///
    /// In the same boot session a window record is re-matched by live
    /// binding: its pid is running with a process start within
    /// `processStartTolerance`, and CoreGraphics lists its window id for that
    /// pid, so a not-answering app keeps its windows. In another boot session
    /// no binding is valid. Unmatched records are forgotten (MVP 01), and the
    /// `observed` rule then refreshes the matched windows and has the unknown
    /// managed main-display windows join the active workspace.
    ///
    /// Then the desk resumes (ADR-0005), after a crash and after a quit
    /// alike: a matched window is taken as shown when CoreGraphics lists it
    /// centred on the main display and as parked otherwise, so only windows
    /// out of place get an effect. Unknown windows centred on no display are
    /// rescued.
    mutating func relaunch(
        from persisted: WorkspaceState, observation: Observation, bootSession: BootSessionID
    ) -> [Effect] {
        let isSameBoot = persisted.bootSession == bootSession
        self = persisted
        self.bootSession = bootSession
        cleanShutdown = false
        drag = .idle
        eligibility = Eligibility()
        focusHistory = []
        namePrompt = nil

        func isLive(_ binding: LiveBinding) -> Bool {
            guard let app = observation.apps.first(where: { $0.pid == binding.pid }),
                abs(app.processStart - binding.processStart) <= Self.processStartTolerance
            else { return false }
            return observation.windowList.contains { $0.pid == binding.pid && $0.windowID == binding.windowID }
        }
        for window in windows.values.sorted(by: { $0.key.rawValue < $1.key.rawValue })
        where !(isSameBoot && isLive(window.binding)) {
            forgetWindow(window.key)
        }
        // The re-parks `observe` returns are left to `assertDesk`, which
        // parks every shown window out of place.
        _ = observe(observation)
        takeVisibilities(from: observation)
        return rescue(observation) + assertDesk()
    }

    /// Sets each tracked window's visibility from where CoreGraphics lists
    /// it: centred on the main display is shown there, anywhere else is
    /// parked from the frame koko last showed it at. A window left alone
    /// keeps its visibility, as a switch leaves it in place. The main display is the
    /// one the state knows, so both frames stay on a known display
    /// (invariant 6) even when the displays changed while koko was stopped.
    private mutating func takeVisibilities(from observation: Observation) {
        guard let main = mainDisplay, !observation.displays.isEmpty else { return }
        for entry in observation.windowList {
            guard
                let window = windows.values.first(where: {
                    $0.binding.pid == entry.pid && $0.binding.windowID == entry.windowID
                }), !window.isLeftAlone
            else { continue }
            let isOnMain = main.frame.rect.contains(entry.bounds.center)
            switch (window.visibility, isOnMain) {
            case (.shown(let frame), false):
                windows[window.key]?.visibility = .parked(lastShown: frame)
            case (.parked, true):
                windows[window.key]?.visibility = .shown(frame: entry.bounds)
            case (.shown, true), (.parked, false):
                break
            }
        }
    }

    /// The rescue of every `launched` row: a managed window koko does not
    /// track whose centre is on no observed display is centred on the main
    /// display's visible frame, joins the active workspace there and is
    /// restored there. Apps that restore window positions after a reboot
    /// would otherwise reopen at the park point for good. Windows on a
    /// display, and windows left alone (a native fullscreen window must not
    /// be moved), get no effect.
    mutating func rescue(_ observation: Observation) -> [Effect] {
        guard let main = mainDisplay, !observation.displays.isEmpty else { return [] }
        let visible = main.visibleFrame
        var restores: [Effect] = []
        for app in observation.apps {
            guard case .answered(let candidates) = app.answer else { continue }
            for candidate in candidates {
                let isTracked = windows.values.contains {
                    $0.binding.pid == app.pid && $0.binding.windowID == candidate.windowID
                }
                let centre = candidate.frame.center
                guard !isTracked, !candidate.isLeftAlone,
                    !observation.displays.contains(where: { $0.frame.rect.contains(centre) }),
                    eligibility.isManaged(candidate, of: app, at: observation.time)
                else { continue }
                var rescued = candidate
                rescued.frame = Frame(
                    x: visible.x + (visible.width - candidate.frame.width) / 2,
                    y: visible.y + (visible.height - candidate.frame.height) / 2,
                    width: candidate.frame.width, height: candidate.frame.height)
                guard let key = joinActiveWorkspace(rescued, of: app, on: main), let window = windows[key] else {
                    continue
                }
                restores.append(.restore(window: key, binding: window.binding, frame: rescued.frame))
            }
        }
        return restores
    }

    /// The `quit` rule: every parked window, left alone or not, is restored
    /// to its last shown frame, so nothing is stranded if koko is not started
    /// again. The clean-shutdown flag is set and the desk is kept, so the next
    /// launch resumes it and parks the rest again. Before the first launch
    /// there is nothing to keep.
    mutating func quit() -> [Effect] {
        guard desk.active != nil else { return [] }
        cleanShutdown = true
        var restores: [Effect] = []
        for key in windows.keys.sorted(by: { $0.rawValue < $1.rawValue }) {
            guard let window = windows[key], case .parked(let lastShown) = window.visibility else { continue }
            windows[key]?.visibility = .shown(frame: lastShown)
            restores.append(.restore(window: key, binding: window.binding, frame: lastShown))
        }
        return restores
    }
}
