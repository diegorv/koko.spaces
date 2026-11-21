import CoreGraphics

extension WorkspaceState {
    /// The `switchTo` rule (the spec's "Core rules"): `target` becomes the
    /// active workspace and the previous one `previous`, in the normal view.
    /// Its members come back to their placements, every other tracked window
    /// is parked, and then its most recently focused member is focused, or,
    /// when it is nil, not shown or left alone, its shown member with the
    /// lowest window key; with no shown member, the desktop.
    ///
    /// Switching to the active workspace re-asserts the desk: it keeps
    /// `previous`, returns effects only for windows out of place, and focuses
    /// nothing. Either way the name prompt closes. A workspace that does not
    /// exist, or a switch before the first launch, changes nothing.
    mutating func switchTo(_ target: WorkspaceID) -> [Effect] {
        let (moves, focus) = switchDesk(to: target)
        return moves + focus
    }

    /// `switchTo`, with its restores and parks apart from its focus, so a
    /// caller can add parks of its own before the focus.
    mutating func switchDesk(to target: WorkspaceID) -> (moves: [Effect], focus: [Effect]) {
        guard let active = desk.active, workspaces.contains(where: { $0.id == target }) else { return ([], []) }
        desk.view = .normal
        namePrompt = nil
        guard target != active else { return (assertDesk(), []) }
        desk.previous = active
        desk.active = target
        return (assertDesk(), focusEffect())
    }

    /// The `switchToPrevious` rule: a switch to `previous`. The switch makes
    /// the workspace it left the new `previous`, so a second press comes
    /// back; only one step is remembered. With no `previous`, nothing changes.
    mutating func switchToPrevious() -> [Effect] {
        guard let previous = desk.previous else { return [] }
        return switchTo(previous)
    }

    /// The `newWorkspace` rule: a workspace with the lowest free number from
    /// 1 to 9 (none when all nine are taken), named after it, with a copy of
    /// the default template on the main display and no members. It becomes
    /// active, every tracked window is parked, the view becomes building, and
    /// the name prompt opens for it. While the prompt is open nothing changes,
    /// so a double press still cancels back to the workspace before it.
    mutating func newWorkspace() -> [Effect] {
        guard let active = desk.active, namePrompt == nil else { return [] }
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
        desk = Desk(active: workspace.id, previous: active, view: .building)
        namePrompt = workspace.id
        return assertDesk()
    }

    /// The `cancelNewWorkspace` rule: while the name prompt is open, the new
    /// workspace is deleted, which frees its number, and the desk switches to
    /// `previous` in the normal view, with the effects of a switch. A window
    /// that joined the new workspace meanwhile becomes a member of `previous`
    /// with a free placement at its frame, so it stays shown (UX-20).
    /// `previous` is then nil: the workspace before it is not remembered.
    /// With no prompt open, or no `previous`, nothing changes.
    mutating func cancelNewWorkspace() -> [Effect] {
        guard let main = mainDisplay, let created = namePrompt, created == desk.active,
            let index = workspaces.firstIndex(where: { $0.id == created }),
            let target = workspaces.firstIndex(where: { $0.id == desk.previous })
        else { return [] }
        let empty = Arrangement(zoneLayouts: [:], placements: [:])
        for member in workspaces[index].members.values {
            guard let key = member.window, let window = windows[key] else { continue }
            let frame =
                switch window.visibility {
                case .shown(let frame): frame
                case .parked(let lastShown): lastShown
                }
            workspaces[target].members[member.id] = member
            workspaces[target].arrangements[currentConfiguration, default: empty].placements[member.id] =
                .free(frame: frame, display: main.id)
        }
        desk = Desk(active: workspaces[target].id, previous: nil, view: .normal)
        workspaces.remove(at: index)
        namePrompt = nil
        return assertDesk() + focusEffect()
    }

    /// An arrangement with a copy of the default template on the main
    /// display (OQ-6) and no placements; without a main display, no zones.
    mutating func mintDefaultArrangement() -> Arrangement {
        var zoneLayouts: [DisplayID: ZoneLayout] = [:]
        if let main = mainDisplay,
            let template = BuiltInTemplates.all.first(where: { $0.name == BuiltInTemplates.defaultName })
        {
            zoneLayouts[main.id] = ZoneLayout(copying: template, ids: &nextIDs)
        }
        return Arrangement(zoneLayouts: zoneLayouts, placements: [:])
    }

    /// "Workspace n" for a numbered workspace; an unnumbered one takes the
    /// lowest "Workspace n" from 10 up that no workspace is named yet.
    private func newWorkspaceName(number: Int?) -> String {
        if let number { return "Workspace \(number)" }
        var next = 10
        while workspaces.contains(where: { $0.name == "Workspace \(next)" }) { next += 1 }
        return "Workspace \(next)"
    }

    /// Puts every tracked window in place: a parked member of the active
    /// workspace is restored to its placement, and any other shown window is
    /// parked, keeping the frame it was shown at as its last shown frame.
    /// A shown member stays where it is, wherever the user moved it, and
    /// windows left alone are neither parked nor restored. Returns every
    /// restore, then every park, each in window-key order.
    mutating func assertDesk() -> [Effect] {
        guard let main = mainDisplay, let workspace = activeWorkspace else { return [] }
        let arrangement = workspace.arrangements[currentConfiguration]
        let members = Dictionary(
            workspace.members.values.compactMap { member in member.window.map { ($0, member.id) } },
            uniquingKeysWith: { first, _ in first })

        var restores: [Effect] = []
        var parks: [Effect] = []
        for key in windows.keys.sorted(by: { $0.rawValue < $1.rawValue }) {
            guard let window = windows[key], !window.isLeftAlone else { continue }
            switch (members[key], window.visibility) {
            case (let member?, .parked(let lastShown)):
                let placement = arrangement?.placements[member]
                let frame = placement.flatMap { frame(of: $0, in: arrangement, on: main) } ?? lastShown
                windows[key]?.visibility = .shown(frame: frame)
                restores.append(.restore(window: key, binding: window.binding, frame: frame))
            case (nil, .shown(let frame)):
                windows[key]?.visibility = .parked(lastShown: frame)
                parks.append(.park(window: key, binding: window.binding, position: parkPosition(of: window, on: main)))
            case (.some, .shown), (nil, .parked):
                break
            }
        }
        return restores + parks
    }

    /// Where `window` is parked on `main` (ADR-0003). A left corner's park
    /// point depends on the window's width, taken from its recorded frame.
    func parkPosition(of window: TrackedWindow, on main: Display) -> CGPoint {
        let corner = ParkingGeometry.corner(for: main.frame, among: displays.map(\.frame))
        let frame =
            switch window.visibility {
            case .shown(let frame): frame
            case .parked(let lastShown): lastShown
            }
        return ParkingGeometry.parkPoint(
            in: main.visibleFrame, of: main.frame, corner: corner, app: window.fingerprint.app, width: frame.width)
    }

    /// Where a placement puts a window in MVP 01: a zone becomes the zone's
    /// frame within the main display's visible frame, and a free placement
    /// keeps its frame. Nil when the zone is not in the arrangement.
    func frame(of placement: Placement, in arrangement: Arrangement?, on main: Display) -> Frame? {
        switch placement {
        case .zone(let id, let display):
            guard let zone = arrangement?.zoneLayouts[display]?.zones.first(where: { $0.id == id }) else { return nil }
            return Frame(ZoneGeometry.frame(for: zone.rect.fraction, in: main.visibleFrame.rect))
        case .free(let frame, _):
            return frame
        }
    }

    /// Focus on the active workspace's most recently focused member, when
    /// it is shown and not left alone; otherwise on its shown member with the
    /// lowest window key, which becomes the most recently focused one. With no
    /// shown member, on the desktop (`focusDesktop(leaving:)`), leaving the
    /// focused window.
    private mutating func focusEffect() -> [Effect] {
        guard let index = workspaces.firstIndex(where: { $0.id == desk.active }) else { return [] }
        let focus = focusShownMember(
            ofWorkspaceAt: index, preferring: workspaces[index].lastFocused.map { [$0] } ?? [])
        guard focus.isEmpty else { return focus }
        return focusDesktop(leaving: focusedWindow.flatMap { windows[$0] })
    }
}
