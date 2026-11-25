extension WorkspaceState {
    /// Makes `observed`, which differ from the state's displays (a plug, an
    /// unplug, a closed lid, another main display, or a frame changing
    /// alone), the state's displays. Displays are keyed by id, never by
    /// "main": a closed lid is a lost display and a main-display change in
    /// one observation (ADR-0010). No membership changes.
    ///
    /// The desk: each display that is gone, in the stored order, keeps the
    /// workspace it showed as its `returning` one. Each display still
    /// connected, in the new order (main first), keeps its workspace, except
    /// that one showing a workspace with no members takes the first of those
    /// lost workspaces no display took yet, holds it (`Desk.held`) and
    /// remembers its own as its `previous`, as a switch does. A display that
    /// is gone holds nothing. Every other lost workspace hides, and
    /// the desk re-assert parks its windows. A display that appears is
    /// filled afterwards by `assignWorkspacesToDisplays`, which gives it its
    /// `returning` workspace back when it is hidden or held. A desk that shows nothing yet (a first
    /// launch with no main display) shows the first workspace on the new
    /// main display. When the build display is gone, or it now shows
    /// another workspace (a survivor's empty new workspace takes a lost
    /// one), build mode ends as `setBuildMode(false)` ends it: the prompt
    /// closes and the new workspace is kept, since cancelling could no
    /// longer act on it and the panel would go on with another workspace.
    /// This happens here, not in the desk re-assert, which waits while the
    /// left button is down.
    ///
    /// Frames: every shown frame, last shown frame and free placement
    /// follows the display it is on (`fromOldDisplays`). Every tracked window
    /// forgets where it was seen parked (`TrackedWindow.parkedTopLeft`): the
    /// re-assert parks it again, and its landing or next sighting records
    /// the new point. A window whose display is gone takes the main display
    /// as its display (invariant 8); every other window keeps its own.
    ///
    /// Each arrangement of every variant of each workspace for the new
    /// display configuration [OQ-3]: with the same displays connected (another main display, a
    /// display moved or at another resolution), the current one, its zone
    /// layout and zone placements unchanged and its free frames following
    /// their display. For a configuration seen before, the one stored
    /// there, whose free frames keep the coordinates they were stored in; one
    /// whose centre is not on its own display now is centred on that
    /// display's visible frame, and one whose display is gone on the main
    /// display's. For a configuration not seen yet, one seeded from the
    /// arrangement for the outgoing configuration, the most recently used one
    /// (`seeded`). In the active variant, a member the arrangement does not
    /// place yet (it joined elsewhere) gets a free placement at its window's
    /// frame, on its window's display.
    ///
    /// A focused display that is gone is no longer focused.
    ///
    /// Observed displays with no main display are not adopted.
    mutating func adoptDisplays(_ observed: [Display]) {
        guard let main = observed.first(where: \.isMain) else { return }
        let old = displays
        let oldMain = mainDisplay
        let outgoing = currentConfiguration
        displays = observed.filter(\.isMain) + observed.filter { !$0.isMain }
        let configuration = currentConfiguration
        let connected = Set(displays.map(\.id))
        let gone = old.filter { !connected.contains($0.id) }
        if let focused = focusedDisplay, !connected.contains(focused) { focusedDisplay = nil }
        if let clicked = desktopClickDisplay, !connected.contains(clicked) { desktopClickDisplay = nil }

        let builtBefore = desk.buildDisplay.flatMap { desk.shown[$0] }
        if desk.shown.isEmpty, let first = workspaces.first { desk.shown[main.id] = first.id }
        var lost: [WorkspaceID] = []
        for display in gone {
            desk.held[display.id] = nil
            guard let workspace = desk.shown.removeValue(forKey: display.id) else { continue }
            desk.returning[display.id] = workspace
            lost.append(workspace)
        }
        for display in displays where !lost.isEmpty {
            guard let own = desk.shown[display.id], workspaces.first(where: { $0.id == own })?.members.isEmpty == true
            else { continue }
            desk.previous[display.id] = own
            desk.shown[display.id] = lost.removeFirst()
            desk.held[display.id] = desk.shown[display.id]
        }
        if let build = desk.buildDisplay, !connected.contains(build) || desk.shown[build] != builtBefore {
            endBuildMode()
        }

        /// A frame measured against the old displays, on the display its
        /// centre was on (the old main display when none). When that display
        /// is still connected, the frame is translated by its origin shift,
        /// or mapped proportionally between its visible frames when its size
        /// changed; when it is gone, it is mapped proportionally onto the
        /// main display's visible frame. Returns the frame and the display it
        /// lands on.
        func fromOldDisplays(_ frame: Frame) -> (frame: Frame, display: DisplayID) {
            guard let source = old.first(where: { $0.frame.rect.contains(frame.center) }) ?? oldMain else {
                return (Self.frame(frame, keptOn: main), main.id)
            }
            guard let target = displays.first(where: { $0.id == source.id }) else {
                let mapped = Self.frame(frame, mappedFrom: source.visibleFrame, into: main.visibleFrame)
                return (Self.frame(mapped, keptOn: main), main.id)
            }
            let moved =
                source.frame.width == target.frame.width && source.frame.height == target.frame.height
                ? Frame(
                    x: frame.x + target.frame.x - source.frame.x, y: frame.y + target.frame.y - source.frame.y,
                    width: frame.width, height: frame.height)
                : Self.frame(frame, mappedFrom: source.visibleFrame, into: target.visibleFrame)
            return (Self.frame(moved, keptOn: target), target.id)
        }

        /// `last`, the arrangement for the outgoing configuration, seeded
        /// into the new one: its one zone layout is copied with its zone ids,
        /// so every zone placement keeps its zone and every seat its app;
        /// one that names a gone display names the main display instead.
        /// Free frames follow their display, a gone display's landing on the
        /// main display. What it remembers is seeded the same way.
        func seeded(from last: Arrangement) -> Arrangement {
            func seed(_ placement: Placement) -> Placement {
                switch placement {
                case .zone(let id, let display):
                    return .zone(id: id, display: connected.contains(display) ? display : main.id)
                case .free(let frame, _):
                    let moved = fromOldDisplays(frame)
                    return .free(frame: moved.frame, display: moved.display)
                }
            }
            return Arrangement(
                zoneLayout: last.zoneLayout, placements: last.placements.mapValues(seed), seats: last.seats,
                remembered: last.remembered.mapValues(seed))
        }

        for key in windows.keys {
            guard let window = windows[key] else { continue }
            if !connected.contains(window.display) { windows[key]?.display = main.id }
            windows[key]?.parkedTopLeft = nil
            switch window.visibility {
            case .shown(let frame): windows[key]?.visibility = .shown(frame: fromOldDisplays(frame).frame)
            case .parked(let lastShown):
                windows[key]?.visibility = .parked(lastShown: fromOldDisplays(lastShown).frame)
            }
        }

        for (index, variant) in workspaces.indices.flatMap({ index in
            workspaces[index].variants.indices.map { (index, $0) }
        }) {
            let arrangements = workspaces[index].variants[variant].arrangements
            var arrangement: Arrangement
            // What an arrangement remembers follows the displays as its placements do.
            if configuration == outgoing, let current = arrangements[configuration] {
                arrangement = current
                func follow(_ placement: Placement) -> Placement {
                    guard case .free(let frame, _) = placement else { return placement }
                    let moved = fromOldDisplays(frame)
                    return .free(frame: moved.frame, display: moved.display)
                }
                arrangement.placements = current.placements.mapValues(follow)
                arrangement.remembered = current.remembered.mapValues(follow)
            } else if let stored = arrangements[configuration] {
                arrangement = stored
                func keep(_ placement: Placement) -> Placement {
                    guard case .free(let frame, let display) = placement else { return placement }
                    let own = displays.first { $0.id == display } ?? main
                    return .free(frame: Self.frame(frame, keptOn: own), display: own.id)
                }
                arrangement.placements = stored.placements.mapValues(keep)
                arrangement.remembered = stored.remembered.mapValues(keep)
            } else if let last = arrangements[outgoing] {
                arrangement = seeded(from: last)
            } else {
                continue
            }
            // The other variants place such a member when they are activated.
            let members = variant == workspaces[index].activeVariant ? Array(workspaces[index].members.values) : []
            for member in members where arrangement.placements[member.id] == nil {
                guard let key = member.window, let window = windows[key] else { continue }
                let frame =
                    switch window.visibility {
                    case .shown(let frame): frame
                    case .parked(let lastShown): lastShown
                    }
                arrangement.placements[member.id] = .free(frame: frame, display: window.display)
            }
            workspaces[index].variants[variant].arrangements[configuration] = arrangement
        }
    }

    /// `frame` when its centre is on `display`; otherwise the same size,
    /// centred on `display`'s visible frame.
    static func frame(_ frame: Frame, keptOn display: Display) -> Frame {
        guard !display.frame.rect.contains(frame.center) else { return frame }
        let visible = display.visibleFrame
        return Frame(
            x: visible.x + (visible.width - frame.width) / 2, y: visible.y + (visible.height - frame.height) / 2,
            width: frame.width, height: frame.height)
    }

    /// The desk re-assert after a display change, on every connected display
    /// (`assertDesk(on:afterDisplayChange:)`): each display restores every
    /// member of the workspace it shows, wherever it is, and parks at its
    /// corner the windows whose display it is and whose workspace no display
    /// shows, parked already or not, so that nothing stays where the old
    /// displays put it. Each window gets at most one effect. Windows left
    /// alone are neither restored nor parked. Show all ends, since it parks
    /// nothing. When it parks the focused window (`focusedWindow`), it ends
    /// with the focus a switch gives the main display's workspace
    /// (`focusEffect`), so the keyboard never stays with a window just
    /// parked.
    mutating func reassertDeskOnNewDisplays() -> [Effect] {
        guard let main = mainDisplay else { return [] }
        if desk.view == .showingAll { desk.view = .normal }
        let focused = focusedWindow
        let moves = displays.flatMap { assertDesk(on: $0, afterDisplayChange: true) }
        let parksTheFocusedWindow = moves.contains {
            if case .park(let window, _, _) = $0 { window == focused } else { false }
        }
        return parksTheFocusedWindow ? moves + focusEffect(on: main.id) : moves
    }
}
