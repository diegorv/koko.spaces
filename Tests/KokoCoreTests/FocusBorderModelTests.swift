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
            state.workspaces[index].arrangements[configuration]?.zoneLayouts[Fixtures.mainDisplay.id]
        )
        .zones[0].id
        state.workspaces[index].arrangements[configuration]?.placements[MemberID(rawValue: 1)] =
            .zone(id: leftZone, display: Fixtures.mainDisplay.id)
        state.windows[key(1)]?.visibility = .shown(frame: leftHalf)
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        expectInvariantsHold(state)
        return state
    }

    @Test func `the focused window placed in a zone is outlined at its shown frame`() throws {
        let state = try zonedTerminal()

        #expect(FocusBorderModel(state) == FocusBorderModel(frame: leftHalf))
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
}
