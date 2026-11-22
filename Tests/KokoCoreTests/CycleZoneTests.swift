import KokoCore
import Testing

/// `cycleZone`, the event behind ⌃⌥⌘C.
struct CycleZoneTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let notesFrame = Frame(x: 100, y: 100, width: 600, height: 400)
    private let main = Fixtures.mainDisplay.id

    private let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private let terminal12 = LiveBinding(pid: 501, processStart: 5_010, windowID: 12)
    private let terminal13 = LiveBinding(pid: 501, processStart: 5_010, windowID: 13)

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }
    private func member(_ rawValue: Int) -> MemberID { MemberID(rawValue: rawValue) }

    /// Workspace 1 with Terminal's windows 11, 12 and 13 and Notes' window 21
    /// (keys and members 1 to 4), all free; the members in `zoned` are then
    /// placed in the right zone of the default template, and the windows with
    /// the keys in `leftAlone` are left alone. The window `front` (of
    /// Terminal, or Notes for 21) gets focus last, so it is the front window;
    /// nil leaves none.
    private func desk(zoned: [Int], front: UInt32?, leftAlone: [Int] = []) throws -> WorkspaceState {
        var state = Fixtures.launchedState(apps: [
            Fixtures.app(
                pid: 501, bundleID: "com.apple.Terminal",
                windows: [11, 12, 13].map { Fixtures.window($0, terminalFrame) }),
            Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, notesFrame)]),
        ])
        for rawValue in leftAlone { state.windows[key(rawValue)]?.isLeftAlone = true }
        let configuration = state.currentConfiguration
        let rightZone = try #require(state.workspaces[0].arrangements[configuration]?.zoneLayout).zones[1].id
        for rawValue in zoned {
            state.workspaces[0].arrangements[configuration]?.placements[member(rawValue)] =
                .zone(id: rightZone, display: main)
        }
        expectInvariantsHold(state)
        if let front {
            _ = state.handle(.activated(pid: front == 21 ? 502 : 501, focusedWindow: front))
            expectInvariantsHold(state)
        }
        return state
    }

    @Test func `in a zone of three each press focuses the next window by key and wraps around`() throws {
        var state = try desk(zoned: [1, 2, 3], front: 11)
        let windows = state.windows

        for (next, binding) in [(2, terminal12), (3, terminal13), (1, terminal11)] {
            let effects = state.handle(.cycleZone)

            expectInvariantsHold(state)
            #expect(effects == [.focus(window: key(next), binding: binding)])
            #expect(state.shownWorkspace(on: main)?.lastFocused == member(next))
            #expect(state.focusHistory.first == member(next))
            #expect(state.windows == windows)
        }
    }

    @Test
    func `in a three-window accordion zone each press walks the edges by ascending key, wraps, and moves nothing`()
        throws
    {
        var state = try desk(zoned: [1, 2, 3], front: 11)
        let configuration = state.currentConfiguration
        state.workspaces[0].arrangements[configuration]?.zoneLayout?.zones[1].accordion = .vertical
        expectInvariantsHold(state)
        let windows = state.windows

        for (next, binding) in [(2, terminal12), (3, terminal13), (1, terminal11)] {
            let effects = state.handle(.cycleZone)

            expectInvariantsHold(state)
            #expect(effects == [.focus(window: key(next), binding: binding)])
            #expect(state.windows == windows)
        }
    }

    @Test func `members of the same zone stack whatever display their placement names`() throws {
        var state = try desk(zoned: [1, 2], front: 11)
        let configuration = state.currentConfiguration
        guard case .zone(let zone, _)? = state.workspaces[0].arrangements[configuration]?.placements[member(2)] else {
            Issue.record("member 2 is not in a zone")
            return
        }
        state.workspaces[0].arrangements[configuration]?.placements[member(2)] = .zone(
            id: zone, display: Fixtures.sideDisplay.id)
        expectInvariantsHold(state)

        let effects = state.handle(.cycleZone)

        expectInvariantsHold(state)
        #expect(effects == [.focus(window: key(2), binding: terminal12)])
    }

    @Test func `the next window is found from the front one, wherever it is in the order`() throws {
        var state = try desk(zoned: [1, 2, 3], front: 13)

        let effects = state.handle(.cycleZone)

        expectInvariantsHold(state)
        #expect(effects == [.focus(window: key(1), binding: terminal11)])
        #expect(state.shownWorkspace(on: main)?.lastFocused == member(1))
    }

    @Test func `a window of the zone that is left alone is skipped`() throws {
        var state = try desk(zoned: [1, 2, 3], front: 11, leftAlone: [2])

        let effects = state.handle(.cycleZone)

        expectInvariantsHold(state)
        #expect(effects == [.focus(window: key(3), binding: terminal13)])
    }

    @Test(arguments: [
        (zoned: [1], front: UInt32?.some(11), leftAlone: [Int]()),
        (zoned: [1, 2, 3], front: UInt32?.some(21), leftAlone: []),
        (zoned: [1, 2, 3], front: UInt32?.none, leftAlone: []),
        // 1 and 2 are stacked but 2 is left alone, so 1 has no shown companion.
        (zoned: [1, 2], front: UInt32?.some(11), leftAlone: [2]),
    ])
    func `with the front window alone in its zone, free, or none, nothing changes`(
        zoned: [Int], front: UInt32?, leftAlone: [Int]
    ) throws {
        var state = try desk(zoned: zoned, front: front, leftAlone: leftAlone)
        let before = state

        let effects = state.handle(.cycleZone)

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state == before)
    }

    @Test func `before the first launch nothing changes`() {
        var unlaunched = WorkspaceState()

        #expect(unlaunched.handle(.cycleZone) == [])
        #expect(unlaunched == WorkspaceState())
    }

    /// Arrangement A: Terminal's windows 11 and 12 (keys 1 and 2) on the
    /// MacBook in Workspace 1 and Notes' windows 21 and 22 (keys 3 and 4) on
    /// the AW2724HF in Workspace 2, each pair stacked in one zone of its
    /// workspace, 12 and then 21 focused last.
    @Test func `on the AW2724HF it cycles the AW2724HF workspace's zone and leaves the MacBook's windows alone`() throws
    {
        let onTheExternal = Frame(x: -142, y: -950, width: 960, height: 630)
        var state = Fixtures.launchedState(
            displays: Fixtures.arrangementA,
            apps: [
                Fixtures.app(
                    pid: 501, bundleID: "com.apple.Terminal",
                    windows: [11, 12].map { Fixtures.window($0, terminalFrame) }),
                Fixtures.app(
                    pid: 502, bundleID: "com.apple.Notes", windows: [21, 22].map { Fixtures.window($0, onTheExternal) }),
            ])
        let configuration = state.currentConfiguration
        for (index, stacked) in [(0, [1, 2]), (1, [3, 4])] {
            let zone = try #require(
                state.workspaces[index].arrangements[configuration]?.zoneLayout?.zones.first?.id)
            for rawValue in stacked {
                state.workspaces[index].arrangements[configuration]?.placements[member(rawValue)] = .zone(
                    id: zone, display: Fixtures.macBookID)
            }
        }
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))
        _ = state.handle(.activated(pid: 502, focusedWindow: 21))
        expectInvariantsHold(state)
        #expect(state.focusedDisplay == Fixtures.externalID)
        let macBookWorkspace = state.workspaces[0]

        let effects = state.handle(.cycleZone)

        expectInvariantsHold(state)
        #expect(effects == [.focus(window: key(4), binding: LiveBinding(pid: 502, processStart: 5_020, windowID: 22))])
        #expect(state.shownWorkspace(on: Fixtures.externalID)?.lastFocused == member(4))
        #expect(state.workspaces[0] == macBookWorkspace)
    }
}
