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
        focusedWindow = nil
        namePrompt = nil
        // Show all is temporary: a relaunch resumes the active workspace.
        if desk.view == .showingAll { desk.view = .normal }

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
        // parks every shown window out of place; so is a desk re-assert
        // pending on the left mouse button.
        _ = observe(observation)
        // `observe` ignores a locked or display-less observation, and an
        // unchanged display set skips `adoptDisplays`: the state's own
        // displays still each need a workspace (a state written when only
        // the main display had one).
        assignWorkspacesToDisplays()
        isDeskReassertPending = false
        takeVisibilities(from: observation)
        guard let main = mainDisplay else { return rescue(observation) }
        return rescue(observation) + assertDesk(on: main)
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

    /// The rescue of every `launched` row, and of `observed` once the
    /// observed rule has run: a managed window koko does not track that is
    /// off every observed display is centred on the main display's visible
    /// frame, joins the active workspace there and is restored there. Apps
    /// that restore window positions, after a reboot or when reopened while
    /// koko runs, would otherwise reopen at the park point for good. At
    /// launch a window is off every display when its centre is on none;
    /// `whileRunning`, only when it lies on no display at all
    /// (`liesOnNoDisplay`), so a window the user pushed partly past a
    /// display's edge stays where it is. Other windows, and windows left
    /// alone (a native fullscreen window must not be moved), get no effect.
    mutating func rescue(_ observation: Observation, whileRunning: Bool = false) -> [Effect] {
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
                let isOffEveryDisplay =
                    whileRunning
                    ? Self.liesOnNoDisplay(candidate.frame, among: observation.displays)
                    : !observation.displays.contains(where: { $0.frame.rect.contains(centre) })
                guard !isTracked, !candidate.isLeftAlone, isOffEveryDisplay,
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

    /// Whether a window of `frame` lies on none of `displays`: it overlaps
    /// each by at most a sliver `parkPointTolerance` thick, as a window at
    /// koko's park point does (`ParkingGeometry.parkPoint` leaves one point
    /// inside the display).
    static func liesOnNoDisplay(_ frame: Frame, among displays: [Display]) -> Bool {
        displays.allSatisfy { display in
            let overlap = frame.rect.intersection(display.frame.rect)
            return overlap.isNull || min(overlap.width, overlap.height) <= parkPointTolerance
        }
    }

    /// The `quit` rule: every parked window, left alone or not, is restored
    /// to its last shown frame, so nothing is stranded if koko is not started
    /// again. The clean-shutdown flag is set and the desk is kept, so the next
    /// launch resumes it and parks the rest again. Before the first launch
    /// there is nothing to keep.
    mutating func quit() -> [Effect] {
        guard isLaunched else { return [] }
        cleanShutdown = true
        return restoreEveryParkedWindow()
    }
}
