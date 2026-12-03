import CoreGraphics

extension WorkspaceState {
    /// The `switchTo` rule (the spec's "Core rules"): `target` becomes the
    /// workspace shown on `display` and the one it showed its
    /// `previous`, in the normal view, `display` no longer holds a
    /// workspace for a gone display (`Desk.held`), and every connected display is
    /// re-asserted (`reassertEveryDisplay`): its members come back to their
    /// placements, mapped into `display`, the windows of the workspace it
    /// hid are parked at `display`'s corner, and other displays' windows
    /// stay. Then its most recently focused member is focused, or, when it is
    /// nil, not shown or left alone, its shown member with the lowest window
    /// key; with no shown member, koko is activated (`focusEffect(on:)`).
    ///
    /// Switching to the workspace `display` shows re-asserts the desk: it
    /// keeps `previous`, returns effects only for windows out of place, and
    /// focuses nothing. Either way `display` becomes the focused display,
    /// and a click on the bare desktop before it no longer counts
    /// (`desktopClickDisplay`).
    ///
    /// Any switch ends show all. Build mode and the name prompt end only
    /// for a switch on the build display: a switch on another display
    /// leaves them, and the workspace being built, as they were.
    ///
    /// Switching to a workspace another display shows (owner question 1,
    /// ADR-0010) moves no window and changes no `shown` or `previous` entry:
    /// that display becomes the focused display and its front member is
    /// focused, as `focusEffect(on:)` picks it. When it ends a mode, the
    /// re-assert of every display comes first. Then the pointer moves onto
    /// that display (`pointerMove(onto:after:)`).
    ///
    /// A workspace that does not exist, or a switch before the first launch
    /// or on a display that shows nothing, changes nothing.
    mutating func switchTo(_ target: WorkspaceID, on display: DisplayID) -> [Effect] {
        guard case .success = deskSwitchCheck(to: target, on: display) else { return [] }
        let other = self.display(otherThan: display, showing: target)
        let (moves, focus) = switchDesk(to: target, on: display)
        return moves + focus + (other.map { pointerMove(onto: $0, after: focus) } ?? [])
    }

    /// The switch of a pill or a number hotkey, which name `workspace` and no display
    /// (ADR-0017). A workspace a display shows stays there: the switch is
    /// `switchTo(_:on:)` on the target display, and when the target display
    /// is the one showing it, the pointer also moves onto it, aimed at its
    /// focused window. A hidden workspace is shown on its own display
    /// (`ownDisplay(of:)`) as `switchTo(_:on:)` shows it there, whatever
    /// display has the focus, and the pointer moves onto that display.
    /// `koko switch` with no `--display` places the same way with
    /// `movesPointer` false, and then no pointer move is made.
    mutating func switchToOwnDisplay(_ workspace: Workspace, movesPointer: Bool = true) -> [Effect] {
        guard case .success(let route) = ownDisplayCheck(of: workspace) else { return [] }
        if let shownOn = route.shownOn {
            let target = route.display
            guard movesPointer else {
                let (moves, focus) = switchDesk(to: workspace.id, on: target)
                return moves + focus
            }
            let effects = switchTo(workspace.id, on: target)
            guard shownOn == target else { return effects }
            let keyboard = focusedWindow.flatMap { key in windows[key]?.display == target ? key : nil }
            return effects + pointerMove(onto: target, aimingAt: keyboard)
        }
        let own = route.display
        guard case .success = deskSwitchCheck(to: workspace.id, on: own) else { return [] }
        let (moves, focus) = switchDesk(to: workspace.id, on: own)
        return moves + focus + (movesPointer ? pointerMove(onto: own, after: focus) : [])
    }

    /// Where a pill, a number hotkey or `koko switch` with no `--display` shows
    /// `workspace` while it is hidden (ADR-0017):
    /// its preferred display when connected (`preferredDisplays`), else the
    /// display its most recently focused member's window parks on
    /// (`parkingDisplay(of:main:)`), else the main display, which is also
    /// the answer for a workspace with no such member or one whose window
    /// koko does not know. Nil while no main display is known.
    func ownDisplay(of workspace: Workspace) -> DisplayID? {
        if let preferred = workspace.number.flatMap({ preferredDisplays[$0] }) { return preferred }
        guard let main = mainDisplay else { return nil }
        let window = workspace.lastFocused.flatMap { workspace.members[$0] }.flatMap { windows[$0.window] }
        return window.map { parkingDisplay(of: $0, main: main).id } ?? main.id
    }

    /// The pointer move of a switch whose `focus` went to `display`, the
    /// one that shows the workspace: aimed at the window focused there
    /// (`pointerMove(onto:aimingAt:)`).
    private func pointerMove(onto display: DisplayID, after focus: [Effect]) -> [Effect] {
        guard case .focus(let window, _)? = focus.last else { return pointerMove(onto: display, aimingAt: nil) }
        return pointerMove(onto: display, aimingAt: window)
    }

    /// The pointer move onto `display`: to the centre of `window` when it
    /// is shown, else of the display's visible frame, kept inside that
    /// visible frame so it lands on that display. None with the
    /// `pointerFollowsDisplay` setting off, while a drag holds a window,
    /// which would follow the pointer to the other display, or with one
    /// display, which the pointer is on already.
    private func pointerMove(onto display: DisplayID, aimingAt window: WindowKey?) -> [Effect] {
        guard pointerFollowsDisplay, drag == .idle, displays.count > 1,
            let screen = displays.first(where: { $0.id == display })
        else { return [] }
        let area = screen.visibleFrame
        var centre = area.center
        if let window, case .shown(let frame)? = windows[window]?.visibility {
            centre = frame.center
        }
        // The max edges belong to the next display (`CGRect.contains`).
        let point = CGPoint(
            x: min(max(centre.x, area.x), area.x + area.width - 1),
            y: min(max(centre.y, area.y), area.y + area.height - 1))
        return [.movePointer(to: point, display: screen.frame)]
    }

    /// `switchTo(_:on:)`, with its restores and parks apart from its focus,
    /// so a caller can add parks of its own before the focus.
    mutating func switchDesk(to target: WorkspaceID, on display: DisplayID) -> (moves: [Effect], focus: [Effect]) {
        guard case .success(let active) = deskSwitchCheck(to: target, on: display) else { return ([], []) }
        let endsAMode = endModes(changing: [display])
        desktopClickDisplay = nil
        if let other = self.display(otherThan: display, showing: target) {
            focusedDisplay = other
            return (endsAMode ? reassertEveryDisplay() : [], focusEffect(on: other))
        }
        focusedDisplay = display
        guard target != active else { return (reassertEveryDisplay(), []) }
        desk.previous[display] = active
        desk.shown[display] = target
        desk.held[display] = nil
        return (reassertEveryDisplay(), focusEffect(on: display))
    }

    /// Ends the modes a switch, move or swap on `displays` ends: show all
    /// always; build mode and the name prompt only when one of `displays`
    /// is the build display, so an action on another display leaves them
    /// alone. Returns whether a mode ended.
    @discardableResult
    mutating func endModes(changing displays: [DisplayID]) -> Bool {
        let endsShowAll = desk.view == .showingAll
        let endsBuildMode = desk.buildDisplay.map(displays.contains) ?? false
        if endsShowAll { desk.view = .normal }
        if endsBuildMode { endBuildMode() }
        return endsShowAll || endsBuildMode
    }

    /// The display other than `display` that shows `workspace`, nil when
    /// none does: a switch there only moves the focus, `koko move-workspace`
    /// moves the workspace from it, and `koko swap` swaps with it.
    func display(otherThan display: DisplayID, showing workspace: WorkspaceID) -> DisplayID? {
        desk.shown.first { $0.key != display && $0.value == workspace }?.key
    }

    /// The `focusDisplay` rule (`koko focus-display`): `display` becomes
    /// the focused display and its front member is focused, as
    /// `focusEffect(on:)` picks it, or koko is activated when it shows no
    /// window. It is a switch's focus-only move without the switch: no mode
    /// ends, no window is parked or restored, and no `shown` or `previous`
    /// changes. As after a switch, a click on the bare desktop before it no
    /// longer counts (`desktopClickDisplay`), so koko's own activation does
    /// not pull the focus back. The caller checks that `display` is connected.
    mutating func focusDisplay(_ display: DisplayID) -> [Effect] {
        focusedDisplay = display
        desktopClickDisplay = nil
        return focusEffect(on: display)
    }

    /// The `switchToPrevious` rule: a switch of `display` to its `previous`.
    /// The switch makes the workspace it left the new `previous`, so a
    /// second press comes back; only one step is remembered. With no
    /// `previous`, nothing changes.
    mutating func switchToPrevious(on display: DisplayID) -> [Effect] {
        guard case .success(let previous) = previousCheck(on: display) else { return [] }
        return switchTo(previous, on: display)
    }

    /// The `newWorkspace` rule: a workspace with the lowest free number from
    /// 1 to 9 (none when all nine are taken), named after it, with a copy of
    /// the default template as its zone layout and no members. The target
    /// display (`targetDisplay`) shows it, becomes the focused display and
    /// the build display, every window of the workspace it hid is parked
    /// (and, from show all, those of every hidden workspace), the view
    /// becomes building, and the name prompt opens for it; the target
    /// display holds nothing (`Desk.held`). The other
    /// displays keep their workspaces. While the prompt is open nothing
    /// changes, so a double press still cancels back to the workspace
    /// before it. While building on another display it is refused with
    /// `finishBuildModeFirst`: build mode there ends only when asked.
    mutating func newWorkspace() -> [Effect] {
        guard let display = targetDisplay, let active = desk.shown[display] else { return [] }
        if let build = desk.buildDisplay, build != display { return [Self.finishBuildModeFirst] }
        guard namePrompt == nil else { return [] }
        let workspace = mintWorkspace()
        desk.shown[display] = workspace
        desk.previous[display] = active
        desk.held[display] = nil
        focusedDisplay = display
        desktopClickDisplay = nil
        desk.view = .building
        desk.buildDisplay = display
        namePrompt = workspace
        return reassertEveryDisplay()
    }

    /// The `createWorkspace` rule, `koko new`'s: a workspace minted as
    /// `newWorkspace` mints one, renamed to `name` when one is given (the
    /// `rename` rule trims it and ignores a blank one), then shown on
    /// `display` by `switchTo(_:on:)`, whose effects it returns: the
    /// workspace `display` showed becomes its `previous` and its windows
    /// are parked, show all ends, build mode and the name prompt end when
    /// `display` is the build display (a prompted workspace stays, as for
    /// any switch), and with no member to focus koko
    /// is activated. No prompt opens and build mode is not entered. A
    /// display that shows no workspace gets none, so nothing is minted.
    mutating func createWorkspace(named name: String?, on display: DisplayID) -> [Effect] {
        guard desk.shown[display] != nil else { return [] }
        let workspace = mintWorkspace()
        if let name { _ = rename(workspace, to: name) }
        return switchTo(workspace, on: display)
    }

    /// Adds an empty workspace with the lowest free number from 1 to 9
    /// (none when all nine are taken), named after it, with a copy of the
    /// default template as its zone layout, and returns its id. It is
    /// shown nowhere yet.
    mutating func mintWorkspace() -> WorkspaceID {
        let taken = Set(workspaces.compactMap(\.number))
        let number = (1...9).first { !taken.contains($0) }
        let arrangement = mintDefaultArrangement()
        let workspace = Workspace(
            id: nextIDs.mintWorkspaceID(), number: number, name: newWorkspaceName(number: number),
            arrangements: [currentConfiguration: arrangement])
        // By number, then creation order: unnumbered ones go last.
        let index =
            number.flatMap { number in workspaces.firstIndex { ($0.number ?? .max) > number } } ?? workspaces.endIndex
        workspaces.insert(workspace, at: index)
        return workspace.id
    }

    /// The `cancelNewWorkspace` rule: while the name prompt is open, the new
    /// workspace is deleted with its waiting places (`dropPlace`), which
    /// frees its number, and the build display
    /// switches to its `previous` in the normal view, with the effects of a
    /// switch there; when no `previous` is hidden (a display change gave it
    /// to another display), to the lowest-numbered hidden workspace instead.
    /// A window that joined the new workspace meanwhile becomes a member of
    /// that workspace, getting back what it remembers of the window
    /// (`Workspace.recall`), with a free placement at its frame on the build
    /// display, so it stays shown (UX-20). The other displays keep their
    /// workspaces. `previous` is then nil on the build display: the
    /// workspace before it is not remembered. With no prompt open, or no
    /// hidden workspace, nothing changes.
    mutating func cancelNewWorkspace() -> [Effect] {
        guard let build = desk.buildDisplay, let created = namePrompt, created == desk.shown[build],
            let index = workspaces.firstIndex(where: { $0.id == created }),
            let destination = desk.previous[build].flatMap({ isHidden($0) ? $0 : nil }) ?? lowestHiddenWorkspace(),
            let target = workspaces.firstIndex(where: { $0.id == destination })
        else { return [] }
        let empty = Arrangement(zoneLayout: nil, placements: [:])
        for member in workspaces[index].members.values {
            guard let window = windows[member.window] else { continue }
            let frame =
                switch window.visibility {
                case .shown(let frame): frame
                case .parked(let lastShown): lastShown
                }
            workspaces[target].members[member.id] = member
            workspaces[target].recall(member.id)
            workspaces[target].arrangements[currentConfiguration, default: empty].placements[member.id] =
                .free(frame: frame, display: build)
        }
        desk.shown[build] = workspaces[target].id
        desk.previous[build] = nil
        desk.view = .normal
        desk.buildDisplay = nil
        dropPlaces(ownedBy: created)
        workspaces.remove(at: index)
        namePrompt = nil
        focusedDisplay = build
        desktopClickDisplay = nil
        return reassertEveryDisplay() + focusEffect(on: build)
    }

    /// An arrangement with a copy of the default template as its zone
    /// layout (OQ-6) and no placements.
    mutating func mintDefaultArrangement() -> Arrangement {
        let template = BuiltInTemplates.all.first { $0.name == BuiltInTemplates.defaultName }
        return Arrangement(zoneLayout: template.map { ZoneLayout(copying: $0, ids: &nextIDs) }, placements: [:])
    }

    /// "Workspace n" for a numbered workspace; an unnumbered one takes the
    /// lowest "Workspace n" from 10 up that no workspace is named yet.
    func newWorkspaceName(number: Int?) -> String {
        if let number { return "Workspace \(number)" }
        var next = 10
        while workspaces.contains(where: { $0.name == "Workspace \(next)" }) { next += 1 }
        return "Workspace \(next)"
    }

    /// Puts the windows of `display` in place: each member of the workspace
    /// shown there that is parked, or shown with another display as its own
    /// (`TrackedWindow.display`), is restored to its placement mapped into
    /// `display` and takes it as its display. Each window shown on `display`
    /// whose workspace no display shows is parked at `display`'s corner,
    /// keeping the frame it was shown at as its last shown frame. A
    /// window shown on `display` whose workspace another display shows is
    /// left to that display's re-assert.
    /// A shown member stays where it is, wherever the user moved it, and
    /// windows left alone are neither parked nor restored. Returns every
    /// restore, then every park, each in window-key order.
    ///
    /// `afterDisplayChange` (`reassertDeskOnNewDisplays`): every member is
    /// restored, shown on `display` or not, and the windows whose display is
    /// `display` and whose workspace no display shows are parked again too
    /// when already parked, since the old displays' park points are gone.
    /// A relaunch also restores the listed shown members on a resized display.
    mutating func assertDesk(
        on display: Display, afterDisplayChange: Bool = false, restoringShown: Set<WindowKey> = []
    ) -> [Effect] {
        guard let workspace = workspaces.first(where: { $0.id == desk.shown[display.id] }) else { return [] }
        let arrangement = workspace.arrangements[currentConfiguration]
        let members = Dictionary(
            workspace.members.values.map { ($0.window, $0.id) },
            uniquingKeysWith: { first, _ in first })
        let shownWorkspaces = Set(desk.shown.values)
        var owners: [WindowKey: WorkspaceID] = [:]
        for workspace in workspaces {
            for member in workspace.members.values { owners[member.window] = workspace.id }
        }

        var restores: [Effect] = []
        var parks: [Effect] = []
        for key in windows.keys.sorted(by: { $0.rawValue < $1.rawValue }) {
            guard let window = windows[key], !window.isLeftAlone else { continue }
            switch (members[key], window.visibility) {
            case (let member?, .parked(let current)), (let member?, .shown(let current)):
                if !afterDisplayChange, !restoringShown.contains(key), case .shown = window.visibility,
                    window.display == display.id
                {
                    continue
                }
                let placement = arrangement?.placements[member]
                let frame =
                    placement.flatMap { frame(of: $0, window: key, in: workspace, on: display) }
                    ?? self.frame(current, mappedOnto: display)
                windows[key]?.visibility = .shown(frame: frame)
                windows[key]?.display = display.id
                restores.append(.restore(window: key, binding: window.binding, frame: frame))
            case (nil, .shown(let frame)):
                guard window.display == display.id, !(owners[key].map(shownWorkspaces.contains) ?? false) else {
                    continue
                }
                windows[key]?.visibility = .parked(lastShown: frame)
                parks.append(
                    .park(window: key, binding: window.binding, position: parkPosition(of: window, on: display)))
            case (nil, .parked):
                guard afterDisplayChange, window.display == display.id,
                    !(owners[key].map(shownWorkspaces.contains) ?? false)
                else { continue }
                parks.append(
                    .park(window: key, binding: window.binding, position: parkPosition(of: window, on: display)))
            }
        }
        return restores + parks
    }

    /// `assertDesk(on:)` for every connected display, main first. Each window
    /// gets at most one effect, since each display handles only its own
    /// workspace's members and the windows shown on it.
    mutating func reassertEveryDisplay() -> [Effect] {
        displays.flatMap { assertDesk(on: $0) }
    }

    /// The display `window` parks on: its own (`TrackedWindow.display`, the
    /// one it was last shown on), or `main` when that one is not connected
    /// (ADR-0010, amending ADR-0003).
    func parkingDisplay(of window: TrackedWindow, main: Display) -> Display {
        displays.first { $0.id == window.display } ?? main
    }

    /// Where `window` is parked on `display` (ADR-0003). A left corner's park
    /// point depends on the window's width, taken from its recorded frame.
    func parkPosition(of window: TrackedWindow, on display: Display) -> CGPoint {
        let corner = ParkingGeometry.corner(for: display.frame, among: displays.map(\.frame))
        let frame =
            switch window.visibility {
            case .shown(let frame): frame
            case .parked(let lastShown): lastShown
            }
        return ParkingGeometry.parkPoint(
            in: display.visibleFrame, of: display.frame, corner: corner, app: window.fingerprint.app,
            width: frame.width)
    }

    /// Where a placement puts the window `key` of `workspace` on `display`,
    /// the display showing it: a zone, looked up by id in the one layout of
    /// the workspace's arrangement for the current configuration whatever
    /// display the placement names, becomes the window's `zoneFrame` within
    /// `display`'s visible frame, and a free placement's frame is mapped onto
    /// `display` (`frame(_:mappedOnto:)`). Nil when the zone is not in the
    /// arrangement.
    func frame(of placement: Placement, window key: WindowKey, in workspace: Workspace, on display: Display) -> Frame? {
        switch placement {
        case .zone(let id, _):
            guard
                let zone = workspace.arrangements[currentConfiguration]?.zoneLayout?.zones.first(where: { $0.id == id })
            else { return nil }
            return zoneFrame(of: key, in: zone, of: workspace, on: display)
        case .free(let frame, _):
            return self.frame(frame, mappedOnto: display)
        }
    }

    /// `frame` on `display`: a frame centred on another connected display is
    /// mapped proportionally from that display's visible frame into
    /// `display`'s; any other frame is kept. It goes by where the frame is,
    /// not by a placement's display. A centre outside the source's visible
    /// frame (in its menu bar) can map off `display`; such a frame is centred
    /// in `display`'s visible frame instead (`frame(_:keptOn:)`), so a window
    /// never comes back centred on no display (invariant 6). A frame that
    /// ends centred on `display` is moved below the bar there
    /// (`Display.keptBelowBar`), so a restore never puts a window over
    /// it and no second move follows (MVP 03 Issue 24).
    func frame(_ frame: Frame, mappedOnto display: Display) -> Frame {
        let placed: Frame
        if !display.frame.rect.contains(frame.center),
            let source = displays.first(where: { $0.frame.rect.contains(frame.center) })
        {
            placed = Self.frame(
                Self.frame(frame, mappedFrom: source.visibleFrame, into: display.visibleFrame), keptOn: display)
        } else {
            placed = frame
        }
        guard display.frame.rect.contains(placed.center) else { return placed }
        return display.keptBelowBar(placed)
    }

    /// `frame` scaled and moved from the `from` area into the `to` area, so
    /// that it covers the same share of it.
    static func frame(_ frame: Frame, mappedFrom from: Frame, into to: Frame) -> Frame {
        Frame(
            x: to.x + (frame.x - from.x) * to.width / from.width,
            y: to.y + (frame.y - from.y) * to.height / from.height,
            width: frame.width * to.width / from.width, height: frame.height * to.height / from.height)
    }

    /// Focus on the most recently focused member of the workspace `display`
    /// shows, when it is shown and not left alone; otherwise on its shown
    /// member with the lowest window key, which becomes the most recently
    /// focused one. With no shown member, koko is activated, so the keyboard
    /// never stays with a window just parked.
    mutating func focusEffect(on display: DisplayID) -> [Effect] {
        guard let index = workspaces.firstIndex(where: { $0.id == desk.shown[display] }) else { return [] }
        let focus = focusShownMember(
            ofWorkspaceAt: index, preferring: workspaces[index].lastFocused.map { [$0] } ?? [])
        guard focus.isEmpty else { return focus }
        return [.activateKoko]
    }
}
