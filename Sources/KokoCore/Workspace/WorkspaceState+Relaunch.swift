import Foundation

extension WorkspaceState {
    /// How far an observed process start may drift from the recorded one, in
    /// seconds, for the live binding to still match.
    package static let processStartTolerance = 0.5

    /// Whether a launch from this persisted state resumes it: a damaged
    /// state without its active workspace is no state to resume, and the
    /// launch starts fresh (`firstLaunch`).
    package var isResumable: Bool {
        guard let main = mainDisplay else { return false }
        return shownWorkspace(on: main.id) != nil
    }

    /// The `launched(persisted, …)` rows of the spec's "Core rules": the
    /// persisted workspaces, numbers, names, zone layouts and desk are kept,
    /// and the variants of settings.json are read back
    /// (`adoptVariantDefinitions`) once the displays are adopted, so the
    /// active variant they remove still has an arrangement in the current
    /// configuration to map its members from. A workspace the file lists with
    /// no variants is repaired first, with the default variant a new
    /// workspace gets, since every rule below reads its arrangements.
    ///
    /// In the same boot session a window record is re-matched by live
    /// binding: its pid is running with a process start within
    /// `processStartTolerance`, and CoreGraphics lists its window id for that
    /// pid, so a not-answering app keeps its windows. In another boot session
    /// no binding is valid. An unmatched record becomes a waiting place when
    /// it comes from another boot session or its process is gone, and is
    /// forgotten when its app has no bundle id or, in the same boot, its
    /// process runs without listing it (`leavePlaceAtLaunch`). The
    /// provisional places loaded are settled: in another boot session each
    /// becomes waiting, in the same boot one whose process is gone becomes
    /// waiting and one whose process runs is dropped. Every place is then
    /// valid until `WaitingPlaceSettings.validity` after the launch
    /// observation's time (`settlePlacesAtLaunch`). A process with a
    /// re-matched record gets no restore burst (`withholdRestoreBursts`).
    /// The `observed` rule then starts the burst of each other process that
    /// has a new window then, refreshes the matched windows, has the
    /// unknown managed windows fill the waiting places of their apps
    /// (`fillPlaces`), those whose centre is on no display included, and
    /// has the others on a display join the workspace shown there, under
    /// new member ids.
    ///
    /// Then the desk resumes (ADR-0005), after a crash and after a quit
    /// alike: a matched window is taken as shown on the display CoreGraphics
    /// lists it centred on, and as parked when that is no connected display.
    /// No window changes workspace (owner answer 10, 2026-11-21): the
    /// relaunch's observation crosses none, and a shown member found on a
    /// display other than the one showing its workspace is restored onto
    /// that display at its placement there. Every connected display is
    /// re-asserted, so only windows out of place get an effect: those, and
    /// the windows of hidden workspaces that `quit` put back on screen,
    /// which are parked again. Displays changed while koko was stopped are
    /// adopted as any display change is (`adoptDisplays`): the workspace of
    /// one that is gone waits as its `returning` workspace, its windows
    /// still members and parked, and comes back when it is plugged in.
    /// Every workspace is then arranged by its first variant
    /// (`activateVariant`): the shown ones' windows are restored to its
    /// placements before any park, and a hidden one's next switch restores
    /// them there. No window goes to its app's seat for joining here, and
    /// that variant change gathers nothing. Every display is re-asserted with
    /// the filled windows the activations did not restore among the windows
    /// it restores, so a filled window of a shown workspace goes to its
    /// placement on the display that shows it, and one of a hidden workspace
    /// is parked, a filled window that opened off every display at its own
    /// display's park point. Unknown windows centred on no display that
    /// filled no place are rescued, and
    /// shown windows over the bar are moved below it (`keepBelowBar`). The
    /// effects end with one announcement of the fills (`fillLine`), when
    /// any window filled a place.
    mutating func relaunch(
        from persisted: WorkspaceState, observation: Observation, bootSession: BootSessionID,
        variants: [Int: [VariantDefinition]] = [:]
    ) -> [Effect] {
        let isSameBoot = persisted.bootSession == bootSession
        let padding = accordionPadding
        let placeSettings = waitingPlaceSettings
        let followsDisplay = pointerFollowsDisplay
        self = persisted
        accordionPadding = padding
        waitingPlaceSettings = placeSettings
        pointerFollowsDisplay = followsDisplay
        // A damaged or hand-edited file can list no variants, and every rule
        // reads the arrangements through the active one.
        var repaired: Set<WorkspaceID> = []
        for index in workspaces.indices where workspaces[index].variants.isEmpty {
            let saved = workspaces[index]
            let fresh = Workspace(
                id: saved.id, number: saved.number, name: saved.name,
                arrangements: [currentConfiguration: mintDefaultArrangement()])
            workspaces[index].variants = fresh.variants
            workspaces[index].activeVariant = fresh.activeVariant
            repaired.insert(saved.id)
        }
        self.bootSession = bootSession
        cleanShutdown = false
        drag = .idle
        eligibility = Eligibility()
        restoreBursts = RestoreBursts()
        firstSightings = [:]
        focusHistory = []
        focusedWindow = nil
        focusedDisplay = nil
        desktopClickDisplay = nil
        namePrompt = nil
        // The Engine sends the settings' rules after the launch: none applies to it.
        appRules = []
        // Show all is temporary: a relaunch resumes the active workspace.
        if desk.view == .showingAll { desk.view = .normal }
        // A file written before the build display existed names none; one
        // naming a display that is gone ends build mode in `adoptDisplays`.
        if desk.view == .building, desk.buildDisplay == nil { desk.view = .normal }
        // A damaged or hand-edited file can name one outside build mode.
        if desk.view != .building { desk.buildDisplay = nil }

        func isLive(_ binding: LiveBinding) -> Bool {
            guard let app = observation.apps.first(where: { $0.pid == binding.pid }),
                abs(app.processStart - binding.processStart) <= Self.processStartTolerance
            else { return false }
            return observation.windowList.contains { $0.pid == binding.pid && $0.windowID == binding.windowID }
        }
        // Before the drop below, which takes away the records that did not re-match.
        withholdRestoreBursts(
            at: observation,
            reMatched: Set(windows.values.filter { isSameBoot && isLive($0.binding) }.map(\.binding.pid)))
        for window in windows.values.sorted(by: { $0.key.rawValue < $1.key.rawValue })
        where !(isSameBoot && isLive(window.binding)) {
            leavePlaceAtLaunch(for: window.key, isSameBoot: isSameBoot, observation: observation)
        }
        settlePlacesAtLaunch(isSameBoot: isSameBoot, observation: observation)
        // The re-parks `observe` returns are left to `assertDesk`, which
        // parks every shown window out of place; so is a desk re-assert
        // pending on the left mouse button.
        let fills = observeFilling(observation, allowsCrossings: false, seatsNewcomers: false).fills
        // `observe` ignores a locked or display-less observation, and an
        // unchanged display set skips `adoptDisplays`: the state's own
        // displays still each need a workspace (a state written when only
        // the main display had one).
        assignWorkspacesToDisplays()
        isDeskReassertPending = false
        takeVisibilities(from: observation)
        let adopted = adoptVariantDefinitions(variants, savedIn: persisted.currentConfiguration)
        // A relaunch starts every workspace on its first variant, the
        // default, and one whose variants settings.json changed on it too. A
        // repaired workspace kept its persisted members, so its first variant
        // must place them even when settings changed nothing.
        var activations: [Effect] = []
        for index in workspaces.indices {
            let id = workspaces[index].id
            guard workspaces[index].activeVariant != 0 || adopted.keys.contains(id) || repaired.contains(id)
            else { continue }
            activations += activateVariant(0, ofWorkspaceAt: index, outgoing: adopted[id] ?? nil)
        }
        // A display resized while koko was stopped now has mapped placements, but
        // observe's moves did not run. Apply those placements to re-matched members
        // after the first variant is selected. Its own restores already place them.
        // A filled window is restored once: by its activation, else here.
        var restored: Set<WindowKey> = []
        for case .restore(let key, _, _) in activations { restored.insert(key) }
        let remaining = Set(persisted.windows.keys).subtracting(restored)
        let filled = Set(fills.map(\.window)).subtracting(restored)
        // A filled stray is parked from where it opened (`takeVisibilities`),
        // and `assertDesk` parks no window already parked: one of a hidden
        // workspace that opened partly on a display would stay there.
        let strayParks = fills.compactMap { fill -> Effect? in
            guard isHidden(fill.workspace), let main = mainDisplay, let window = windows[fill.window],
                case .parked = window.visibility
            else { return nil }
            return .park(
                window: fill.window, binding: window.binding,
                position: parkPosition(of: window, on: parkingDisplay(of: window, main: main)))
        }
        let rescued = rescue(observation)
        let assertion = displays.flatMap { display in
            let resized = persisted.displays.contains {
                $0.id == display.id && $0.frame.rect.size != display.frame.rect.size
            }
            return assertDesk(on: display, restoringShown: (resized ? remaining : []).union(filled))
        }
        let moves = activations + rescued + assertion + strayParks
        // Named once the desk is settled, so " (hidden)" matches it.
        let announcement = fillLine(fills).map { [Effect.announce($0)] } ?? []
        // After the moves, which put their windows below the bar already;
        // restores come first in a batch.
        return keepBelowBar(beingMoved: []) + moves + announcement
    }

    /// Sets each tracked window's visibility from where CoreGraphics lists
    /// it: centred on a connected display is shown there, and that display
    /// becomes its display; anywhere else is parked from the frame koko last
    /// showed it at. A window left alone keeps its visibility, as a switch
    /// leaves it in place. The displays are the ones the state knows, so both
    /// frames stay on a known display (invariant 6) even when the displays
    /// changed while koko was stopped.
    private mutating func takeVisibilities(from observation: Observation) {
        guard mainDisplay != nil, !observation.displays.isEmpty else { return }
        for entry in observation.windowList {
            guard
                let window = windows.values.first(where: {
                    $0.binding.pid == entry.pid && $0.binding.windowID == entry.windowID
                }), !window.isLeftAlone
            else { continue }
            let display = displays.first { $0.frame.rect.contains(entry.bounds.center) }
            switch (window.visibility, display) {
            case (.shown(let frame), nil):
                windows[window.key]?.visibility = .parked(lastShown: frame)
            case (.parked, let display?):
                windows[window.key]?.visibility = .shown(frame: entry.bounds)
                windows[window.key]?.display = display.id
            case (.shown, let display?):
                windows[window.key]?.display = display.id
            case (.parked, nil):
                break
            }
        }
    }

    /// The rescue of every `launched` row, and of `observed` once the
    /// observed rule has run: a managed window koko does not track that is
    /// off every observed display is centred on the main display's visible
    /// frame (one taller than it is shortened to fit below the bar,
    /// `Display.keptBelowBar`), joins
    /// the workspace shown there and is restored there. Apps
    /// that restore window positions, after a reboot or when reopened while
    /// koko runs, would otherwise reopen at the park point for good. At
    /// launch a window is off every display when its centre is on none;
    /// `whileRunning`, only when it lies on no display at all
    /// (`liesOnNoDisplay`), so a window the user pushed partly past a
    /// display's edge stays where it is. `whileRunning`, a window whose app
    /// the main display's workspace seats goes to that zone instead
    /// (`seatNewcomer`). Other windows, and windows left alone (a native
    /// fullscreen window must not be moved), get no effect.
    mutating func rescue(_ observation: Observation, whileRunning: Bool = false) -> [Effect] {
        guard let main = mainDisplay, !observation.displays.isEmpty else { return [] }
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
                rescued.frame = Self.rescueFrame(of: candidate.frame, on: main)
                guard let key = joinWorkspace(shownOn: main, rescued, of: app), let window = windows[key] else {
                    continue
                }
                let seated = whileRunning ? seatNewcomer(key, on: main) : []
                restores +=
                    seated.isEmpty ? [.restore(window: key, binding: window.binding, frame: rescued.frame)] : seated
            }
        }
        return restores
    }

    /// Where `rescue` puts a window of `size`'s width and height: centred on
    /// `main`'s visible frame, shortened to fit below the bar when taller
    /// (`Display.keptBelowBar`).
    static func rescueFrame(of size: Frame, on main: Display) -> Frame {
        let visible = main.visibleFrame
        return main.keptBelowBar(
            Frame(
                x: visible.x + (visible.width - size.width) / 2, y: visible.y + (visible.height - size.height) / 2,
                width: size.width, height: size.height))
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

    /// The `quit` rule: first, when the active profile already has a saved
    /// arrangement for the connected combination and the desk has a window,
    /// it is replaced as `saveArrangement(at:)` replaces it, so it records
    /// the desk as koko keeps it, not the frames the restores give; a
    /// combination never saved stays unsaved. Then every parked window, left
    /// alone or not, is restored to its last shown frame, so nothing is
    /// stranded if koko is not started again. The clean-shutdown flag is set
    /// and the desk is kept, so the next launch resumes it and parks the rest
    /// again. Before the first launch there is nothing to keep.
    mutating func quit(at time: Date) -> [Effect] {
        guard isLaunched else { return [] }
        if savedArrangement != nil, !windows.isEmpty { _ = saveArrangement(at: time) }
        cleanShutdown = true
        return restoreEveryParkedWindow()
    }
}
