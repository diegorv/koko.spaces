import CoreGraphics
import KokoCore
import Testing

struct DragTrackerTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let vimFrame = Frame(x: 600, y: 200, width: 800, height: 500)
    /// On Terminal's title bar, inside the left-half zone.
    private let titleBar = CGPoint(x: 400, y: 70)
    private let terminalKey = WindowKey(rawValue: 1)

    /// Workspace 1 with Terminal's windows 11 (key 1) and 12 (key 2), both shown.
    private func twoTerminalWindows() -> WorkspaceState {
        Fixtures.launchedState(apps: [
            Fixtures.app(
                pid: 501, windows: [Fixtures.window(11, terminalFrame), Fixtures.window(12, vimFrame)])
        ])
    }

    private func entry(_ windowID: UInt32, bounds: Frame) -> WindowListEntry {
        Fixtures.listed(windowID, pid: 501, bounds: bounds)
    }

    private func moved(_ frame: Frame, dx: Double = 0, dy: Double = 0, dw: Double = 0, dh: Double = 0) -> Frame {
        Frame(x: frame.x + dx, y: frame.y + dy, width: frame.width + dw, height: frame.height + dh)
    }

    private func leftZone(_ state: WorkspaceState) throws -> ZoneID {
        try #require(
            state.shownWorkspace(on: Fixtures.mainDisplay.id)?.arrangements[state.currentConfiguration]?.zoneLayouts[
                Fixtures.mainDisplay.id]
        )
        .zones[0].id
    }

    @Test
    func `a mouse-down over a shown member arms the drag with no effect`() {
        var state = twoTerminalWindows()

        let effects = state.handle(.pointer(.down(location: titleBar, window: entry(11, bounds: terminalFrame))))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(
            state.drag
                == .armed(
                    Grab(
                        window: terminalKey, startFrame: terminalFrame, frame: terminalFrame, cursor: titleBar,
                        isShiftDown: false)))
    }

    @Test
    func `a mouse-down over a parked window does not arm`() {
        var state = twoTerminalWindows()
        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)

        let effects = state.handle(.pointer(.down(location: titleBar, window: entry(11, bounds: terminalFrame))))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.drag == .idle)
    }

    @Test
    func `a mouse-down during show all, over the bare desktop or over a window koko does not track does not arm`() {
        var showingAll = twoTerminalWindows()
        showingAll.desk.view = .showingAll
        var desktop = twoTerminalWindows()
        var untracked = twoTerminalWindows()

        _ = showingAll.handle(.pointer(.down(location: titleBar, window: entry(11, bounds: terminalFrame))))
        _ = desktop.handle(.pointer(.down(location: CGPoint(x: 1_450, y: 900), window: nil)))
        _ = untracked.handle(.pointer(.down(location: titleBar, window: entry(99, bounds: terminalFrame))))

        expectInvariantsHold(showingAll)
        expectInvariantsHold(desktop)
        expectInvariantsHold(untracked)
        #expect(showingAll.drag == .idle)
        #expect(desktop.drag == .idle)
        #expect(untracked.drag == .idle)
    }

    enum Phase: Sendable {
        case armed, moving, resizing
    }

    @Test(
        arguments: [
            (3, 0, 0, 0, Phase.armed),
            (0, -3, 0, 0, .armed),
            (4, 0, 0, 0, .moving),
            (0, -4, 0, 0, .moving),
            // Within the size tolerance, still the same size.
            (5, 5, 2, -2, .moving),
            (0, 0, 120, 0, .resizing),
            // Dragging the left edge moves the origin and changes the size.
            (-40, 0, 40, 0, .resizing),
        ] as [(Double, Double, Double, Double, Phase)])
    func `a drag stays armed under 4 pt, moves from 4 pt at the same size, and resizes when the size changes`(
        dx: Double, dy: Double, dw: Double, dh: Double, phase: Phase
    ) throws {
        var state = twoTerminalWindows()
        _ = state.handle(.pointer(.down(location: titleBar, window: entry(11, bounds: terminalFrame))))
        let frame = moved(terminalFrame, dx: dx, dy: dy, dw: dw, dh: dh)
        let cursor = CGPoint(x: titleBar.x + dx, y: titleBar.y + dy)

        let effects = state.handle(.pointer(.dragged(location: cursor, frame: frame)))

        expectInvariantsHold(state)
        #expect(effects == [])
        let grab = Grab(
            window: terminalKey, startFrame: terminalFrame, frame: frame, cursor: cursor, isShiftDown: false)
        let expected: DragState =
            switch phase {
            case .armed: .armed(grab)
            case .moving: .moving(grab, highlighted: try leftZone(state))
            case .resizing: .resizing(grab)
            }
        #expect(state.drag == expected)
    }

    @Test
    func `a moving drag stays moving when the size changes later`() throws {
        var state = twoTerminalWindows()
        _ = state.handle(.pointer(.down(location: titleBar, window: entry(11, bounds: terminalFrame))))
        _ = state.handle(.pointer(.dragged(location: titleBar, frame: moved(terminalFrame, dx: 10))))
        let frame = moved(terminalFrame, dx: 20, dw: 50)

        _ = state.handle(.pointer(.dragged(location: titleBar, frame: frame)))

        expectInvariantsHold(state)
        #expect(
            state.drag
                == .moving(
                    Grab(
                        window: terminalKey, startFrame: terminalFrame, frame: frame, cursor: titleBar,
                        isShiftDown: false),
                    highlighted: try leftZone(state)))
    }

    @Test(
        arguments: [
            (0, 0, 0),
            (10, 0, 0),
            (0, 0, 120),
        ] as [(Double, Double, Double)])
    func `mouse-up returns the drag to idle`(dx: Double, dy: Double, dw: Double) {
        var state = twoTerminalWindows()
        _ = state.handle(.pointer(.down(location: titleBar, window: entry(11, bounds: terminalFrame))))
        let frame = moved(terminalFrame, dx: dx, dy: dy, dw: dw)
        _ = state.handle(.pointer(.dragged(location: titleBar, frame: frame)))
        expectInvariantsHold(state)

        _ = state.handle(.pointer(.up(location: titleBar, frame: frame)))

        expectInvariantsHold(state)
        #expect(state.drag == .idle)
    }

    @Test
    func `a click without a move changes nothing`() {
        var state = twoTerminalWindows()
        var before = state
        before.focusedDisplay = Fixtures.mainDisplay.id

        _ = state.handle(.pointer(.down(location: titleBar, window: entry(11, bounds: terminalFrame))))
        let effects = state.handle(.pointer(.up(location: titleBar, frame: terminalFrame)))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state == before)
    }

    @Test
    func `pointer events without a mouse-down over a member change nothing`() {
        var state = twoTerminalWindows()
        let before = state

        let effects =
            state.handle(.pointer(.dragged(location: titleBar, frame: moved(terminalFrame, dx: 40))))
            + state.handle(.pointer(.shiftChanged(isShiftDown: true)))
            + state.handle(.pointer(.up(location: titleBar, frame: moved(terminalFrame, dx: 40))))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state == before)
    }

    @Test
    func `the tuning numbers are Plonk's move and size thresholds and a 6 pt highlight inset`() {
        #expect(DragTuning.standard == DragTuning(moveThreshold: 4, sizeTolerance: 2, highlightInset: 6))
    }
}
