import CoreGraphics
import KokoCore
import Testing

struct DropTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let vimFrame = Frame(x: 600, y: 200, width: 800, height: 500)
    /// Terminal's and vim's title bars.
    private let terminalTitleBar = CGPoint(x: 400, y: 70)
    private let vimTitleBar = CGPoint(x: 900, y: 210)
    /// The right half of the main display's visible frame.
    private let rightHalf = Frame(x: 756, y: 33, width: 756, height: 949)
    private let main = Fixtures.mainDisplay.id
    private let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private let hidden = ZoneOverlayModel(display: nil, zones: [], highlighted: nil)

    /// Workspace 1 with Terminal's windows 11 (key 1, member 1) and 12 (key 2, member 2).
    private func twoTerminalWindows(displays: [Display] = [Fixtures.mainDisplay]) -> WorkspaceState {
        Fixtures.launchedState(
            displays: displays,
            apps: [
                Fixtures.app(pid: 501, windows: [Fixtures.window(11, terminalFrame), Fixtures.window(12, vimFrame)])
            ]
        )
    }

    private func placement(_ state: WorkspaceState, _ member: Int) -> Placement? {
        state.shownWorkspace(on: main)?.arrangements[state.currentConfiguration]?.placements[MemberID(rawValue: member)]
    }

    /// Expects the window with key and member `number` to be a member of the
    /// workspace the side display shows, placed freely at `frame` there, and
    /// no longer of the active one.
    private func expectCrossedToTheSideDisplay(
        _ state: WorkspaceState, _ number: Int, at frame: Frame, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let side = Fixtures.sideDisplay.id
        let key = WindowKey(rawValue: number)
        let member = MemberID(rawValue: number)
        let shownThere = state.workspaces.first { $0.id == state.desk.shown[side] }
        #expect(shownThere?.members[member]?.window == key, sourceLocation: sourceLocation)
        #expect(
            shownThere?.arrangements[state.currentConfiguration]?.placements[member]
                == .free(frame: frame, display: side), sourceLocation: sourceLocation)
        #expect(state.windows[key]?.display == side, sourceLocation: sourceLocation)
        #expect(state.windows[key]?.visibility == .shown(frame: frame), sourceLocation: sourceLocation)
        #expect(state.shownWorkspace(on: main)?.members[member] == nil, sourceLocation: sourceLocation)
        #expect(placement(state, number) == nil, sourceLocation: sourceLocation)
    }

    private func rightZone(_ state: WorkspaceState) throws -> ZoneID {
        try #require(state.shownWorkspace(on: main)?.arrangements[state.currentConfiguration]?.zoneLayout).zones[
            1
        ].id
    }

    /// Grabs window `windowID` (at `frame`) by `titleBar`, moves it by its
    /// title bar until the cursor is at `cursor`, and drops it there. Returns
    /// the drop's effects and the dropped frame.
    private func dragAndDrop(
        _ state: inout WorkspaceState, window windowID: UInt32, at frame: Frame, by titleBar: CGPoint,
        to cursor: CGPoint, shift: Bool = false
    ) -> (effects: [Effect], frame: Frame) {
        _ = state.handle(
            .pointer(.down(location: titleBar, window: Fixtures.listed(windowID, pid: 501, bounds: frame))))
        expectInvariantsHold(state)
        let dropped = Frame(
            x: frame.x + cursor.x - titleBar.x, y: frame.y + cursor.y - titleBar.y, width: frame.width,
            height: frame.height)
        _ = state.handle(.pointer(.dragged(location: cursor, frame: dropped)))
        expectInvariantsHold(state)
        if shift {
            _ = state.handle(.pointer(.shiftChanged(isShiftDown: true)))
            expectInvariantsHold(state)
        }
        let effects = state.handle(.pointer(.up(location: cursor, frame: dropped)))
        expectInvariantsHold(state)
        return (effects, dropped)
    }

    @Test
    func `a drop on a zone makes it the placement and restores the window to the zone's frame`() throws {
        var state = twoTerminalWindows()

        let drop = dragAndDrop(
            &state, window: 11, at: terminalFrame, by: terminalTitleBar, to: CGPoint(x: 1_000, y: 300))

        #expect(drop.effects == [.restore(window: WindowKey(rawValue: 1), binding: terminal11, frame: rightHalf)])
        #expect(placement(state, 1) == .zone(id: try rightZone(state), display: main))
        #expect(state.windows[WindowKey(rawValue: 1)]?.visibility == .shown(frame: rightHalf))
        #expect(state.drag == .idle)
    }

    @Test
    func `a drop with shift held makes a free placement at the dropped frame with no effect`() {
        var state = twoTerminalWindows()

        let drop = dragAndDrop(
            &state, window: 11, at: terminalFrame, by: terminalTitleBar, to: CGPoint(x: 1_000, y: 300), shift: true)

        #expect(drop.effects == [])
        #expect(placement(state, 1) == .free(frame: drop.frame, display: main))
        #expect(state.windows[WindowKey(rawValue: 1)]?.visibility == .shown(frame: drop.frame))
    }

    @Test
    func `a drop outside every zone makes a free placement at the dropped frame`() {
        var state = twoTerminalWindows()

        // In the menu bar, above the visible frame.
        let drop = dragAndDrop(
            &state, window: 11, at: terminalFrame, by: terminalTitleBar, to: CGPoint(x: 1_000, y: 10))

        #expect(drop.effects == [])
        #expect(placement(state, 1) == .free(frame: drop.frame, display: main))
    }

    @Test
    func `a resize makes a free placement at the new frame and never shows the zones`() {
        var state = twoTerminalWindows()
        let corner = CGPoint(x: 840, y: 560)
        _ = state.handle(
            .pointer(.down(location: corner, window: Fixtures.listed(11, pid: 501, bounds: terminalFrame))))
        var overlays: [ZoneOverlayModel] = []
        for step in 1...3 {
            let grown = Double(step) * 40
            _ = state.handle(
                .pointer(
                    .dragged(
                        location: CGPoint(x: corner.x + grown, y: corner.y + grown),
                        frame: Frame(x: 40, y: 60, width: 800 + grown, height: 500 + grown))))
            expectInvariantsHold(state)
            overlays.append(ZoneOverlayModel(state))
        }
        let resized = Frame(x: 40, y: 60, width: 920, height: 620)

        let effects = state.handle(.pointer(.up(location: CGPoint(x: 960, y: 680), frame: resized)))

        expectInvariantsHold(state)
        #expect(overlays == [hidden, hidden, hidden])
        #expect(effects == [])
        #expect(placement(state, 1) == .free(frame: resized, display: main))
        #expect(state.windows[WindowKey(rawValue: 1)]?.visibility == .shown(frame: resized))
    }

    /// Holds ⇧ since zones work on every display (MVP 03 Issue 13); without
    /// it the drop snaps into the side display's zone (`CrossingDisplaysTests`).
    @Test
    func `a ⇧ drop with the cursor and the window's centre on another display moves it to the workspace shown there`() {
        var state = twoTerminalWindows(displays: [Fixtures.mainDisplay, Fixtures.sideDisplay])

        let drop = dragAndDrop(
            &state, window: 11, at: terminalFrame, by: terminalTitleBar, to: CGPoint(x: 2_000, y: 300), shift: true)

        #expect(drop.effects == [])
        expectCrossedToTheSideDisplay(state, 1, at: drop.frame)
        #expect(state.shownWorkspace(on: main)?.members[MemberID(rawValue: 2)]?.window == WindowKey(rawValue: 2))
    }

    // MARK: Observed during a drag

    private let bothDisplays = [Fixtures.mainDisplay, Fixtures.sideDisplay]
    /// In the right-half zone, near the main display's right edge.
    private let inRightHalf = CGPoint(x: 1_450, y: 300)
    /// Terminal's window grabbed near its left edge with the cursor at
    /// `inRightHalf`: its centre (1_830, 540) is on the side display.
    private let hangingOnSide = Frame(x: 1_430, y: 290, width: 800, height: 500)

    /// Grabs Terminal's window 11 near its left edge and drags it until the
    /// cursor is at `inRightHalf`, leaving the button down.
    private func dragTerminalToRightHalf(_ state: inout WorkspaceState) {
        _ = state.handle(
            .pointer(
                .down(location: CGPoint(x: 60, y: 70), window: Fixtures.listed(11, pid: 501, bounds: terminalFrame))))
        _ = state.handle(.pointer(.dragged(location: inRightHalf, frame: hangingOnSide)))
        expectInvariantsHold(state)
    }

    /// An observation of Terminal's windows 11 at `first` and 12 at `second` on both displays.
    private func observe(
        _ state: inout WorkspaceState, _ first: Frame, _ second: Frame, isLeftMouseDown: Bool = true
    ) {
        var observation = Fixtures.observation(
            displays: bothDisplays,
            apps: [Fixtures.app(pid: 501, windows: [Fixtures.window(11, first), Fixtures.window(12, second)])])
        observation.isLeftMouseDown = isLeftMouseDown
        _ = state.handle(.observed(observation))
        expectInvariantsHold(state)
    }

    @Test
    func `the dragged window seen centred on another display stays, and the drop on a zone snaps it`() throws {
        var state = twoTerminalWindows(displays: bothDisplays)
        dragTerminalToRightHalf(&state)

        observe(&state, hangingOnSide, vimFrame)

        #expect(state.windows[WindowKey(rawValue: 1)]?.visibility == .shown(frame: terminalFrame))
        #expect(state.shownWorkspace(on: main)?.members[MemberID(rawValue: 1)]?.window == WindowKey(rawValue: 1))
        let effects = state.handle(.pointer(.up(location: inRightHalf, frame: hangingOnSide)))
        expectInvariantsHold(state)
        #expect(effects == [.restore(window: WindowKey(rawValue: 1), binding: terminal11, frame: rightHalf)])
        #expect(placement(state, 1) == .zone(id: try rightZone(state), display: main))
    }

    /// Story 55: nothing is pulled from the user's hand, so the put-back
    /// waits for the button to be up.
    @Test
    func `during a drag another window another app moved onto another display is put back once the button is up`() {
        var state = twoTerminalWindows(displays: bothDisplays)
        dragTerminalToRightHalf(&state)
        let before = state
        let onSide = Frame(x: 2_000, y: 200, width: 800, height: 500)
        let vim = WindowKey(rawValue: 2)
        let vimBinding = LiveBinding(pid: 501, processStart: 5_010, windowID: 12)

        observe(&state, hangingOnSide, onSide)

        #expect(state.workspaces == before.workspaces)
        #expect(state.windows[vim] == before.windows[vim])

        var buttonUp = Fixtures.observation(
            displays: bothDisplays,
            apps: [Fixtures.app(pid: 501, windows: [Fixtures.window(11, hangingOnSide), Fixtures.window(12, onSide)])])
        buttonUp.isLeftMouseDown = false
        let effects = state.handle(.observed(buttonUp))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .restore(window: vim, binding: vimBinding, frame: vimFrame),
                .announce("com.apple.Terminal moved back to \(main.key)"),
            ])
        #expect(state.workspaces == before.workspaces)
        #expect(state.windows[vim]?.visibility == .shown(frame: vimFrame))
    }

    /// Holds ⇧ since zones work on every display (MVP 03 Issue 13).
    @Test
    func `a ⇧ drop with the cursor on another display after the dragged window was seen there moves it there`() {
        var state = twoTerminalWindows(displays: bothDisplays)
        dragTerminalToRightHalf(&state)
        observe(&state, hangingOnSide, vimFrame)
        let onSide = CGPoint(x: 2_000, y: 300)
        let dropped = Frame(x: 1_980, y: 290, width: 800, height: 500)
        _ = state.handle(.pointer(.dragged(location: onSide, frame: dropped)))
        _ = state.handle(.pointer(.shiftChanged(isShiftDown: true)))

        let effects = state.handle(.pointer(.up(location: onSide, frame: dropped)))

        expectInvariantsHold(state)
        #expect(effects == [])
        expectCrossedToTheSideDisplay(state, 1, at: dropped)
    }

    /// Your own drop is what changes a window's workspace (crossings-and-rules
    /// owner decision 1): with the cursor still on its own display, the
    /// display that holds the dropped frame's centre takes it at the drop,
    /// and the next observation keeps it there.
    @Test
    func `a free drop with the window centred on another display moves it there at the drop`() {
        var state = twoTerminalWindows(displays: bothDisplays)
        dragTerminalToRightHalf(&state)
        observe(&state, hangingOnSide, vimFrame)
        _ = state.handle(.pointer(.shiftChanged(isShiftDown: true)))
        let effects = state.handle(.pointer(.up(location: inRightHalf, frame: hangingOnSide)))
        expectInvariantsHold(state)
        #expect(effects == [])
        expectCrossedToTheSideDisplay(state, 1, at: hangingOnSide)

        var buttonUp = Fixtures.observation(
            displays: bothDisplays,
            apps: [
                Fixtures.app(pid: 501, windows: [Fixtures.window(11, hangingOnSide), Fixtures.window(12, vimFrame)])
            ])
        buttonUp.isLeftMouseDown = false
        #expect(state.handle(.observed(buttonUp)) == [])

        expectInvariantsHold(state)
        expectCrossedToTheSideDisplay(state, 1, at: hangingOnSide)
    }

    @Test
    func `two windows dropped on one zone both keep it`() throws {
        var state = twoTerminalWindows()

        let first = dragAndDrop(
            &state, window: 11, at: terminalFrame, by: terminalTitleBar, to: CGPoint(x: 1_000, y: 300))
        let second = dragAndDrop(&state, window: 12, at: vimFrame, by: vimTitleBar, to: CGPoint(x: 1_100, y: 400))

        let zone = Placement.zone(id: try rightZone(state), display: main)
        #expect(first.effects.count == 1)
        #expect(
            second.effects == [
                .restore(
                    window: WindowKey(rawValue: 2), binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 12),
                    frame: rightHalf)
            ])
        #expect(placement(state, 1) == zone)
        #expect(placement(state, 2) == zone)
    }

    @Test
    func `a free drop that leaves the window's centre off the main display records nothing`() {
        var state = twoTerminalWindows()
        var before = state
        before.focusedDisplay = main

        // Grabbed near its left edge, the window hangs mostly past the right edge of the only display.
        let drop = dragAndDrop(
            &state, window: 11, at: terminalFrame, by: CGPoint(x: 60, y: 70), to: CGPoint(x: 1_450, y: 10))

        #expect(drop.effects == [])
        #expect(state == before)
    }

    @Test
    func `a drop after a switch parked the grabbed window changes nothing`() {
        var state = twoTerminalWindows()
        _ = state.handle(
            .pointer(
                .down(location: terminalTitleBar, window: Fixtures.listed(11, pid: 501, bounds: terminalFrame))))
        _ = state.handle(
            .pointer(
                .dragged(location: CGPoint(x: 1_000, y: 300), frame: Frame(x: 640, y: 290, width: 800, height: 500))))
        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)
        let before = state

        let effects = state.handle(
            .pointer(.up(location: CGPoint(x: 1_000, y: 300), frame: Frame(x: 640, y: 290, width: 800, height: 500))))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.drag == .idle)
        var expected = before
        expected.drag = .idle
        #expect(state == expected)
    }

    // MARK: Zones of the display under the cursor

    /// The zones of the workspace shown on `display`, as ids and global frames.
    private func zones(_ state: WorkspaceState, on display: Display) throws -> [(id: ZoneID, frame: Frame)] {
        let layout = try #require(
            state.shownWorkspace(on: display.id)?.arrangements[state.currentConfiguration]?.zoneLayout)
        return layout.zones.map {
            (id: $0.id, frame: Frame(ZoneGeometry.frame(for: $0.rect.fraction, in: display.visibleFrame.rect)))
        }
    }

    @Test
    func `a move highlighting a MacBook zone that goes on to the AW2724HF highlights only its zones and snaps there`()
        throws
    {
        let macBook = Fixtures.arrangementA[0]
        let external = Fixtures.arrangementA[1]
        var state = twoTerminalWindows(displays: Fixtures.arrangementA)
        let macBookZones = try zones(state, on: macBook)
        let externalZones = try zones(state, on: external)
        _ = state.handle(
            .pointer(.down(location: terminalTitleBar, window: Fixtures.listed(11, pid: 501, bounds: terminalFrame))))
        func dragged(to cursor: CGPoint) -> Frame {
            let frame = Frame(
                x: terminalFrame.x + cursor.x - terminalTitleBar.x, y: terminalFrame.y + cursor.y - terminalTitleBar.y,
                width: terminalFrame.width, height: terminalFrame.height)
            _ = state.handle(.pointer(.dragged(location: cursor, frame: frame)))
            expectInvariantsHold(state)
            return frame
        }
        _ = dragged(to: CGPoint(x: 300, y: 40))
        guard case .moving(_, let first) = state.drag else {
            Issue.record("not moving: \(state.drag)")
            return
        }
        #expect(first == macBookZones[0].id)

        // 3 pt across the y = 0 seam, inside the AW2724HF's left zone.
        let cursor = CGPoint(x: 300, y: -3)
        let frame = dragged(to: cursor)
        guard case .moving(_, let second) = state.drag else {
            Issue.record("not moving: \(state.drag)")
            return
        }
        #expect(second.map { id in externalZones.contains { $0.id == id } } ?? true)
        #expect(second == externalZones[0].id)
        let effects = state.handle(.pointer(.up(location: cursor, frame: frame)))

        expectInvariantsHold(state)
        #expect(
            effects == [.restore(window: WindowKey(rawValue: 1), binding: terminal11, frame: externalZones[0].frame)])
        let shownThere = try #require(state.shownWorkspace(on: external.id))
        #expect(
            shownThere.arrangements[state.currentConfiguration]?.placements[MemberID(rawValue: 1)]
                == .zone(id: externalZones[0].id, display: external.id))
        #expect(
            !state.workspaces.contains {
                $0.arrangements.values.contains {
                    $0.placements.values.contains(.zone(id: macBookZones[0].id, display: macBook.id))
                }
            })
    }

    @Test
    func
        `with two displays whose zones touch, the cursor 3 pt over the seam highlights the zone of the display under it`()
        throws
    {
        let left = Display(
            id: DisplayID(uuid: "1A2B3C4D-0000-0000-0000-00000000000A", index: 0),
            frame: Frame(x: 0, y: 0, width: 1_000, height: 800),
            visibleFrame: Frame(x: 0, y: 0, width: 1_000, height: 800),
            isMain: true)
        let right = Display(
            id: DisplayID(uuid: "1A2B3C4D-0000-0000-0000-00000000000B", index: 0),
            frame: Frame(x: 1_000, y: 0, width: 1_000, height: 800),
            visibleFrame: Frame(x: 1_000, y: 0, width: 1_000, height: 800), isMain: false)
        var state = twoTerminalWindows(displays: [left, right])
        let leftZones = try zones(state, on: left)
        let rightZones = try zones(state, on: right)
        _ = state.handle(
            .pointer(.down(location: terminalTitleBar, window: Fixtures.listed(11, pid: 501, bounds: terminalFrame))))
        for (cursor, expected) in [
            (CGPoint(x: 900, y: 300), leftZones[1].id), (CGPoint(x: 1_003, y: 300), rightZones[0].id),
            (CGPoint(x: 997, y: 300), leftZones[1].id),
        ] {
            let frame = Frame(
                x: terminalFrame.x + cursor.x - terminalTitleBar.x, y: terminalFrame.y + cursor.y - terminalTitleBar.y,
                width: terminalFrame.width, height: terminalFrame.height)
            _ = state.handle(.pointer(.dragged(location: cursor, frame: frame)))
            expectInvariantsHold(state)
            guard case .moving(_, let highlighted) = state.drag else {
                Issue.record("not moving at \(cursor): \(state.drag)")
                continue
            }
            #expect(highlighted == expected, "cursor at \(cursor)")
        }
    }
}
