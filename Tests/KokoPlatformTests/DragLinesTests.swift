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

/// The drop line of a report of `drag` and `outcome`, for a mouse-up that
/// turned `before` into `after`.
private func drop(
    _ drag: DragState, _ outcome: DropReport.Outcome?, before: WorkspaceState = desk(),
    after: WorkspaceState = desk()
) -> (level: OSLogType, text: String)? {
    DragLines.drop(DropReport(drag: drag, outcome: outcome), before: before, after: after, index: 12)
}

/// The mouse-up's lines for `before` released at `location` with the window at
/// `frame`, `after` and the report being what the core's own `handle` made of it.
private func released(
    _ before: WorkspaceState, at location: CGPoint, frame: Frame
) -> (state: WorkspaceState, effects: [Effect], armed: String?, drop: (level: OSLogType, text: String)?) {
    var after = before
    var placed: WindowKey?
    var report: DropReport?
    let effects = after.handle(
        .pointer(.up(location: location, frame: frame)), acceptedFreePlacement: &placed, dropped: &report)
    let lines = DragLines.mouseUp(report, before: before, after: after, index: 12)
    return (after, effects, lines.armed, lines.drop)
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
        #expect(drop(.idle, nil) == nil)
        #expect(drop(.armed(grab(to: frame7)), nil) == nil)
    }

    // MARK: Outcomes

    @Test func `a move dropped on a highlighted zone snapped there`() {
        var after = desk()
        after.workspaces[0].arrangements[both]?.placements[member4] = .zone(id: zone4, display: laptopID)
        after.windows[key7]?.visibility = .shown(frame: rightHalf)
        let line = drop(.moving(grab(), highlighted: zone4), .snapped(zone: zone4, display: laptopID), after: after)
        #expect(line?.text == "12 drop window 7 move shift n highlight 4 zones 2 -> snapped zone 4 display 37D8832A#0")
        #expect(line?.level == .default)
    }

    @Test func `a move dropped back on the zone it was in snapped there though nothing changed`() {
        var state = desk()
        state.workspaces[0].arrangements[both]?.placements[member4] = .zone(id: zone4, display: laptopID)
        state.windows[key7]?.visibility = .shown(frame: rightHalf)
        #expect(
            drop(
                .moving(grab(), highlighted: zone4), .snapped(zone: zone4, display: laptopID), before: state,
                after: state)?.text
                == "12 drop window 7 move shift n highlight 4 zones 2 -> snapped zone 4 display 37D8832A#0")
    }

    @Test func `a move that changed the window's display and workspace crossed`() {
        #expect(
            drop(.moving(grab(), highlighted: nil), .crossed(display: aboveID, workspace: two))?.text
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
            drop(.resizing(grab(to: resized)), .movedDividers(workspace: one), before: before, after: after)?.text
                == "12 drop window 7 resize shift n highlight none zones 2 -> dividers moved layout [3:0,0,0.5,1 4:0.5,0,0.5,1] -> [3:0,0,0.6,1 4:0.6,0,0.4,1]"
        )
    }

    @Test func `a resize that left the zone layout as it was kept the dividers`() {
        var state = desk()
        state.workspaces[0].arrangements[both]?.placements[member4] = .zone(id: zone3, display: laptopID)
        let resized = Frame(x: 0, y: 33, width: 741, height: 949)
        #expect(
            drop(.resizing(grab(to: resized)), .movedDividers(workspace: one), before: state, after: state)?.text
                == "12 drop window 7 resize shift n highlight none zones 2 -> dividers kept layout [3:0,0,0.5,1 4:0.5,0,0.5,1]"
        )
    }

    @Test func `a drop recorded free on the window's own display is free`() {
        var after = desk()
        after.workspaces[0].arrangements[both]?.placements[member4] = .free(frame: dropped, display: laptopID)
        after.windows[key7]?.visibility = .shown(frame: dropped)
        #expect(
            drop(.moving(grab(shift: true), highlighted: zone4), .free, after: after)?.text
                == "12 drop window 7 move shift y highlight 4 zones 2 -> free")
        #expect(
            drop(.resizing(grab()), .free, after: after)?.text
                == "12 drop window 7 resize shift n highlight none zones 2 -> free")
    }

    @Test func `a drop that changed nothing did nothing`() {
        let line = drop(.moving(grab(), highlighted: nil), .nothing)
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
        var notConnected = desk()
        notConnected.windows[key7]?.display = DisplayID(uuid: "5E2A90C4", index: 0)
        var noOwner = desk()
        noOwner.workspaces[0].members[member4] = nil
        var hidden = desk()
        hidden.desk.shown[laptopID] = two
        hidden.desk.shown[aboveID] = nil

        let moving = DragState.moving(grab(), highlighted: zone4)
        func stayed(_ refusal: DropReport.Refusal, _ state: WorkspaceState) -> String? {
            drop(moving, .stayed(refusal), before: state, after: state)?.text
        }
        #expect(
            stayed(.showAll, showingAll) == "12 drop window 7 move shift n highlight 4 zones 2 -> stayed: show all")
        #expect(stayed(.notShown, parked) == "12 drop window 7 move shift n highlight 4 zones 2 -> stayed: not shown")
        #expect(
            stayed(.notShown, untracked) == "12 drop window 7 move shift n highlight 4 zones 2 -> stayed: not shown")
        #expect(
            stayed(.displayNotConnected, notConnected)
                == "12 drop window 7 move shift n highlight 4 zones 2 -> stayed: display not connected")
        #expect(stayed(.noOwner, noOwner) == "12 drop window 7 move shift n highlight 4 zones 2 -> stayed: no owner")
        // The laptop shows workspace 2 now, which has no zone layout.
        #expect(
            stayed(.hiddenWorkspace, hidden)
                == "12 drop window 7 move shift n highlight 4 zones 0 -> stayed: hidden workspace")
    }

    // MARK: Not recorded

    @Test func `a free drop into a workspace with no arrangement for the configuration is an error`() {
        var before = desk()
        before.workspaces[0].arrangements[both] = nil
        var after = before
        after.windows[key7]?.visibility = .shown(frame: dropped)
        let line = drop(
            .moving(grab(), highlighted: nil), .freeNotRecorded(workspace: one, configuration: both), before: before,
            after: after)
        #expect(
            line?.text
                == "12 drop window 7 free placement not recorded: ws 1 has no arrangement for 37D8832A#0,9C1F04B2#0; highlight none zones 0"
        )
        #expect(line?.level == .error)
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

    @Test func `a free drop at the same frame the core could not record writes the error line`() {
        var before = desk()
        before.workspaces[0].arrangements[both] = nil
        let up = released(during(.moving(grab(to: frame7), highlighted: nil), before), at: frame7.center, frame: frame7)
        #expect(up.state.windows[key7]?.visibility == .shown(frame: frame7))
        #expect(up.drop?.level == .error)
        #expect(
            up.drop?.text
                == "12 drop window 7 free placement not recorded: ws 1 has no arrangement for 37D8832A#0,9C1F04B2#0; highlight none zones 0"
        )
    }

    @Test func `a shift move the core put back onto its own free frame is free`() {
        let up = released(
            during(.moving(grab(shift: true, to: frame7), highlighted: nil)), at: frame7.center, frame: frame7)
        #expect(placement(in: up.state) == .free(frame: frame7, display: laptopID))
        #expect(up.effects == [])
        #expect(up.drop?.text == "12 drop window 7 move shift y highlight 3 zones 2 -> free")
    }

    @Test func `a middle edge the core's magnet put back at the half kept the dividers`() {
        var before = desk()
        before.workspaces[0].arrangements[both]?.placements[member4] = .zone(id: zone3, display: laptopID)
        let leftHalf = Frame(x: 0, y: 33, width: 756, height: 949)
        before.windows[key7]?.visibility = .shown(frame: leftHalf)
        // 49 percent of the visible width: the magnet holds the divider at the half.
        let nearHalf = Frame(x: 0, y: 33, width: 741, height: 949)
        let grab = Grab(
            window: key7, startFrame: leftHalf, frame: leftHalf, cursor: CGPoint(x: 756, y: 500), isShiftDown: false)
        let up = released(during(.resizing(grab), before), at: CGPoint(x: 741, y: 500), frame: nearHalf)
        #expect(up.state.workspaces[0].arrangements[both]?.zoneLayout == halves)
        #expect(
            up.effects == [
                .restore(
                    window: key7, binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 306), frame: leftHalf)
            ])
        #expect(
            up.drop?.text
                == "12 drop window 7 resize shift n highlight none zones 2 -> dividers kept layout [3:0,0,0.5,1 4:0.5,0,0.5,1]"
        )
    }
}
