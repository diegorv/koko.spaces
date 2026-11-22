extension WorkspaceState {
    /// Makes `observed`, which differ from the state's displays (a plug, an
    /// unplug, a closed lid, another main display, or a frame changing
    /// alone), the state's displays, so that every frame the state keeps
    /// ends up centred on the new main display (invariant 6) and every
    /// tracked window takes it as its display and forgets where it was seen
    /// parked (`TrackedWindow.parkedTopLeft`): the desk re-assert parks it
    /// again, and its landing or next sighting records the new point. No
    /// membership changes. The desk's `shown` and `previous` entries of the old main display move to
    /// the new main display's id, also when the old one is gone (a closed
    /// lid), after the new main display's own entries are dropped, so the
    /// workspace it showed hides; a desk that shows nothing yet (a first
    /// launch with no main display) shows the first workspace on the new
    /// main display. A gone display other than the old main one keeps its
    /// workspace as its `returning` one, and every other display still
    /// connected gives its workspace up, which hides it: its windows are
    /// on the new main display now, and the desk re-assert parks them.
    /// `assignWorkspacesToDisplays` then fills every display left without one.
    ///
    /// Each workspace's arrangement for the new display configuration is the
    /// one it stored there, or, for a configuration it has not seen, one
    /// seeded from its arrangement for the outgoing configuration, the most
    /// recently used one [OQ-3]: the old main display's zone layout is copied
    /// onto the new main display, zone placements keep their zone ids, and
    /// free frames are mapped proportionally between the two main displays'
    /// visible frames. A member a stored arrangement does not place yet (it
    /// joined elsewhere) gets a free placement at its window's frame. With
    /// the configuration unchanged and another display made main, the zone
    /// layouts follow the main display.
    ///
    /// Observed displays with no main display are not adopted.
    mutating func adoptDisplays(_ observed: [Display]) {
        guard let main = observed.first(where: \.isMain) else { return }
        let old = displays
        let oldMain = mainDisplay
        let outgoing = currentConfiguration
        displays = observed.filter(\.isMain) + observed.filter { !$0.isMain }
        let configuration = currentConfiguration
        if let oldMain, oldMain.id != main.id {
            desk.shown[main.id] = nil
            desk.previous[main.id] = nil
            if let shown = desk.shown.removeValue(forKey: oldMain.id) { desk.shown[main.id] = shown }
            if let previous = desk.previous.removeValue(forKey: oldMain.id) { desk.previous[main.id] = previous }
        }
        if desk.shown.isEmpty, let first = workspaces.first { desk.shown[main.id] = first.id }
        let connected = Set(displays.map(\.id))
        for (display, workspace) in desk.shown where display != main.id {
            desk.shown[display] = nil
            if !connected.contains(display) { desk.returning[display] = workspace }
        }

        /// A frame whose centre is on no part of the new main display is
        /// centred on its visible frame.
        func ontoMain(_ frame: Frame) -> Frame {
            guard !main.frame.rect.contains(frame.center) else { return frame }
            let visible = main.visibleFrame
            return Frame(
                x: visible.x + (visible.width - frame.width) / 2, y: visible.y + (visible.height - frame.height) / 2,
                width: frame.width, height: frame.height)
        }
        /// A frame measured against the old displays, mapped proportionally
        /// from the visible frame of the old display its centre was on (the
        /// old main display when none) onto the new main display's. A frame
        /// still on the display that was and is main stays where it is.
        func fromOldDisplays(_ frame: Frame) -> Frame {
            guard let source = old.first(where: { $0.frame.rect.contains(frame.center) }) ?? oldMain else {
                return ontoMain(frame)
            }
            if source.isMain, source.id == main.id, main.frame.rect.contains(frame.center) { return frame }
            return ontoMain(Self.frame(frame, mappedFrom: source.visibleFrame, into: main.visibleFrame))
        }

        for key in windows.keys {
            guard let window = windows[key] else { continue }
            windows[key]?.display = main.id
            windows[key]?.parkedTopLeft = nil
            switch window.visibility {
            case .shown(let frame): windows[key]?.visibility = .shown(frame: fromOldDisplays(frame))
            case .parked(let lastShown): windows[key]?.visibility = .parked(lastShown: fromOldDisplays(lastShown))
            }
        }

        for index in workspaces.indices {
            let arrangements = workspaces[index].arrangements
            var arrangement: Arrangement
            if configuration == outgoing, let current = arrangements[configuration] {
                // Another display made main among the same displays: the old
                // main display's zone layout and the zone placements on it
                // swap displays with the new main display's, so snapping and
                // the zone overlay find them on the new main display.
                func swapped(_ display: DisplayID) -> DisplayID {
                    guard let oldMain, oldMain.id != main.id else { return display }
                    return display == oldMain.id ? main.id : display == main.id ? oldMain.id : display
                }
                arrangement = current
                arrangement.zoneLayouts = Dictionary(
                    uniqueKeysWithValues: current.zoneLayouts.map { (swapped($0.key), $0.value) })
                arrangement.placements = arrangement.placements.mapValues { placement in
                    switch placement {
                    case .zone(let id, let display): .zone(id: id, display: swapped(display))
                    case .free(let frame, _): .free(frame: fromOldDisplays(frame), display: main.id)
                    }
                }
            } else if let stored = arrangements[configuration] {
                arrangement = stored
                arrangement.placements = arrangement.placements.mapValues { placement in
                    guard case .free(let frame, let display) = placement else { return placement }
                    let moved = ontoMain(frame)
                    return .free(frame: moved, display: moved == frame ? display : main.id)
                }
            } else if let last = arrangements[outgoing] {
                let layout = oldMain.flatMap { last.zoneLayouts[$0.id] }
                arrangement = Arrangement(
                    zoneLayouts: layout.map { [main.id: $0] } ?? [:],
                    placements: last.placements.mapValues { placement in
                        switch placement {
                        case .zone(let id, _): .zone(id: id, display: main.id)
                        case .free(let frame, _): .free(frame: fromOldDisplays(frame), display: main.id)
                        }
                    })
            } else {
                continue
            }
            for member in workspaces[index].members.values where arrangement.placements[member.id] == nil {
                guard let key = member.window, let window = windows[key] else { continue }
                let frame =
                    switch window.visibility {
                    case .shown(let frame): frame
                    case .parked(let lastShown): lastShown
                    }
                arrangement.placements[member.id] = .free(frame: frame, display: main.id)
            }
            workspaces[index].arrangements[configuration] = arrangement
        }
    }

    /// The desk re-assert after a display change: every member of the
    /// workspace shown on the main display is restored to its placement on the new main display, shown
    /// or not, and every other tracked window is parked at its park point
    /// there, parked already or not, so that nothing stays where the old
    /// displays put it. Windows left alone are neither restored nor parked.
    /// Show all ends, since it parks nothing. Returns every restore, then
    /// every park, each in window-key order.
    mutating func reassertDeskOnNewDisplays() -> [Effect] {
        guard let main = mainDisplay, let workspace = activeWorkspace else { return [] }
        if desk.view == .showingAll { desk.view = .normal }
        let arrangement = workspace.arrangements[currentConfiguration]
        let members = Dictionary(
            workspace.members.values.compactMap { member in member.window.map { ($0, member.id) } },
            uniquingKeysWith: { first, _ in first })

        var restores: [Effect] = []
        var parks: [Effect] = []
        for key in windows.keys.sorted(by: { $0.rawValue < $1.rawValue }) {
            guard let window = windows[key], !window.isLeftAlone else { continue }
            let current =
                switch window.visibility {
                case .shown(let frame): frame
                case .parked(let lastShown): lastShown
                }
            if let member = members[key] {
                let placement = arrangement?.placements[member]
                let frame = placement.flatMap { frame(of: $0, in: arrangement, on: main) } ?? current
                windows[key]?.visibility = .shown(frame: frame)
                restores.append(.restore(window: key, binding: window.binding, frame: frame))
            } else {
                windows[key]?.visibility = .parked(lastShown: current)
                parks.append(
                    .park(
                        window: key, binding: window.binding,
                        position: parkPosition(of: window, on: parkingDisplay(of: window, main: main))))
            }
        }
        return restores + parks
    }
}
