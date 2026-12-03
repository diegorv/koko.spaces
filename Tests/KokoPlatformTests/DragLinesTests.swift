import CoreGraphics
import KokoCore
import KokoPlatform
import Testing
import os

private let laptopID = DisplayID(uuid: "37D8832A", index: 0)
private let aboveID = DisplayID(uuid: "9C1F04B2", index: 0)
private let laptop = Display(
    id: laptopID, frame: Frame(x: 0, y: 0, width: 1512, height: 982),
    visibleFrame: Frame(x: 0, y: 33, width: 1512, height: 949), isMain: true, isBuiltIn: true)
private let above = Display(
    id: aboveID, frame: Frame(x: 0, y: -1080, width: 1920, height: 1080),
    visibleFrame: Frame(x: 0, y: -1080, width: 1920, height: 1080), isMain: false)
private let one = WorkspaceID(rawValue: 1)
private let two = WorkspaceID(rawValue: 2)
private let key7 = WindowKey(rawValue: 7)
private let member4 = MemberID(rawValue: 4)
private let zone3 = ZoneID(rawValue: 3)
private let zone4 = ZoneID(rawValue: 4)
private let terminal = BundleID(rawValue: "com.apple.Terminal")
private let frame7 = Frame(x: 40, y: 60, width: 800, height: 500)
private let dropped = Frame(x: 300, y: 300, width: 800, height: 500)
private let rightHalf = Frame(x: 756, y: 33, width: 756, height: 949)
private let both = DisplayConfigurationID(displays: [laptopID, aboveID])
private let halves = ZoneLayout(zones: [
    Zone(id: zone3, rect: ZoneRect(0, 0, 0.5, 1)), Zone(id: zone4, rect: ZoneRect(0.5, 0, 0.5, 1)),
])

/// Two displays: workspace 1 on the laptop, in halves (zones 3 and 4),
/// holds Terminal's window 7 as member 4, free; workspace 2 on the display
/// above is empty. No drag.
private func desk() -> WorkspaceState {
    var state = WorkspaceState()
    state.displays = [laptop, above]
    state.workspaces = [
        Workspace(
            id: one, number: 1, name: "Mail", members: [member4: Member(id: member4, app: terminal, window: key7)],
            arrangements: [
                both: Arrangement(zoneLayout: halves, placements: [member4: .free(frame: frame7, display: laptopID)])
            ]),
        Workspace(
            id: two, number: 2, name: "Web", arrangements: [both: Arrangement(zoneLayout: nil, placements: [:])]),
    ]
    state.desk = Desk(shown: [laptopID: one, aboveID: two], view: .normal)
    state.windows = [
        key7: TrackedWindow(
            key: key7, binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 306),
            fingerprint: Fingerprint(app: terminal, title: "zsh"), display: laptopID,
            visibility: .shown(frame: frame7), isLeftAlone: false)
    ]
    return state
}

private func grab(shift: Bool = false, to frame: Frame = dropped) -> Grab {
    Grab(window: key7, startFrame: frame7, frame: frame, cursor: frame.center, isShiftDown: shift)
}

/// `state` during the drag `drag`.
private func during(_ drag: DragState, _ state: WorkspaceState = desk()) -> WorkspaceState {
    var state = state
    state.drag = drag
    return state
}

private func drop(_ before: WorkspaceState, _ after: WorkspaceState) -> (level: OSLogType, text: String)? {
    DragLines.drop(before: before, after: after, index: 12)
}

/// The mouse-up's lines for `before` released at `location` with the window at
/// `frame`, `after` being what the core's own `handle` made of it.
private func released(
    _ before: WorkspaceState, at location: CGPoint, frame: Frame
) -> (state: WorkspaceState, armed: String?, drop: (level: OSLogType, text: String)?) {
    var after = before
    _ = after.handle(.pointer(.up(location: location, frame: frame)))
    let lines = DragLines.mouseUp(before: before, location: location, frame: frame, after: after, index: 12)
    return (after, lines.armed, lines.drop)
}

private func placement(in state: WorkspaceState, of workspace: Int = 0) -> Placement? {
    state.workspaces[workspace].arrangements[both]?.placements[member4]
}

struct DragLinesTests {
    // MARK: Armed

    @Test func `an armed drag that becomes a move or a resize writes the change of case`() {
        let armed = DragState.armed(grab(to: frame7))
        #expect(
            DragLines.armed(before: armed, after: .moving(grab(), highlighted: nil), index: 12)
                == "12 drag window 7 armed -> moving")
        #expect(
            DragLines.armed(before: armed, after: .resizing(grab()), index: 12) == "12 drag window 7 armed -> resizing")
    }

    @Test func `a drag that stays in its case writes no armed line`() {
        #expect(DragLines.armed(before: .armed(grab(to: frame7)), after: .armed(grab()), index: 12) == nil)
        #expect(
            DragLines.armed(
                before: .moving(grab(), highlighted: nil), after: .moving(grab(), highlighted: zone4), index: 12)
                == nil)
        #expect(DragLines.armed(before: .resizing(grab()), after: .resizing(grab()), index: 12) == nil)
        #expect(DragLines.armed(before: .idle, after: .idle, index: 12) == nil)
    }

    // MARK: No drop

    @Test func `a mouse-up with no move or resize under way writes no drop line`() {
        #expect(drop(desk(), desk()) == nil)
        #expect(drop(during(.armed(grab(to: frame7))), desk()) == nil)
    }

    // MARK: Outcomes

    @Test func `a move dropped on a highlighted zone snapped there`() {
        var after = desk()
        after.workspaces[0].arrangements[both]?.placements[member4] = .zone(id: zone4, display: laptopID)
        after.windows[key7]?.visibility = .shown(frame: rightHalf)
        let line = drop(during(.moving(grab(), highlighted: zone4)), after)
        #expect(line?.text == "12 drop window 7 move shift n highlight 4 zones 2 -> snapped zone 4 display 37D8832A#0")
        #expect(line?.level == .default)
    }

    @Test func `a move dropped back on the zone it was in snapped there though nothing changed`() {
        var state = desk()
        state.workspaces[0].arrangements[both]?.placements[member4] = .zone(id: zone4, display: laptopID)
        state.windows[key7]?.visibility = .shown(frame: rightHalf)
        #expect(
            drop(during(.moving(grab(), highlighted: zone4), state), state)?.text
                == "12 drop window 7 move shift n highlight 4 zones 2 -> snapped zone 4 display 37D8832A#0")
        // With no zone highlighted, the same unchanged drop did nothing.
        #expect(
            drop(during(.moving(grab(), highlighted: nil), state), state)?.text
                == "12 drop window 7 move shift n highlight none zones 2 -> nothing")
    }

    @Test func `a move that changed the window's display and workspace crossed`() {
        var after = desk()
        after.windows[key7]?.display = aboveID
        after.windows[key7]?.visibility = .shown(frame: Frame(x: 300, y: -800, width: 800, height: 500))
        after.workspaces[0].members[member4] = nil
        after.workspaces[0].arrangements[both]?.placements[member4] = nil
        after.workspaces[1].members[member4] = Member(id: member4, app: terminal, window: key7)
        after.workspaces[1].arrangements[both]?.placements[member4] = .free(
            frame: Frame(x: 300, y: -800, width: 800, height: 500), display: aboveID)
        #expect(
            drop(during(.moving(grab(), highlighted: nil)), after)?.text
                == "12 drop window 7 move shift n highlight none zones 2 -> crossed display 9C1F04B2#0 ws 2")
    }

    @Test func `a resize that changed the zone layout moved the dividers`() {
        var before = desk()
        before.workspaces[0].arrangements[both]?.placements[member4] = .zone(id: zone3, display: laptopID)
        var after = before
        after.workspaces[0].arrangements[both]?.zoneLayout = ZoneLayout(zones: [
            Zone(id: zone3, rect: ZoneRect(0, 0, 0.6, 1)), Zone(id: zone4, rect: ZoneRect(0.6, 0, 0.4, 1)),
        ])
        after.windows[key7]?.visibility = .shown(frame: Frame(x: 0, y: 33, width: 907, height: 949))
        let resized = Frame(x: 0, y: 33, width: 907, height: 949)
        #expect(
            drop(during(.resizing(grab(to: resized)), before), after)?.text
                == "12 drop window 7 resize shift n highlight none zones 2 -> dividers moved layout [3:0,0,0.5,1 4:0.5,0,0.5,1] -> [3:0,0,0.6,1 4:0.6,0,0.4,1]"
        )
    }

    @Test func `a drop recorded free on the window's own display is free`() {
        var after = desk()
        after.workspaces[0].arrangements[both]?.placements[member4] = .free(frame: dropped, display: laptopID)
        after.windows[key7]?.visibility = .shown(frame: dropped)
        #expect(
            drop(during(.moving(grab(shift: true), highlighted: zone4)), after)?.text
                == "12 drop window 7 move shift y highlight 4 zones 2 -> free")
        #expect(
            drop(during(.resizing(grab())), after)?.text
                == "12 drop window 7 resize shift n highlight none zones 2 -> free")
    }

    @Test func `a drop that changed nothing did nothing`() {
        let line = drop(during(.moving(grab(), highlighted: nil)), desk())
        #expect(line?.text == "12 drop window 7 move shift n highlight none zones 2 -> nothing")
        #expect(line?.level == .default)
    }

    @Test func `a drop the guard refused stayed, for the guard's reason`() {
        var showingAll = desk()
        showingAll.desk.view = .showingAll
        var parked = desk()
        parked.windows[key7]?.visibility = .parked(lastShown: frame7)
        var untracked = desk()
        untracked.windows[key7] = nil
        var noOwner = desk()
        noOwner.workspaces[0].members[member4] = nil
        var hidden = desk()
        hidden.desk.shown[laptopID] = two
        hidden.desk.shown[aboveID] = nil

        let moving = DragState.moving(grab(), highlighted: zone4)
        #expect(
            drop(during(moving, showingAll), showingAll)?.text
                == "12 drop window 7 move shift n highlight 4 zones 2 -> stayed: show all")
        #expect(
            drop(during(moving, parked), parked)?.text
                == "12 drop window 7 move shift n highlight 4 zones 2 -> stayed: not shown")
        #expect(
            drop(during(moving, untracked), untracked)?.text
                == "12 drop window 7 move shift n highlight 4 zones 2 -> stayed: not shown")
        #expect(
            drop(during(moving, noOwner), noOwner)?.text
                == "12 drop window 7 move shift n highlight 4 zones 2 -> stayed: no owner")
        // The laptop shows workspace 2 now, which has no zone layout.
        #expect(
            drop(during(moving, hidden), hidden)?.text
                == "12 drop window 7 move shift n highlight 4 zones 0 -> stayed: hidden workspace")
    }

    // MARK: Not recorded

    @Test func `a free drop into a workspace with no arrangement for the configuration is an error`() {
        var before = desk()
        before.workspaces[0].arrangements[both] = nil
        var after = before
        after.windows[key7]?.visibility = .shown(frame: dropped)
        let line = drop(during(.moving(grab(), highlighted: nil), before), after)
        #expect(
            line?.text
                == "12 drop window 7 free placement not recorded: ws 1 has no arrangement for 37D8832A#0,9C1F04B2#0; highlight none zones 0"
        )
        #expect(line?.level == .error)
        // A drop that left the window where it was recorded nothing either way.
        let still = drop(during(.moving(grab(), highlighted: nil), before), before)
        #expect(still?.text == "12 drop window 7 move shift n highlight none zones 0 -> nothing")
        #expect(still?.level == .default)
    }

    // MARK: Through the core's own drop

    @Test func `a snap back into the window's own zone after the highlight changed on the up is a snap`() {
        var before = desk()
        before.workspaces[0].arrangements[both]?.placements[member4] = .zone(id: zone4, display: laptopID)
        before.windows[key7]?.visibility = .shown(frame: rightHalf)
        let grab = Grab(
            window: key7, startFrame: rightHalf, frame: dropped, cursor: CGPoint(x: 300, y: 500), isShiftDown: false)
        let up = released(
            during(.moving(grab, highlighted: zone3), before), at: CGPoint(x: 1_200, y: 500), frame: dropped)
        #expect(placement(in: up.state) == .zone(id: zone4, display: laptopID))
        #expect(up.armed == nil)
        #expect(
            up.drop?.text == "12 drop window 7 move shift n highlight 4 zones 2 -> snapped zone 4 display 37D8832A#0")
    }

    @Test func `a mouse-up that makes the move writes the armed line and the drop it snapped`() {
        let up = released(during(.armed(grab(to: frame7))), at: CGPoint(x: 560, y: 310), frame: dropped)
        #expect(placement(in: up.state) == .zone(id: zone3, display: laptopID))
        #expect(up.armed == "12 drag window 7 armed -> moving")
        #expect(
            up.drop?.text == "12 drop window 7 move shift n highlight 3 zones 2 -> snapped zone 3 display 37D8832A#0")
    }

    @Test func `a mouse-up that makes the resize writes the armed line and the drop it recorded`() {
        let wider = Frame(x: 40, y: 60, width: 900, height: 500)
        let up = released(during(.armed(grab(to: frame7))), at: CGPoint(x: 940, y: 310), frame: wider)
        #expect(up.armed == "12 drag window 7 armed -> resizing")
        #expect(up.drop?.text == "12 drop window 7 resize shift n highlight none zones 2 -> free")
    }

    @Test func `a click that never moved writes neither line`() {
        let up = released(during(.armed(grab(to: frame7))), at: CGPoint(x: 400, y: 70), frame: frame7)
        #expect(up.armed == nil)
        #expect(up.drop == nil)
    }

    @Test func `a free drop the core recorded is free`() {
        let moving = during(.moving(grab(shift: true), highlighted: nil))
        let up = released(moving, at: dropped.center, frame: dropped)
        #expect(placement(in: up.state) == .free(frame: dropped, display: laptopID))
        #expect(up.drop?.text == "12 drop window 7 move shift y highlight 3 zones 2 -> free")
    }

    @Test func `a resize the core turned into a divider move moved the dividers`() {
        var before = desk()
        before.workspaces[0].arrangements[both]?.placements[member4] = .zone(id: zone3, display: laptopID)
        let leftHalf = Frame(x: 0, y: 33, width: 756, height: 949)
        before.windows[key7]?.visibility = .shown(frame: leftHalf)
        let wider = Frame(x: 0, y: 33, width: 907, height: 949)
        let grab = Grab(
            window: key7, startFrame: leftHalf, frame: leftHalf, cursor: CGPoint(x: 756, y: 500), isShiftDown: false)
        let up = released(during(.resizing(grab), before), at: CGPoint(x: 907, y: 500), frame: wider)
        #expect(up.state.workspaces[0].arrangements[both]?.zoneLayout != halves)
        #expect(
            up.drop?.text
                == "12 drop window 7 resize shift n highlight none zones 2 -> dividers moved layout [3:0,0,0.5,1 4:0.5,0,0.5,1] -> [3:0,0,0.6,1 4:0.6,0,0.4,1]"
        )
    }

    @Test func `a move the core carried to the other display's workspace crossed`() {
        let onAbove = Frame(x: 300, y: -800, width: 800, height: 500)
        let up = released(
            during(.moving(grab(), highlighted: nil)), at: CGPoint(x: 700, y: -550), frame: onAbove)
        #expect(up.state.windows[key7]?.display == aboveID)
        #expect(
            up.drop?.text == "12 drop window 7 move shift n highlight none zones 0 -> crossed display 9C1F04B2#0 ws 2")
    }

    @Test func `a free drop the core could not record writes the error line`() {
        var before = desk()
        before.workspaces[0].arrangements[both] = nil
        let up = released(during(.moving(grab(), highlighted: nil), before), at: dropped.center, frame: dropped)
        #expect(up.drop?.level == .error)
        #expect(
            up.drop?.text
                == "12 drop window 7 free placement not recorded: ws 1 has no arrangement for 37D8832A#0,9C1F04B2#0; highlight none zones 0"
        )
    }
}
