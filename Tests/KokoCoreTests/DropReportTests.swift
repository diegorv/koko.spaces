import CoreGraphics
import KokoCore
import Testing

private let laptopID = DisplayID(uuid: "37D8832A", index: 0)
private let aboveID = DisplayID(uuid: "9C1F04B2", index: 0)
private let goneID = DisplayID(uuid: "5E2A90C4", index: 0)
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
private let binding7 = LiveBinding(pid: 501, processStart: 5_010, windowID: 306)
private let frame7 = Frame(x: 40, y: 60, width: 800, height: 500)
private let dropped = Frame(x: 300, y: 300, width: 800, height: 500)
/// Centred on the display above, at (700, -550).
private let onAbove = Frame(x: 300, y: -800, width: 800, height: 500)
private let both = DisplayConfigurationID(displays: [laptopID, aboveID])
private let halves = ZoneLayout(zones: [
    Zone(id: zone3, rect: ZoneRect(0, 0, 0.5, 1)), Zone(id: zone4, rect: ZoneRect(0.5, 0, 0.5, 1)),
])

/// Two displays: workspace 1 on the laptop, in halves (zones 3 and 4),
/// holds Terminal's window 7 as member 4, free at `frame7`; workspace 2 on
/// the display above is empty. No drag.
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
            key: key7, binding: binding7, fingerprint: Fingerprint(app: terminal, title: "zsh"), display: laptopID,
            visibility: .shown(frame: frame7), isLeftAlone: false)
    ]
    return state
}

/// `state` during a move of window 7 from `frame7`, with ⇧ when `shift`.
private func moving(_ state: WorkspaceState = desk(), shift: Bool = false) -> WorkspaceState {
    var state = state
    state.drag = .moving(
        Grab(window: key7, startFrame: frame7, frame: frame7, cursor: frame7.center, isShiftDown: shift),
        highlighted: nil)
    return state
}

/// `state` during a resize of window 7 from `start`.
private func resizing(_ state: WorkspaceState = desk(), from start: Frame = frame7) -> WorkspaceState {
    var state = state
    state.drag = .resizing(
        Grab(window: key7, startFrame: start, frame: start, cursor: start.center, isShiftDown: false))
    return state
}

/// What a mouse-up did to `state`.
private struct Release {
    var effects: [Effect]
    var accepted: WindowKey?
    var report: DropReport?
}

/// Releases the button at `location` with window 7 at `frame`.
private func release(_ state: inout WorkspaceState, at location: CGPoint, frame: Frame) -> Release {
    var accepted: WindowKey?
    var report: DropReport?
    let effects = state.handle(
        .pointer(.up(location: location, frame: frame)), acceptedFreePlacement: &accepted, dropped: &report)
    return Release(effects: effects, accepted: accepted, report: report)
}

/// `state` with no drag, as a drop that changed nothing else leaves it.
private func idle(_ state: WorkspaceState) -> WorkspaceState {
    var state = state
    state.drag = .idle
    return state
}

/// The right and left halves of the laptop's visible frame.
private let rightHalf = Frame(x: 756, y: 33, width: 756, height: 949)
private let leftHalf = Frame(x: 0, y: 33, width: 756, height: 949)

/// `desk()` with window 7 snapped into the left half, zone 3.
private func inLeftHalf() -> WorkspaceState {
    var state = desk()
    state.workspaces[0].arrangements[both]?.placements[member4] = .zone(id: zone3, display: laptopID)
    state.windows[key7]?.visibility = .shown(frame: leftHalf)
    return state
}

struct DropReportTests {
    // MARK: No drop

    @Test func `a mouse-up before launch hands out no report`() {
        var state = WorkspaceState()
        let up = release(&state, at: dropped.center, frame: dropped)
        #expect(up.report == nil)
        #expect(up.effects == [])
    }

    @Test func `a mouse-up with no drag reports the idle drag and no outcome`() {
        var state = desk()
        let up = release(&state, at: dropped.center, frame: dropped)
        #expect(up.report == DropReport(drag: .idle, outcome: nil))
        #expect(up.effects == [])
        #expect(state == desk())
        #expect(state.invariantViolations() == [])
    }

    @Test func `a click that never moved reports the armed drag and no outcome`() {
        var before = desk()
        before.drag = .armed(
            Grab(window: key7, startFrame: frame7, frame: frame7, cursor: CGPoint(x: 400, y: 70), isShiftDown: false))
        var state = before

        let up = release(&state, at: CGPoint(x: 401, y: 70), frame: frame7)

        #expect(
            up.report
                == DropReport(
                    drag: .armed(
                        Grab(
                            window: key7, startFrame: frame7, frame: frame7, cursor: CGPoint(x: 401, y: 70),
                            isShiftDown: false)),
                    outcome: nil))
        #expect(up.effects == [])
        #expect(state == idle(before))
        #expect(state.invariantViolations() == [])
    }

    @Test func `an armed drag the up turns into a move reports the move it dropped`() {
        var before = desk()
        before.drag = .armed(
            Grab(window: key7, startFrame: frame7, frame: frame7, cursor: CGPoint(x: 400, y: 70), isShiftDown: false))
        var state = before

        let up = release(&state, at: CGPoint(x: 560, y: 310), frame: dropped)

        let followed = Grab(
            window: key7, startFrame: frame7, frame: dropped, cursor: CGPoint(x: 560, y: 310), isShiftDown: false)
        #expect(
            up.report
                == DropReport(
                    drag: .moving(followed, highlighted: zone3), outcome: .snapped(zone: zone3, display: laptopID)))
        #expect(up.effects == [.restore(window: key7, binding: binding7, frame: leftHalf)])
        #expect(state.workspaces[0].arrangements[both]?.placements[member4] == .zone(id: zone3, display: laptopID))
        #expect(state.invariantViolations() == [])
    }

    // MARK: Refused by the guard

    @Test func `a drop during show all changes nothing but the drag`() {
        var before = moving()
        before.desk.view = .showingAll
        #expect(before.invariantViolations() == [])
        var state = before

        let up = release(&state, at: dropped.center, frame: dropped)

        #expect(up.report?.outcome == .stayed(.showAll))
        #expect(up.effects == [])
        #expect(up.accepted == nil)
        #expect(state == idle(before))
        #expect(state.invariantViolations() == [])
    }

    @Test func `a drop of a parked or untracked window is refused as not shown`() {
        var parked = moving()
        parked.windows[key7]?.visibility = .parked(lastShown: frame7)
        parked.isDeskReassertPending = true
        #expect(parked.invariantViolations() == [])
        var untracked = moving()
        untracked.windows[key7] = nil
        let broken = untracked.invariantViolations()
        #expect(Set(broken.map(\.invariant)) == [.everyWindowInExactlyOneWorkspace])

        for (before, violations) in [(parked, [InvariantViolation]()), (untracked, broken)] {
            var state = before
            let up = release(&state, at: dropped.center, frame: dropped)
            #expect(up.report?.outcome == .stayed(.notShown))
            #expect(up.effects == [])
            #expect(up.accepted == nil)
            #expect(state == idle(before))
            #expect(state.invariantViolations() == violations)
        }
    }

    @Test func `a drop of a window whose display is not connected changes nothing but the drag`() {
        var before = moving()
        before.windows[key7]?.display = goneID
        let broken = before.invariantViolations()
        #expect(
            Set(broken.map(\.invariant)) == [.windowsOnAConnectedDisplay, .deskShowsTheActiveWorkspace])
        var state = before

        let up = release(&state, at: dropped.center, frame: dropped)

        #expect(up.report?.outcome == .stayed(.displayNotConnected))
        #expect(up.effects == [])
        #expect(up.accepted == nil)
        #expect(state == idle(before))
        #expect(state.invariantViolations() == broken)
    }

    @Test func `a drop of a window no workspace holds changes nothing but the drag`() {
        var before = moving()
        before.workspaces[0].members[member4] = nil
        before.workspaces[0].arrangements[both]?.placements[member4] = nil
        let broken = before.invariantViolations()
        #expect(Set(broken.map(\.invariant)) == [.everyWindowInExactlyOneWorkspace, .deskShowsTheActiveWorkspace])
        var state = before

        let up = release(&state, at: dropped.center, frame: dropped)

        #expect(up.report?.outcome == .stayed(.noOwner))
        #expect(up.effects == [])
        #expect(up.accepted == nil)
        #expect(state == idle(before))
        #expect(state.invariantViolations() == broken)
    }

    @Test func `a drop of a window whose workspace no display shows is refused as hidden`() {
        var before = moving()
        let three = WorkspaceID(rawValue: 3)
        before.workspaces.append(
            Workspace(
                id: three, number: 3, name: "Docs", arrangements: [both: Arrangement(zoneLayout: nil, placements: [:])])
        )
        before.desk.shown[laptopID] = three
        before.isDeskReassertPending = true
        #expect(before.invariantViolations() == [])
        var state = before

        let up = release(&state, at: dropped.center, frame: dropped)

        #expect(up.report?.outcome == .stayed(.hiddenWorkspace))
        #expect(up.effects == [])
        #expect(up.accepted == nil)
        #expect(state == idle(before))
        #expect(state.invariantViolations() == [])
    }

    // MARK: Snapped

    @Test func `a move dropped on a highlighted zone of its own display snaps`() {
        var state = moving()

        let up = release(&state, at: CGPoint(x: 1_200, y: 500), frame: dropped)

        #expect(up.report?.outcome == .snapped(zone: zone4, display: laptopID))
        #expect(up.effects == [.restore(window: key7, binding: binding7, frame: rightHalf)])
        #expect(up.accepted == nil)
        #expect(state.workspaces[0].arrangements[both]?.placements[member4] == .zone(id: zone4, display: laptopID))
        #expect(state.invariantViolations() == [])
    }

    @Test func `a move dropped on a highlighted zone of another display crosses there first and snaps`() {
        var before = moving()
        before.workspaces[1].arrangements[both]?.zoneLayout = halves
        var state = before

        let up = release(&state, at: CGPoint(x: 1_500, y: -500), frame: onAbove)

        let aboveRight = Frame(x: 960, y: -1080, width: 960, height: 1080)
        #expect(up.report?.outcome == .snapped(zone: zone4, display: aboveID))
        #expect(up.effects == [.restore(window: key7, binding: binding7, frame: aboveRight)])
        #expect(state.workspaces[1].members[member4]?.window == key7)
        #expect(state.workspaces[1].arrangements[both]?.placements[member4] == .zone(id: zone4, display: aboveID))
        #expect(state.windows[key7]?.display == aboveID)
        #expect(state.invariantViolations() == [])
    }

    // MARK: Crossed

    @Test func `a move dropped by the cursor on another display crosses to the workspace shown there`() {
        var state = moving()

        let up = release(&state, at: onAbove.center, frame: onAbove)

        #expect(up.report?.outcome == .crossed(display: aboveID, workspace: two))
        #expect(up.effects == [])
        #expect(up.accepted == key7)
        #expect(state.workspaces[1].arrangements[both]?.placements[member4] == .free(frame: onAbove, display: aboveID))
        #expect(state.invariantViolations() == [])
    }

    @Test func `a shift move centred on another display crosses to the workspace shown there`() {
        var state = moving(shift: true)

        let up = release(&state, at: CGPoint(x: 700, y: 20), frame: onAbove)

        #expect(up.report?.outcome == .crossed(display: aboveID, workspace: two))
        #expect(up.effects == [])
        #expect(up.accepted == key7)
        #expect(state.workspaces[1].arrangements[both]?.placements[member4] == .free(frame: onAbove, display: aboveID))
        #expect(state.invariantViolations() == [])
    }

    // MARK: A cross that `cross` refuses

    /// The display above shows no workspace, which breaks invariant 1.
    private func aboveShowsNothing(_ state: WorkspaceState) -> WorkspaceState {
        var state = state
        state.desk.shown[aboveID] = nil
        return state
    }

    @Test func `a move dropped by the cursor on a display that shows no workspace stays, accepted`() {
        let before = aboveShowsNothing(moving())
        let broken = before.invariantViolations()
        #expect(Set(broken.map(\.invariant)) == [.deskRefersToExistingWorkspaces])
        var state = before

        let up = release(&state, at: onAbove.center, frame: onAbove)

        #expect(up.report?.outcome == .nothing)
        #expect(up.effects == [])
        #expect(up.accepted == key7)
        #expect(state == idle(before))
        #expect(state.invariantViolations() == broken)
    }

    @Test func `a move centred on a display that shows no workspace stays, accepted`() {
        let before = aboveShowsNothing(moving(shift: true))
        let broken = before.invariantViolations()
        var state = before

        let up = release(&state, at: CGPoint(x: 700, y: 20), frame: onAbove)

        #expect(up.report?.outcome == .nothing)
        #expect(up.effects == [])
        #expect(up.accepted == key7)
        #expect(state == idle(before))
        #expect(state.invariantViolations() == broken)
    }

    @Test func `a refused cross onto a display with a bar inset still restores the window below the bar`() {
        var before = aboveShowsNothing(moving())
        before.displays[1].barTopInset = 30
        before.displays[1].visibleFrame = Frame(x: 0, y: -1050, width: 1920, height: 1050)
        let overTheBar = Frame(x: 300, y: -1080, width: 800, height: 500)
        let belowTheBar = Frame(x: 300, y: -1050, width: 800, height: 500)
        let broken = before.invariantViolations()
        var state = before

        let up = release(&state, at: overTheBar.center, frame: overTheBar)

        #expect(up.report?.outcome == .nothing)
        #expect(up.effects == [.restore(window: key7, binding: binding7, frame: belowTheBar)])
        #expect(up.accepted == key7)
        var expected = idle(before)
        expected.windows[key7]?.unansweredRestore = belowTheBar
        #expect(state == expected)
        #expect(state.invariantViolations() == broken)
    }

    // MARK: Nothing

    @Test func `a move dropped by the cursor on another display but centred on its own does nothing`() {
        let before = moving()
        var state = before

        let up = release(&state, at: CGPoint(x: 700, y: -550), frame: dropped)

        #expect(up.report?.outcome == .nothing)
        #expect(up.effects == [])
        #expect(up.accepted == nil)
        #expect(state == idle(before))
        #expect(state.invariantViolations() == [])
    }

    @Test func `a free drop centred on no display does nothing`() {
        let before = moving(shift: true)
        let offEveryDisplay = Frame(x: 2_000, y: 300, width: 800, height: 500)
        var state = before

        let up = release(&state, at: CGPoint(x: 1_500, y: 500), frame: offEveryDisplay)

        #expect(up.report?.outcome == .nothing)
        #expect(up.effects == [])
        #expect(up.accepted == nil)
        #expect(state == idle(before))
        #expect(state.invariantViolations() == [])
    }

    // MARK: Dividers

    @Test func `a resize of a zoned window by a middle edge moves the dividers`() {
        var state = resizing(inLeftHalf(), from: leftHalf)
        let wider = Frame(x: 0, y: 33, width: 907, height: 949)

        let up = release(&state, at: CGPoint(x: 907, y: 500), frame: wider)

        #expect(up.report?.outcome == .movedDividers(workspace: one))
        let layout = state.workspaces[0].arrangements[both]?.zoneLayout
        #expect(layout != halves)
        #expect(up.effects.count == 1)
        #expect(up.accepted == nil)
        #expect(state.invariantViolations() == [])
    }

    @Test func `a middle edge the magnet puts back still reports the divider branch`() {
        var state = resizing(inLeftHalf(), from: leftHalf)
        let nearHalf = Frame(x: 0, y: 33, width: 741, height: 949)

        let up = release(&state, at: CGPoint(x: 741, y: 500), frame: nearHalf)

        #expect(up.report?.outcome == .movedDividers(workspace: one))
        #expect(state.workspaces[0].arrangements[both]?.zoneLayout == halves)
        #expect(up.effects == [.restore(window: key7, binding: binding7, frame: leftHalf)])
        #expect(up.accepted == nil)
        #expect(state.invariantViolations() == [])
    }

    // MARK: Free

    @Test func `a shift move records a free placement`() {
        var state = moving(shift: true)

        let up = release(&state, at: dropped.center, frame: dropped)

        #expect(up.report?.outcome == .free)
        #expect(up.effects == [])
        #expect(up.accepted == key7)
        #expect(state.workspaces[0].arrangements[both]?.placements[member4] == .free(frame: dropped, display: laptopID))
        #expect(state.invariantViolations() == [])
    }

    @Test func `a resize of a free window records a free placement`() {
        var state = resizing()
        let wider = Frame(x: 40, y: 60, width: 900, height: 500)

        let up = release(&state, at: CGPoint(x: 940, y: 310), frame: wider)

        #expect(up.report?.outcome == .free)
        #expect(up.effects == [])
        #expect(up.accepted == key7)
        #expect(state.workspaces[0].arrangements[both]?.placements[member4] == .free(frame: wider, display: laptopID))
        #expect(state.invariantViolations() == [])
    }

    @Test func `a shift move back onto its own free frame records it again and moves nothing`() {
        let before = moving(shift: true)
        #expect(before.invariantViolations() == [])
        var state = before

        let up = release(&state, at: frame7.center, frame: frame7)

        #expect(up.report?.outcome == .free)
        #expect(up.effects == [])
        #expect(up.accepted == key7)
        #expect(state == idle(before))
        #expect(state.invariantViolations() == [])
    }

    // MARK: Free, not recorded

    /// Workspace 1 has no arrangement for the configuration, which breaks invariant 3.
    private func noArrangement() -> WorkspaceState {
        var state = moving()
        state.workspaces[0].arrangements[both] = nil
        return state
    }

    @Test func `a free drop at the same frame into a workspace with no arrangement records nothing`() {
        let before = noArrangement()
        let broken = before.invariantViolations()
        #expect(Set(broken.map(\.invariant)) == [.everyMemberPlaced])
        var state = before

        let up = release(&state, at: frame7.center, frame: frame7)

        #expect(up.report?.outcome == .freeNotRecorded(workspace: one, configuration: both))
        #expect(up.effects == [])
        #expect(up.accepted == key7)
        #expect(state == idle(before))
        #expect(state.invariantViolations() == broken)
    }

    @Test func `a free drop at another frame into a workspace with no arrangement shows it there and records nothing`()
    {
        let before = noArrangement()
        let broken = before.invariantViolations()
        var state = before

        let up = release(&state, at: dropped.center, frame: dropped)

        #expect(up.report?.outcome == .freeNotRecorded(workspace: one, configuration: both))
        #expect(up.effects == [])
        #expect(up.accepted == key7)
        var expected = idle(before)
        expected.windows[key7]?.visibility = .shown(frame: dropped)
        #expect(state == expected)
        #expect(state.invariantViolations() == broken)
    }
}
