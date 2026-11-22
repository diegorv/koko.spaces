import CoreGraphics

extension WorkspaceState {
    /// The drag tracker: follows a drag from mouse-down to drop (idle, armed,
    /// moving, resizing). A mouse-down arms only over a shown member of a
    /// workspace shown on some display, never during show all (OQ-4); a
    /// parked window is never armed. Mouse-up always returns to idle. Every
    /// mouse-down, over a window or the bare desktop, makes the display under
    /// it the focused display; one on no display leaves it.
    mutating func track(_ pointer: PointerEvent) -> [Effect] {
        switch pointer {
        case .down(let location, let window):
            if let display = displays.first(where: { $0.frame.rect.contains(location) }) {
                focusedDisplay = display.id
            }
            drag = window.flatMap { grab(at: location, over: $0) }.map(DragState.armed) ?? .idle
            return []
        case .dragged(let location, let frame):
            follow(to: location, frame: frame)
            return []
        case .shiftChanged(let isShiftDown):
            switch drag {
            case .idle: break
            case .armed(var grab):
                grab.isShiftDown = isShiftDown
                drag = .armed(grab)
            case .moving(var grab, let highlighted):
                grab.isShiftDown = isShiftDown
                drag = .moving(grab, highlighted: highlighted)
            case .resizing(var grab):
                grab.isShiftDown = isShiftDown
                drag = .resizing(grab)
            }
            return []
        case .up(let location, let frame):
            follow(to: location, frame: frame)
            defer { drag = .idle }
            return drop()
        }
    }

    /// The `pointer` drop rule (the spec's "Core rules"), in the workspace
    /// the grabbed window is a member of. A move onto a highlighted zone
    /// without ⇧ snaps: the placement becomes the zone and the window is
    /// restored to its frame. A resize without ⇧ of a window placed in a
    /// zone by an edge inside the zone layout moves that edge's divider
    /// (`moveDividers`). Both only for a window on the main display
    /// (`isSnappable`). A move with ⇧ or outside every zone, or any other
    /// resize, records a free placement at the dropped frame on the window's
    /// own display (`TrackedWindow.display`). A move dropped with the cursor
    /// on another display than the window's own crosses to the workspace
    /// shown there with a free placement at the dropped frame (`cross`), when
    /// that frame is centred there too; otherwise it changes nothing. A
    /// click that never moved changes nothing.
    ///
    /// A free frame whose centre is not on the window's own display is not
    /// recorded (invariant 6); the next observation decides where the window
    /// belongs, by its centre. A tall window dropped with the cursor on one
    /// display and its centre on another is left to it, so that it does not
    /// change workspace twice.
    private mutating func drop() -> [Effect] {
        switch drag {
        case .idle, .armed: return []
        case .moving, .resizing: break
        }
        guard let grab = drag.grab, desk.view != .showingAll, let main = mainDisplay,
            let window = windows[grab.window], case .shown = window.visibility,
            let own = displays.first(where: { $0.id == window.display }),
            let workspace = owner(of: grab.window), !isHidden(workspaces[workspace].id),
            let member = workspaces[workspace].members.values.first(where: { $0.window == grab.window })?.id
        else { return [] }

        if case .moving = drag,
            let destination = displays.first(where: { $0.id != own.id && $0.frame.rect.contains(grab.cursor) })
        {
            if destination.frame.rect.contains(grab.frame.center) {
                cross(grab.window, to: destination, at: grab.frame)
            }
            return []
        }
        let configuration = currentConfiguration
        if isSnappable(grab), !grab.isShiftDown, case .moving(_, let highlighted?) = drag,
            let zone = mainDisplayZones().first(where: { $0.id == highlighted })
        {
            workspaces[workspace].arrangements[configuration]?.placements[member] = .zone(
                id: zone.id, display: main.id)
            windows[grab.window]?.visibility = .shown(frame: zone.frame)
            return [.restore(window: grab.window, binding: window.binding, frame: zone.frame)]
        }
        if isSnappable(grab), !grab.isShiftDown, case .resizing = drag,
            let restores = moveDividers(for: grab, of: member, in: workspace, on: main)
        {
            return restores
        }
        guard own.frame.rect.contains(grab.frame.center) else { return [] }
        workspaces[workspace].arrangements[configuration]?.placements[member] = .free(
            frame: grab.frame, display: own.id)
        windows[grab.window]?.visibility = .shown(frame: grab.frame)
        return []
    }

    /// The divider half of the drop rule for a resize of a member placed in a
    /// zone of its workspace's layout, whatever display the placement names,
    /// on the main display: each edge of the window that moved and lies
    /// inside the layout moves its divider to where it was dropped, left,
    /// right, top, bottom in turn, each on the zones the previous one left.
    /// Which zone edge a window edge is comes from the zone, so a window not
    /// exactly at its zone frame still resolves. The member keeps its zone,
    /// zone ids are kept, and the dropped window and every other shown member
    /// placed in a zone whose rect changed are restored to their zones, in
    /// window-key order. Nil when no edge inside the layout moved, which
    /// leaves the drop a free placement.
    private mutating func moveDividers(
        for grab: Grab, of member: MemberID, in workspace: Int, on main: Display
    ) -> [Effect]? {
        let configuration = currentConfiguration
        guard let arrangement = workspaces[workspace].arrangements[configuration],
            case .zone(let id, _) = arrangement.placements[member],
            let layout = arrangement.zoneLayout,
            let index = layout.zones.firstIndex(where: { $0.id == id }),
            let dropped = ZoneGeometry.fraction(of: grab.frame.rect, in: main.visibleFrame.rect)
        else { return nil }

        let tolerance = DragTuning.standard.sizeTolerance
        let (start, end) = (grab.startFrame, grab.frame)
        let edges: [(edge: ZoneGeometry.Edge, moved: Bool, position: Double)] = [
            (.left, abs(end.x - start.x) > tolerance, dropped.x),
            (.right, abs((end.x + end.width) - (start.x + start.width)) > tolerance, dropped.x + dropped.w),
            (.top, abs(end.y - start.y) > tolerance, dropped.y),
            (.bottom, abs((end.y + end.height) - (start.y + start.height)) > tolerance, dropped.y + dropped.h),
        ]
        var rects = layout.zones.map(\.rect)
        var movedAny = false
        for edge in edges where edge.moved {
            guard let moved = ZoneGeometry.movingDivider(rects, at: index, edge: edge.edge, to: edge.position)
            else { continue }
            rects = moved
            movedAny = true
        }
        guard movedAny else { return nil }

        let changed = Set(zip(layout.zones, rects).filter { $0.rect != $1 }.map(\.0.id))
        let newZones = zip(layout.zones, rects).map { Zone(id: $0.id, rect: $1) }
        workspaces[workspace].arrangements[configuration]?.zoneLayout = ZoneLayout(zones: newZones)

        var targets: [WindowKey: Frame] = [:]
        for (placed, placement) in arrangement.placements {
            guard case .zone(let zone, _) = placement, placed == member || changed.contains(zone),
                let key = workspaces[workspace].members[placed]?.window,
                let rect = newZones.first(where: { $0.id == zone })?.rect
            else { continue }
            targets[key] = Frame(ZoneGeometry.frame(for: rect.fraction, in: main.visibleFrame.rect))
        }
        var restores: [Effect] = []
        for key in targets.keys.sorted(by: { $0.rawValue < $1.rawValue }) {
            guard let window = windows[key], let frame = targets[key], !window.isLeftAlone,
                case .shown = window.visibility
            else { continue }
            windows[key]?.visibility = .shown(frame: frame)
            restores.append(.restore(window: key, binding: window.binding, frame: frame))
        }
        return restores
    }

    /// Whether the grabbed window snaps, highlights zones and moves dividers:
    /// only on the main display, whose workspace's zones those are, until
    /// zones work on every display (snap: MVP 03 Issue 13; dividers: Issue
    /// 16). A zoned window a switch shows on another display is resized to a
    /// free placement there.
    func isSnappable(_ grab: Grab) -> Bool {
        windows[grab.window]?.display == mainDisplay?.id
    }

    /// The zones of the one layout of the workspace shown on the main
    /// display, as global frames in its visible frame.
    func mainDisplayZones() -> [(id: ZoneID, frame: Frame)] {
        guard let main = mainDisplay,
            let layout = shownWorkspace(on: main.id)?.arrangements[currentConfiguration]?.zoneLayout
        else { return [] }
        return layout.zones.map {
            ($0.id, Frame(ZoneGeometry.frame(for: $0.rect.fraction, in: main.visibleFrame.rect)))
        }
    }

    /// The grab a mouse-down over `entry` starts, or nil when it arms nothing.
    private func grab(at location: CGPoint, over entry: WindowListEntry) -> Grab? {
        guard desk.view != .showingAll,
            let window = windows.values.first(where: {
                $0.binding.pid == entry.pid && $0.binding.windowID == entry.windowID
            }),
            !window.isLeftAlone, case .shown = window.visibility,
            let owner = owner(of: window.key), !isHidden(workspaces[owner].id)
        else { return nil }
        return Grab(
            window: window.key, startFrame: entry.bounds, frame: entry.bounds, cursor: location, isShiftDown: false)
    }

    /// Moves the drag on: an armed drag becomes a resize once the size
    /// changes, or a move once the origin has moved far enough at the same
    /// size; a move keeps its highlight up to date.
    private mutating func follow(to location: CGPoint, frame: Frame) {
        let tuning = DragTuning.standard
        switch drag {
        case .idle:
            break
        case .armed(var grab):
            grab.cursor = location
            grab.frame = frame
            let start = grab.startFrame
            if abs(frame.width - start.width) > tuning.sizeTolerance
                || abs(frame.height - start.height) > tuning.sizeTolerance
            {
                drag = .resizing(grab)
            } else if abs(frame.x - start.x) >= tuning.moveThreshold || abs(frame.y - start.y) >= tuning.moveThreshold {
                drag = .moving(grab, highlighted: isSnappable(grab) ? highlight(at: location, replacing: nil) : nil)
            } else {
                drag = .armed(grab)
            }
        case .moving(var grab, let highlighted):
            grab.cursor = location
            grab.frame = frame
            drag = .moving(
                grab, highlighted: isSnappable(grab) ? highlight(at: location, replacing: highlighted) : nil)
        case .resizing(var grab):
            grab.cursor = location
            grab.frame = frame
            drag = .resizing(grab)
        }
    }

    /// The zone to highlight with the cursor at `location`: the smallest zone
    /// under it. Once the cursor has left `current`, the highlight stays
    /// there until the cursor is the highlight inset outside it; inside
    /// `current`, it moves to a smaller zone within once the cursor is the
    /// inset inside that zone. Under no zone there is none.
    private func highlight(at location: CGPoint, replacing current: ZoneID?) -> ZoneID? {
        let inset = DragTuning.standard.highlightInset
        let zones = mainDisplayZones()
        guard let index = ZoneGeometry.smallestZone(at: location, in: zones.map(\.frame.rect)) else { return nil }
        let candidate = zones[index]
        guard let current, current != candidate.id,
            let currentRect = zones.first(where: { $0.id == current })?.frame.rect
        else { return candidate.id }
        // Measured from the zone the cursor left, not into the candidate, so
        // a candidate edge on the menu bar, the Dock or a screen edge never
        // holds the highlight back. Positive outside `current`.
        let outside = max(
            currentRect.minX - location.x, location.x - currentRect.maxX,
            currentRect.minY - location.y, location.y - currentRect.maxY)
        if outside > 0 { return outside < inset ? current : candidate.id }
        let zone = candidate.frame.rect
        let depth = min(location.x - zone.minX, zone.maxX - location.x, location.y - zone.minY, zone.maxY - location.y)
        return depth >= inset ? candidate.id : current
    }
}
