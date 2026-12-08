import CoreGraphics

extension WorkspaceState {
    /// The drag tracker: follows a drag from mouse-down to drop (idle, armed,
    /// moving, resizing). A mouse-down arms only over a shown member of a
    /// workspace shown on some display, never during show all (OQ-4); a
    /// parked window is never armed. Mouse-up always returns to idle. Every
    /// mouse-down, over a window or the bare desktop, makes the display under
    /// it the focused display, and one over the bare desktop is remembered
    /// (`desktopClickDisplay`); one on no display leaves both. A mouse-up
    /// hands out what its drop did (`DropReport`) in `dropped`.
    mutating func track(
        _ pointer: PointerEvent, acceptedFreePlacement: inout WindowKey?, dropped: inout DropReport?
    ) -> [Effect] {
        switch pointer {
        case .down(let location, let window, let windowsUnderCursor):
            unfollowedWindows = windowsUnderCursor
            if let display = displays.first(where: { $0.frame.rect.contains(location) }) {
                focusedDisplay = display.id
                desktopClickDisplay = window == nil ? display.id : nil
                desktopClickSawNoTrackedFront = false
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
            let followed = drag
            let result = drop(acceptedFreePlacement: &acceptedFreePlacement)
            dropped = DropReport(drag: followed, outcome: result.outcome)
            return result.effects
        }
    }

    /// The `pointer` drop rule (the spec's "Core rules"). A move without ⇧
    /// onto a highlighted zone of the display under the cursor snaps: the
    /// window first crosses to the workspace shown there when that display
    /// is not its own or shows another workspace than its own (`cross`),
    /// whatever display holds its dropped frame's centre, then the placement
    /// becomes the zone in that workspace, whose layout the zone is from, and
    /// the window is restored to the zone's frame. A display can show another
    /// workspace than its own window's while invariant 4 waits for a desk
    /// re-assert (a display change seen with the button down). A resize
    /// without ⇧ of a window placed in a zone by an edge inside the zone
    /// layout moves that edge's divider (`moveDividers`) on the window's own
    /// display, wherever the cursor ends. Any other move dropped
    /// with the cursor on another display than the window's own crosses to
    /// the workspace shown there with a free placement at the dropped frame
    /// (`cross`), when that frame is centred there too; otherwise it changes
    /// nothing. Only a drop changes a window's workspace this way: one
    /// another app or macOS moves is put back (`putBack`). A move with ⇧ or
    /// outside every zone, or any other resize,
    /// records a free placement at the dropped frame on the window's own
    /// display (`TrackedWindow.display`) in the workspace it is a member of.
    /// Only in build mode on the build display (`seatsOnSnap`) does a snap
    /// seat the app in its zone and a free placement make the app's seat
    /// there follow (`reseat`); elsewhere a drop changes no seat. A divider
    /// move keeps every seat.
    /// A click that never moved changes nothing. A free frame dropped over
    /// the bar is moved below it on the display it lands on
    /// (`Display.keptBelowBar`), recorded there and restored there.
    ///
    /// A free frame whose centre is not on the window's own display is never
    /// recorded there (invariant 6): with the cursor on the window's own
    /// display and the centre on another, the window crosses to the
    /// workspace shown where its centre is, since the next observation puts
    /// back a window that only it sees on another display (`putBack`). A
    /// tall window dropped freely with the cursor on another display and
    /// its centre on its own changes nothing, and the next observation
    /// records it there; with its centre on no display, nothing changes.
    ///
    /// Every return names the branch it took (`DropReport.Outcome`); nil
    /// only with no move or resize under way.
    private mutating func drop(
        acceptedFreePlacement: inout WindowKey?
    ) -> (effects: [Effect], outcome: DropReport.Outcome?) {
        let grab: Grab
        switch drag {
        case .idle, .armed: return ([], nil)
        case .moving(let held, _), .resizing(let held): grab = held
        }
        guard desk.view != .showingAll else { return ([], .stayed(.showAll)) }
        guard let window = windows[grab.window], case .shown = window.visibility else {
            return ([], .stayed(.notShown))
        }
        guard let own = displays.first(where: { $0.id == window.display }) else {
            return ([], .stayed(.displayNotConnected))
        }
        guard let workspace = owner(of: grab.window),
            let member = workspaces[workspace].members.values.first(where: { $0.window == grab.window })?.id
        else { return ([], .stayed(.noOwner)) }
        guard !isHidden(workspaces[workspace].id) else { return ([], .stayed(.hiddenWorkspace)) }

        let configuration = currentConfiguration
        let underCursor = displays.first(where: { $0.frame.rect.contains(grab.cursor) })
        if !grab.isShiftDown, case .moving(_, let highlighted?) = drag, let target = underCursor,
            let zone = zones(on: target.id).first(where: { $0.id == highlighted })
        {
            if target.id != own.id || desk.shown[target.id] != workspaces[workspace].id {
                cross(grab.window, to: target, at: zone.frame)
            }
            guard let owner = owner(of: grab.window) else { return ([], .nothing) }
            let effects = snap(
                grab.window, member: member, ofWorkspaceAt: owner, to: zone, on: target.id,
                seatsApp: seatsOnSnap(on: target.id))
            return (effects, .snapped(zone: zone.id, display: target.id))
        }
        if case .moving = drag, let destination = underCursor, destination.id != own.id {
            guard destination.frame.rect.contains(grab.frame.center) else { return ([], .nothing) }
            let placed = destination.keptBelowBar(grab.frame)
            let crossed = cross(grab.window, to: destination, at: placed)
            acceptedFreePlacement = grab.window
            return (
                placed == grab.frame ? [] : [.restore(window: grab.window, binding: window.binding, frame: placed)],
                outcome(ofCrossing: crossed, to: destination.id)
            )
        }
        if !grab.isShiftDown, case .resizing = drag,
            let restores = moveDividers(for: grab, of: member, in: workspace, on: own)
        {
            return (restores, .movedDividers(workspace: workspaces[workspace].id))
        }
        if !own.frame.rect.contains(grab.frame.center) {
            guard let holder = displays.first(where: { $0.frame.rect.contains(grab.frame.center) }) else {
                return ([], .nothing)
            }
            let placed = holder.keptBelowBar(grab.frame)
            let crossed = cross(grab.window, to: holder, at: placed)
            acceptedFreePlacement = grab.window
            return (
                placed == grab.frame ? [] : [.restore(window: grab.window, binding: window.binding, frame: placed)],
                outcome(ofCrossing: crossed, to: holder.id)
            )
        }
        let placed = own.keptBelowBar(grab.frame)
        let isRecorded = workspaces[workspace].arrangements[configuration] != nil
        workspaces[workspace].arrangements[configuration]?.placements[member] = .free(frame: placed, display: own.id)
        if seatsOnSnap(on: own.id), let app = workspaces[workspace].members[member]?.app {
            reseat(app, ofWorkspaceAt: workspace)
        }
        windows[grab.window]?.visibility = .shown(frame: placed)
        acceptedFreePlacement = grab.window
        return (
            placed == grab.frame ? [] : [.restore(window: grab.window, binding: window.binding, frame: placed)],
            isRecorded
                ? .free : .freeNotRecorded(workspace: workspaces[workspace].id, configuration: configuration)
        )
    }

    /// `crossed` to the workspace `display` shows when `cross` did cross;
    /// `nothing` when it refused.
    private func outcome(ofCrossing didCross: Bool, to display: DisplayID) -> DropReport.Outcome {
        guard didCross, let workspace = desk.shown[display] else { return .nothing }
        return .crossed(display: display, workspace: workspace)
    }

    /// The divider half of the drop rule for a resize of a member placed in a
    /// zone of its workspace's layout, whatever display the placement names,
    /// on `display`, the grabbed window's own (it cannot change while the
    /// button is down): each edge of the window that moved and lies
    /// inside the layout moves its divider to where it was dropped, left,
    /// right, top, bottom in turn, each on the zones the previous one left.
    /// Which zone edge a window edge is comes from the zone, so a window not
    /// exactly at its zone frame still resolves. The member keeps its zone,
    /// zone ids and accordion marks are kept, and the dropped window and
    /// every other shown member placed in a zone whose rect changed are
    /// restored to their `zoneFrame` in `display`'s visible frame, in
    /// window-key order. Nil when no edge inside the layout moved, which
    /// leaves the drop a free placement.
    private mutating func moveDividers(
        for grab: Grab, of member: MemberID, in workspace: Int, on display: Display
    ) -> [Effect]? {
        let configuration = currentConfiguration
        guard let arrangement = workspaces[workspace].arrangements[configuration],
            case .zone(let id, _) = arrangement.placements[member],
            let layout = arrangement.zoneLayout,
            let index = layout.zones.firstIndex(where: { $0.id == id }),
            let dropped = ZoneGeometry.fraction(of: grab.frame.rect, in: display.visibleFrame.rect)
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
        let newZones = zip(layout.zones, rects).map { Zone(id: $0.id, rect: $1, accordion: $0.accordion) }
        workspaces[workspace].arrangements[configuration]?.zoneLayout = ZoneLayout(zones: newZones)

        var targets: [WindowKey: Frame] = [:]
        for (placed, placement) in arrangement.placements {
            guard case .zone(let zone, _) = placement, placed == member || changed.contains(zone),
                let key = workspaces[workspace].members[placed]?.window,
                let newZone = newZones.first(where: { $0.id == zone })
            else { continue }
            targets[key] = zoneFrame(of: key, in: newZone, of: workspaces[workspace], on: display)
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

    /// The zones of the one layout of the workspace shown on `display`, as
    /// global frames in that display's visible frame; none when it shows no
    /// workspace or is not connected.
    func zones(on display: DisplayID) -> [(id: ZoneID, frame: Frame)] {
        guard let shown = displays.first(where: { $0.id == display }),
            let layout = shownWorkspace(on: display)?.arrangements[currentConfiguration]?.zoneLayout
        else { return [] }
        return layout.zones.map {
            ($0.id, Frame(ZoneGeometry.frame(for: $0.rect.fraction, in: shown.visibleFrame.rect)))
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
                drag = .moving(grab, highlighted: highlight(at: location, replacing: nil))
            } else {
                drag = .armed(grab)
            }
        case .moving(var grab, let highlighted):
            grab.cursor = location
            grab.frame = frame
            drag = .moving(grab, highlighted: highlight(at: location, replacing: highlighted))
        case .resizing(var grab):
            grab.cursor = location
            grab.frame = frame
            drag = .resizing(grab)
        }
    }

    /// The zone to highlight with the cursor at `location`: the smallest zone
    /// under it among the zones of the display under the cursor (`zones(on:)`).
    /// Once the cursor has left `current`, the highlight stays there until
    /// the cursor is the highlight inset outside it; inside `current`, it
    /// moves to a smaller zone within once the cursor is the inset inside
    /// that zone. `current` is looked up among that display's zones only, so
    /// a zone of a display the cursor has left is never kept. Under no zone,
    /// or with the cursor on no display, there is none.
    private func highlight(at location: CGPoint, replacing current: ZoneID?) -> ZoneID? {
        let inset = DragTuning.standard.highlightInset
        guard let display = displays.first(where: { $0.frame.rect.contains(location) }) else { return nil }
        let zones = zones(on: display.id)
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
