import CoreGraphics
import KokoCore
import Testing

struct FocusBorderModelTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let vimFrame = Frame(x: 700, y: 300, width: 600, height: 400)
    /// The left half of the main display's visible frame.
    private let leftHalf = Frame(x: 0, y: 33, width: 756, height: 949)
    private let none = FocusBorderModel(frame: nil)

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }

    /// Workspace 1 with Terminal's window 11 (key 1, member 1) placed in the
    /// left-half zone and shown there, and window 12 (key 2, member 2) free;
    /// window 11 focused.
    private func zonedTerminal() throws -> WorkspaceState {
        var state = Fixtures.launchedState(apps: [
            Fixtures.app(pid: 501, windows: [Fixtures.window(11, terminalFrame), Fixtures.window(12, vimFrame)])
        ])
        let index = try #require(state.workspaces.firstIndex { $0.id == state.desk.shown[Fixtures.mainDisplay.id] })
        let configuration = state.currentConfiguration
        let leftZone = try #require(
            state.workspaces[index].arrangements[configuration]?.zoneLayout
        )
        .zones[0].id
        state.workspaces[index].arrangements[configuration]?.placements[MemberID(rawValue: 1)] =
            .zone(id: leftZone, display: Fixtures.mainDisplay.id)
        state.windows[key(1)]?.visibility = .shown(frame: leftHalf)
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        expectInvariantsHold(state)
        return state
    }

    @Test func `the focused window placed in a zone is outlined at its shown frame, with its window id`() throws {
        let state = try zonedTerminal()

        #expect(FocusBorderModel(state) == FocusBorderModel(frame: leftHalf, windowID: 11))
    }

    @Test func `a focused free window, an untracked window and no window have no border`() throws {
        var free = try zonedTerminal()
        _ = free.handle(.activated(pid: 501, focusedWindow: 12))
        var untracked = try zonedTerminal()
        _ = untracked.handle(.activated(pid: 777, focusedWindow: 70))
        var nothing = try zonedTerminal()
        _ = nothing.handle(.activated(pid: 501, focusedWindow: nil))

        expectInvariantsHold(free)
        #expect(FocusBorderModel(free) == none)
        #expect(FocusBorderModel(untracked) == none)
        #expect(FocusBorderModel(nothing) == none)
    }

    @Test func `a left-alone window has no border`() throws {
        var state = try zonedTerminal()
        state.windows[key(1)]?.isLeftAlone = true

        expectInvariantsHold(state)
        #expect(FocusBorderModel(state) == none)
    }

    @Test func `a window parked by a switch away has no border`() throws {
        var state = try zonedTerminal()
        _ = state.handle(.newWorkspace)
        _ = state.handle(.setBuildMode(false))

        expectInvariantsHold(state)
        #expect(state.windows[key(1)]?.visibility == .parked(lastShown: leftHalf))
        #expect(FocusBorderModel(state) == none)
    }

    @Test func `a shown zoned member of a workspace that is not active has no border`() throws {
        // Invariant 4 parks such a window; the model does not rely on it.
        var state = try zonedTerminal()
        let first = state.desk.shown[Fixtures.mainDisplay.id]
        _ = state.handle(.newWorkspace)
        _ = state.handle(.setBuildMode(false))
        state.windows[key(1)]?.visibility = .shown(frame: leftHalf)

        #expect(state.desk.shown[Fixtures.mainDisplay.id] != first)
        #expect(FocusBorderModel(state) == none)
    }

    @Test func `no border while a drag is armed or moving`() throws {
        var state = try zonedTerminal()
        let titleBar = CGPoint(x: 300, y: 45)
        _ = state.handle(.pointer(.down(location: titleBar, window: Fixtures.listed(11, pid: 501, bounds: leftHalf))))
        expectInvariantsHold(state)
        #expect(state.drag != .idle)
        #expect(FocusBorderModel(state) == none)

        _ = state.handle(
            .pointer(
                .dragged(
                    location: CGPoint(x: 500, y: 245),
                    frame: Frame(x: 200, y: 233, width: leftHalf.width, height: leftHalf.height))))

        expectInvariantsHold(state)
        #expect(state.drag != .idle)
        #expect(FocusBorderModel(state) == none)
    }

    @Test func `build mode and show all have no border`() throws {
        var building = try zonedTerminal()
        _ = building.handle(.setBuildMode(true))
        var showingAll = try zonedTerminal()
        showingAll.desk.view = .showingAll

        expectInvariantsHold(building)
        #expect(building.desk.view == .building)
        #expect(FocusBorderModel(building) == none)
        #expect(FocusBorderModel(showingAll) == none)
    }

    // MARK: Arrangement A

    private let external = Fixtures.externalID
    /// The left half of the AW2724HF's visible frame in arrangement A.
    private let externalLeftHalf = Frame(x: -242, y: -1_050, width: 960, height: 1_050)

    /// Arrangement A after a first launch: Terminal's window 11 (key 1) in
    /// the left zone of the MacBook's workspace, and Notes' windows 21 (key 2)
    /// in the left zone of the AW2724HF's workspace and 22 (key 3) free there.
    private func zonedOnBothDisplays() throws -> WorkspaceState {
        let macBook = Fixtures.arrangementA[0]
        var state = Fixtures.launchedState(
            displays: Fixtures.arrangementA,
            apps: [
                Fixtures.app(pid: 501, windows: [Fixtures.window(11, terminalFrame)]),
                Fixtures.app(
                    pid: 502, bundleID: "com.apple.Notes",
                    windows: [
                        Fixtures.window(21, Frame(x: -142, y: -950, width: 960, height: 630)),
                        Fixtures.window(22, Frame(x: 900, y: -900, width: 600, height: 400)),
                    ]),
            ])
        let configuration = state.currentConfiguration
        for (key, display, frame) in [
            (key(1), macBook.id, Frame(x: 0, y: 33, width: 735, height: 857)), (key(2), external, externalLeftHalf),
        ] {
            let index = try #require(state.workspaces.firstIndex { $0.id == state.desk.shown[display] })
            let member = try #require(state.workspaces[index].members.values.first { $0.window == key }?.id)
            let left = try #require(state.workspaces[index].arrangements[configuration]?.zoneLayout?.zones.first)
            state.workspaces[index].arrangements[configuration]?.placements[member] = .zone(
                id: left.id, display: display)
            state.windows[key]?.visibility = .shown(frame: frame)
        }
        expectInvariantsHold(state)
        return state
    }

    @Test func `a focused zoned window on the AW2724HF, in the workspace shown there, is outlined`() throws {
        var state = try zonedOnBothDisplays()

        _ = state.handle(.activated(pid: 502, focusedWindow: 21))

        expectInvariantsHold(state)
        #expect(FocusBorderModel(state) == FocusBorderModel(frame: externalLeftHalf, windowID: 21))
    }

    @Test func `a focused free window on the AW2724HF has no border`() throws {
        var state = try zonedOnBothDisplays()

        _ = state.handle(.activated(pid: 502, focusedWindow: 22))

        expectInvariantsHold(state)
        #expect(FocusBorderModel(state) == none)
    }

    @Test func `a focused zoned member of a hidden workspace has no border with two displays`() throws {
        var state = try zonedOnBothDisplays()
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        let first = state.desk.shown[Fixtures.macBookID]
        _ = state.handle(.newWorkspace)
        _ = state.handle(.setBuildMode(false))
        // Invariant 4 parks such a window; the model does not rely on it.
        state.windows[key(1)]?.visibility = .shown(frame: Frame(x: 0, y: 33, width: 735, height: 857))
        state.focusedWindow = key(1)

        #expect(state.desk.shown[Fixtures.macBookID] != first)
        #expect(!state.desk.shown.values.contains { $0 == first })
        #expect(FocusBorderModel(state) == none)
    }
}
