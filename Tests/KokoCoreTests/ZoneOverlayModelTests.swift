import CoreGraphics
import KokoCore
import Testing

struct ZoneOverlayModelTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let titleBar = CGPoint(x: 400, y: 70)
    /// The halves of the main display's visible frame.
    private let leftHalf = Frame(x: 0, y: 33, width: 756, height: 949)
    private let rightHalf = Frame(x: 756, y: 33, width: 756, height: 949)
    private let hidden = ZoneOverlayModel(display: nil, zones: [], highlighted: nil)
    private let main = Fixtures.mainDisplay.id
    /// The halves of the visible frames of arrangement A's MacBook and AW2724HF.
    private let macBookHalves = [
        Frame(x: 0, y: 33, width: 735, height: 857), Frame(x: 735, y: 33, width: 735, height: 857),
    ]
    private let externalHalves = [
        Frame(x: -242, y: -1_050, width: 960, height: 1_050), Frame(x: 718, y: -1_050, width: 960, height: 1_050),
    ]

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

        #expect(
            ZoneOverlayModel(state) == ZoneOverlayModel(display: main, zones: [leftHalf, rightHalf], highlighted: 1))
    }

    @Test
    func `the smallest zone under the cursor is highlighted`() throws {
        var state = grabbedTerminal()
        let configuration = state.currentConfiguration
        let index = try #require(state.workspaces.firstIndex { $0.id == state.desk.shown[Fixtures.mainDisplay.id] })
        state.workspaces[index].arrangements[configuration]?.zoneLayout = ZoneLayout(zones: [
            Zone(id: ZoneID(rawValue: 50), rect: ZoneRect(0, 0, 1, 1)),
            Zone(id: ZoneID(rawValue: 51), rect: ZoneRect(0, 0, 0.5, 1)),
        ])

        drag(&state, to: CGPoint(x: 1_000, y: 300))
        #expect(ZoneOverlayModel(state).highlighted == 0)

        drag(&state, to: CGPoint(x: 300, y: 300))

        #expect(
            ZoneOverlayModel(state)
                == ZoneOverlayModel(
                    display: main, zones: [Frame(x: 0, y: 33, width: 1_512, height: 949), leftHalf], highlighted: 1))
    }

    @Test
    func `the highlight moves to the next zone only once the cursor is 6 pt inside it`() {
        var state = grabbedTerminal()
        drag(&state, to: CGPoint(x: 700, y: 300))
        #expect(ZoneOverlayModel(state).highlighted == 0)

        drag(&state, to: CGPoint(x: 761, y: 300))
        #expect(
            ZoneOverlayModel(state) == ZoneOverlayModel(display: main, zones: [leftHalf, rightHalf], highlighted: 0))

        drag(&state, to: CGPoint(x: 762, y: 300))
        #expect(
            ZoneOverlayModel(state) == ZoneOverlayModel(display: main, zones: [leftHalf, rightHalf], highlighted: 1))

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
        #expect(
            ZoneOverlayModel(state) == ZoneOverlayModel(display: main, zones: [leftHalf, rightHalf], highlighted: 1))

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
        #expect(
            ZoneOverlayModel(state) == ZoneOverlayModel(display: main, zones: [leftHalf, rightHalf], highlighted: 1))
    }

    /// Replaces "no zones show before a drag moves, while it resizes, or
    /// with the cursor on another display": a drag onto another display now
    /// shows that display's zones (MVP 03 Issue 13).
    @Test
    func `no zones show before a drag moves or while it resizes`() {
        let idle = Fixtures.launchedState(
            apps: [Fixtures.app(pid: 501, windows: [Fixtures.window(11, terminalFrame)])])
        let armed = grabbedTerminal()
        var resizing = grabbedTerminal()
        _ = resizing.handle(
            .pointer(.dragged(location: titleBar, frame: Frame(x: 40, y: 60, width: 900, height: 500))))

        expectInvariantsHold(resizing)
        #expect(ZoneOverlayModel(idle) == hidden)
        #expect(ZoneOverlayModel(armed) == hidden)
        #expect(ZoneOverlayModel(resizing) == hidden)
    }

    @Test func `a drag with the cursor on the side display shows only the side display's zones`() {
        let side = Fixtures.sideDisplay
        var state = grabbedTerminal(displays: [Fixtures.mainDisplay, side])

        drag(&state, to: CGPoint(x: 1_600, y: 300))

        #expect(
            ZoneOverlayModel(state)
                == ZoneOverlayModel(
                    display: side.id,
                    zones: [
                        Frame(x: 1_512, y: 0, width: 1_280, height: 1_415),
                        Frame(x: 2_792, y: 0, width: 1_280, height: 1_415),
                    ], highlighted: 0))
    }

    /// Arrangement A after a first launch: Terminal's window 11 (key 1) on
    /// the MacBook and Notes' window 21 (key 2) on the AW2724HF, each a
    /// member of the workspace its display shows.
    private func arrangementA() -> WorkspaceState {
        let state = Fixtures.launchedState(
            displays: Fixtures.arrangementA,
            apps: [
                Fixtures.app(pid: 501, windows: [Fixtures.window(11, terminalFrame)]),
                Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, notesFrame)]),
            ])
        expectInvariantsHold(state)
        return state
    }

    private let notesFrame = Frame(x: -142, y: -950, width: 960, height: 630)

    @Test func `in build mode the zones show with their numbers without a drag`() {
        var state = Fixtures.launchedState(
            apps: [Fixtures.app(pid: 501, windows: [Fixtures.window(11, terminalFrame)])])
        _ = state.handle(.setBuildMode(true))
        expectInvariantsHold(state)

        let model = ZoneOverlayModel(state)

        #expect(model == ZoneOverlayModel(display: main, zones: [leftHalf, rightHalf], highlighted: nil))
        #expect(model.numbers == [1, 2])
    }

    @Test func `the accordion marks follow the zones in build mode and during a drag`() throws {
        var state = grabbedTerminal()
        _ = state.handle(.setBuildMode(true))
        let zones = try #require(state.workspaces[0].arrangements[state.currentConfiguration]?.zoneLayout).zones
        _ = state.handle(.setAccordion(.vertical, zone: zones[1].id, on: main))
        expectInvariantsHold(state)

        #expect(ZoneOverlayModel(state).accordions == [nil, .vertical])

        drag(&state, to: CGPoint(x: 1_000, y: 300))

        #expect(ZoneOverlayModel(state).highlighted == 1)
        #expect(ZoneOverlayModel(state).accordions == [nil, .vertical])
        #expect(hidden.accordions == [])
    }

    @Test
    func `in build mode a drag still highlights the zone under the cursor, and leaving build mode hides the zones`() {
        var state = grabbedTerminal()
        _ = state.handle(.setBuildMode(true))
        drag(&state, to: CGPoint(x: 1_000, y: 300))

        #expect(
            ZoneOverlayModel(state) == ZoneOverlayModel(display: main, zones: [leftHalf, rightHalf], highlighted: 1))

        _ = state.handle(.pointer(.shiftChanged(isShiftDown: true)))
        #expect(
            ZoneOverlayModel(state) == ZoneOverlayModel(display: main, zones: [leftHalf, rightHalf], highlighted: nil))

        _ = state.handle(.pointer(.up(location: CGPoint(x: 1_000, y: 300), frame: terminalFrame)))
        _ = state.handle(.setBuildMode(false))
        expectInvariantsHold(state)
        #expect(ZoneOverlayModel(state) == hidden)
    }

    /// Replaces Issue 04's "a drag of a window on the AW2724HF shows no
    /// zones over either display and its drop snaps nowhere" (MVP 03 Issue 13).
    @Test func `a drag of a window on the AW2724HF shows the zones of the display under the cursor and snaps there`()
        throws
    {
        let grip = CGPoint(x: 300, y: -940)
        var state = arrangementA()
        _ = state.handle(.pointer(.down(location: grip, window: Fixtures.listed(21, pid: 502, bounds: notesFrame))))
        expectInvariantsHold(state)
        func moved(to cursor: CGPoint) -> Frame {
            Frame(
                x: notesFrame.x + cursor.x - grip.x, y: notesFrame.y + cursor.y - grip.y, width: notesFrame.width,
                height: notesFrame.height)
        }
        let expected = [
            (
                CGPoint(x: 600, y: -500),
                ZoneOverlayModel(display: Fixtures.externalID, zones: externalHalves, highlighted: 0)
            ),
            (
                CGPoint(x: 1_000, y: 300),
                ZoneOverlayModel(display: Fixtures.macBookID, zones: macBookHalves, highlighted: 1)
            ),
            (
                CGPoint(x: 700, y: -400),
                ZoneOverlayModel(display: Fixtures.externalID, zones: externalHalves, highlighted: 0)
            ),
        ]

        for (cursor, model) in expected {
            _ = state.handle(.pointer(.dragged(location: cursor, frame: moved(to: cursor))))
            expectInvariantsHold(state)
            #expect(ZoneOverlayModel(state) == model, "cursor at \(cursor)")
        }
        let cursor = CGPoint(x: 700, y: -400)
        let effects = state.handle(.pointer(.up(location: cursor, frame: moved(to: cursor))))

        expectInvariantsHold(state)
        let workspace = try #require(state.workspaces.first { $0.id == state.desk.shown[Fixtures.externalID] })
        let member = try #require(workspace.members.values.first { $0.window == WindowKey(rawValue: 2) })
        let left = try #require(workspace.arrangements[state.currentConfiguration]?.zoneLayout?.zones.first)
        #expect(
            effects == [
                .restore(
                    window: WindowKey(rawValue: 2), binding: LiveBinding(pid: 502, processStart: 5_020, windowID: 21),
                    frame: externalHalves[0])
            ])
        #expect(
            workspace.arrangements[state.currentConfiguration]?.placements[member.id]
                == .zone(id: left.id, display: Fixtures.externalID))
    }

    @Test(arguments: [true, false])
    func `in build mode with no window moving the overlay draws the build display's zones only`(onTheExternal: Bool) {
        var state = arrangementA()
        TwoDisplayDesk.focus(onTheExternal ? Fixtures.externalID : Fixtures.macBookID, in: &state)
        _ = state.handle(.setBuildMode(true))
        expectInvariantsHold(state)

        let expected =
            onTheExternal
            ? ZoneOverlayModel(display: Fixtures.externalID, zones: externalHalves, highlighted: nil)
            : ZoneOverlayModel(display: Fixtures.macBookID, zones: macBookHalves, highlighted: nil)
        #expect(ZoneOverlayModel(state) == expected)
    }

    @Test
    func
        `in build mode on the AW2724HF a window moving without shift draws the display under the cursor, and the build display again with shift`()
    {
        var state = arrangementA()
        TwoDisplayDesk.focus(Fixtures.externalID, in: &state)
        _ = state.handle(.setBuildMode(true))
        let grip = CGPoint(x: 100, y: -940)
        _ = state.handle(.pointer(.down(location: grip, window: Fixtures.listed(21, pid: 502, bounds: notesFrame))))
        let cursor = CGPoint(x: 700, y: 500)
        _ = state.handle(
            .pointer(
                .dragged(
                    location: cursor,
                    frame: Frame(
                        x: notesFrame.x + cursor.x - grip.x, y: notesFrame.y + cursor.y - grip.y,
                        width: notesFrame.width, height: notesFrame.height))))
        expectInvariantsHold(state)
        #expect(
            ZoneOverlayModel(state)
                == ZoneOverlayModel(display: Fixtures.macBookID, zones: macBookHalves, highlighted: 0))

        _ = state.handle(.pointer(.shiftChanged(isShiftDown: true)))
        #expect(
            ZoneOverlayModel(state)
                == ZoneOverlayModel(display: Fixtures.externalID, zones: externalHalves, highlighted: nil))
    }

    @Test func `each zone is labelled with its number, followed by its accordion mark`() {
        let model = ZoneOverlayModel(
            display: main, zones: [leftHalf, rightHalf, terminalFrame], highlighted: nil,
            accordions: [nil, .horizontal, .vertical])

        #expect(model.labels == ["1", "2 ↔", "3 ↕"])
    }
}
