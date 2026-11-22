import CoreGraphics
import KokoCore
import Testing

struct ZoneOverlayModelTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let titleBar = CGPoint(x: 400, y: 70)
    /// The halves of the main display's visible frame.
    private let leftHalf = Frame(x: 0, y: 33, width: 756, height: 949)
    private let rightHalf = Frame(x: 756, y: 33, width: 756, height: 949)
    private let hidden = ZoneOverlayModel(zones: [], highlighted: nil)

    /// Workspace 1 with Terminal's window 11, grabbed by its title bar.
    private func grabbedTerminal(displays: [Display] = [Fixtures.mainDisplay]) -> WorkspaceState {
        var state = Fixtures.launchedState(
            displays: displays, apps: [Fixtures.app(pid: 501, windows: [Fixtures.window(11, terminalFrame)])])
        _ = state.handle(
            .pointer(.down(location: titleBar, window: Fixtures.listed(11, pid: 501, bounds: terminalFrame))))
        expectInvariantsHold(state)
        return state
    }

    /// Drags the window by its title bar so the cursor ends at `cursor`.
    private func drag(_ state: inout WorkspaceState, to cursor: CGPoint) {
        let frame = Frame(
            x: terminalFrame.x + cursor.x - titleBar.x, y: terminalFrame.y + cursor.y - titleBar.y,
            width: terminalFrame.width, height: terminalFrame.height)
        _ = state.handle(.pointer(.dragged(location: cursor, frame: frame)))
        expectInvariantsHold(state)
    }

    @Test
    func
        `while moving without shift the active workspace's main-display zones show with the one under the cursor highlighted`()
    {
        var state = grabbedTerminal()

        drag(&state, to: CGPoint(x: 1_000, y: 300))

        #expect(ZoneOverlayModel(state) == ZoneOverlayModel(zones: [leftHalf, rightHalf], highlighted: 1))
    }

    @Test
    func `the smallest zone under the cursor is highlighted`() throws {
        var state = grabbedTerminal()
        let configuration = state.currentConfiguration
        let main = Fixtures.mainDisplay.id
        let index = try #require(state.workspaces.firstIndex { $0.id == state.desk.shown[Fixtures.mainDisplay.id] })
        state.workspaces[index].arrangements[configuration]?.zoneLayouts[main] = ZoneLayout(zones: [
            Zone(id: ZoneID(rawValue: 50), rect: ZoneRect(0, 0, 1, 1)),
            Zone(id: ZoneID(rawValue: 51), rect: ZoneRect(0, 0, 0.5, 1)),
        ])

        drag(&state, to: CGPoint(x: 1_000, y: 300))
        #expect(ZoneOverlayModel(state).highlighted == 0)

        drag(&state, to: CGPoint(x: 300, y: 300))

        #expect(
            ZoneOverlayModel(state)
                == ZoneOverlayModel(zones: [Frame(x: 0, y: 33, width: 1_512, height: 949), leftHalf], highlighted: 1))
    }

    @Test
    func `the highlight moves to the next zone only once the cursor is 6 pt inside it`() {
        var state = grabbedTerminal()
        drag(&state, to: CGPoint(x: 700, y: 300))
        #expect(ZoneOverlayModel(state).highlighted == 0)

        drag(&state, to: CGPoint(x: 761, y: 300))
        #expect(ZoneOverlayModel(state) == ZoneOverlayModel(zones: [leftHalf, rightHalf], highlighted: 0))

        drag(&state, to: CGPoint(x: 762, y: 300))
        #expect(ZoneOverlayModel(state) == ZoneOverlayModel(zones: [leftHalf, rightHalf], highlighted: 1))

        drag(&state, to: CGPoint(x: 751, y: 300))
        #expect(ZoneOverlayModel(state).highlighted == 1)

        drag(&state, to: CGPoint(x: 750, y: 300))
        #expect(ZoneOverlayModel(state).highlighted == 0)
    }

    @Test
    func `sweeping along the top band from the left half to the right half highlights and snaps to the right half`() {
        var state = grabbedTerminal()
        for x in stride(from: 400.0, through: 1_400, by: 100) {
            drag(&state, to: CGPoint(x: x, y: 36))
        }
        #expect(ZoneOverlayModel(state) == ZoneOverlayModel(zones: [leftHalf, rightHalf], highlighted: 1))

        let effects = state.handle(
            .pointer(.up(location: CGPoint(x: 1_400, y: 36), frame: Frame(x: 1_040, y: 26, width: 800, height: 500))))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .restore(
                    window: WindowKey(rawValue: 1), binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 11),
                    frame: rightHalf)
            ])
    }

    @Test
    func `no zones show once show all starts or a switch parks the grabbed window mid-drag`() {
        var showingAll = grabbedTerminal()
        drag(&showingAll, to: CGPoint(x: 1_000, y: 300))
        showingAll.desk.view = .showingAll
        var switchedAway = grabbedTerminal()
        drag(&switchedAway, to: CGPoint(x: 1_000, y: 300))
        _ = switchedAway.handle(.newWorkspace)
        // Build mode shows the zones without a drag; outside it, only a drag does.
        _ = switchedAway.handle(.setBuildMode(false))

        expectInvariantsHold(showingAll)
        expectInvariantsHold(switchedAway)
        #expect(ZoneOverlayModel(showingAll) == hidden)
        #expect(ZoneOverlayModel(switchedAway) == hidden)
    }

    @Test
    func `pressing shift without a move hides the zones and releasing it shows them again`() {
        var state = grabbedTerminal()
        drag(&state, to: CGPoint(x: 1_000, y: 300))

        _ = state.handle(.pointer(.shiftChanged(isShiftDown: true)))
        expectInvariantsHold(state)
        #expect(ZoneOverlayModel(state) == hidden)

        _ = state.handle(.pointer(.shiftChanged(isShiftDown: false)))
        expectInvariantsHold(state)
        #expect(ZoneOverlayModel(state) == ZoneOverlayModel(zones: [leftHalf, rightHalf], highlighted: 1))
    }

    @Test
    func `no zones show before a drag moves, while it resizes, or with the cursor on another display`() {
        let idle = Fixtures.launchedState(
            apps: [Fixtures.app(pid: 501, windows: [Fixtures.window(11, terminalFrame)])])
        let armed = grabbedTerminal()
        var resizing = grabbedTerminal()
        _ = resizing.handle(
            .pointer(.dragged(location: titleBar, frame: Frame(x: 40, y: 60, width: 900, height: 500))))
        var onTheSideDisplay = grabbedTerminal(displays: [Fixtures.mainDisplay, Fixtures.sideDisplay])
        drag(&onTheSideDisplay, to: CGPoint(x: 1_600, y: 300))

        expectInvariantsHold(resizing)
        #expect(ZoneOverlayModel(idle) == hidden)
        #expect(ZoneOverlayModel(armed) == hidden)
        #expect(ZoneOverlayModel(resizing) == hidden)
        #expect(ZoneOverlayModel(onTheSideDisplay) == hidden)
    }

    @Test func `in build mode the zones show with their numbers without a drag`() {
        var state = Fixtures.launchedState(
            apps: [Fixtures.app(pid: 501, windows: [Fixtures.window(11, terminalFrame)])])
        _ = state.handle(.setBuildMode(true))
        expectInvariantsHold(state)

        let model = ZoneOverlayModel(state)

        #expect(model == ZoneOverlayModel(zones: [leftHalf, rightHalf], highlighted: nil))
        #expect(model.numbers == [1, 2])
    }

    @Test
    func `in build mode a drag still highlights the zone under the cursor, and leaving build mode hides the zones`() {
        var state = grabbedTerminal()
        _ = state.handle(.setBuildMode(true))
        drag(&state, to: CGPoint(x: 1_000, y: 300))

        #expect(ZoneOverlayModel(state) == ZoneOverlayModel(zones: [leftHalf, rightHalf], highlighted: 1))

        _ = state.handle(.pointer(.shiftChanged(isShiftDown: true)))
        #expect(ZoneOverlayModel(state) == ZoneOverlayModel(zones: [leftHalf, rightHalf], highlighted: nil))

        _ = state.handle(.pointer(.up(location: CGPoint(x: 1_000, y: 300), frame: terminalFrame)))
        _ = state.handle(.setBuildMode(false))
        expectInvariantsHold(state)
        #expect(ZoneOverlayModel(state) == hidden)
    }

    @Test func `a drag of a window on the AW2724HF shows no zones over either display and its drop snaps nowhere`()
        throws
    {
        let notesFrame = Frame(x: -142, y: -950, width: 960, height: 630)
        let grip = CGPoint(x: 300, y: -940)
        var state = Fixtures.launchedState(
            displays: Fixtures.arrangementA,
            apps: [
                Fixtures.app(pid: 501, windows: [Fixtures.window(11, terminalFrame)]),
                Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, notesFrame)]),
            ])
        _ = state.handle(.pointer(.down(location: grip, window: Fixtures.listed(21, pid: 502, bounds: notesFrame))))
        expectInvariantsHold(state)
        func moved(to cursor: CGPoint) -> Frame {
            Frame(
                x: notesFrame.x + cursor.x - grip.x, y: notesFrame.y + cursor.y - grip.y, width: notesFrame.width,
                height: notesFrame.height)
        }

        for cursor in [CGPoint(x: 600, y: -500), CGPoint(x: 1_000, y: 300), CGPoint(x: 700, y: -400)] {
            _ = state.handle(.pointer(.dragged(location: cursor, frame: moved(to: cursor))))
            expectInvariantsHold(state)
            #expect(ZoneOverlayModel(state) == hidden, "cursor at \(cursor)")
            guard case .moving(_, let highlighted) = state.drag else {
                Issue.record("not moving at \(cursor)")
                continue
            }
            #expect(highlighted == nil, "cursor at \(cursor)")
        }
        let cursor = CGPoint(x: 700, y: -400)
        let effects = state.handle(.pointer(.up(location: cursor, frame: moved(to: cursor))))

        expectInvariantsHold(state)
        #expect(effects == [])
        let workspace = try #require(state.workspaces.first { $0.id == state.desk.shown[Fixtures.externalID] })
        let member = try #require(workspace.members.values.first { $0.window == WindowKey(rawValue: 2) })
        #expect(
            workspace.arrangements[state.currentConfiguration]?.placements[member.id]
                == .free(frame: moved(to: cursor), display: Fixtures.externalID))
    }
}
