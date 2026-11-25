import CoreGraphics
import KokoCore
import Testing

/// A free window's placement follows a move or resize koko observes from
/// any other app (Raycast, Rectangle, the app itself, a script), never
/// koko's own (daily-workflow-gaps Issue 14), and the frame its app settles
/// on after koko restores it (Issue 16). Zoned windows keep their zone.
struct OtherAppMovesTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let vimFrame = Frame(x: 600, y: 200, width: 800, height: 500)
    private let groceriesFrame = Frame(x: 100, y: 100, width: 600, height: 400)
    private let recipesFrame = Frame(x: 700, y: 300, width: 600, height: 400)
    /// Where another app moves a window to, on the main display.
    private let movedFrame = Frame(x: 200, y: 150, width: 700, height: 450)
    /// The right half of the main display's visible frame.
    private let rightHalf = Frame(x: 756, y: 33, width: 756, height: 949)
    /// One point inside the bottom-right corner of the main display's visible frame.
    private let parkPoint = CGPoint(x: 1511, y: 981)
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)
    private let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private let notes21 = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }

    /// The restore `effects` hold for the window `key`, if any.
    private func restored(_ effects: [Effect], _ key: WindowKey) -> Frame? {
        effects.lazy.compactMap { effect -> Frame? in
            guard case .restore(let window, _, let frame) = effect, window == key else { return nil }
            return frame
        }.first
    }

    /// A parked window of `width` × `height` at the main display's park point.
    private func parked(_ frame: Frame) -> Frame {
        Frame(x: parkPoint.x, y: parkPoint.y, width: frame.width, height: frame.height)
    }

    /// Workspace 1 active with Terminal's windows 11 and 12 (keys 1 and 2,
    /// free), and workspace 2 parked with Notes' windows 21 in the
    /// right-half zone and 22 free (keys 3 and 4). koko's last restores, of
    /// windows 11 and 12 by the switch back to workspace 1, are answered.
    private func twoWorkspaces() throws -> WorkspaceState {
        let terminalWindows = [Fixtures.window(11, terminalFrame), Fixtures.window(12, vimFrame)]
        var state = Fixtures.launchedState(apps: [terminal(terminalWindows)])
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        _ = state.handle(.newWorkspace)
        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal(terminalWindows),
                    notes([Fixtures.window(21, groceriesFrame), Fixtures.window(22, recipesFrame)]),
                ])))
        let index = try #require(state.workspaces.firstIndex { $0.id == workspace2 })
        let rightZone = try #require(
            state.workspaces[index].arrangements[state.currentConfiguration]?.zoneLayout
        )
        .zones[1].id
        state.workspaces[index].arrangements[state.currentConfiguration]?.placements[MemberID(rawValue: 3)] =
            .zone(id: rightZone, display: Fixtures.mainDisplay.id)
        _ = state.handle(.activated(pid: 502, focusedWindow: 22))
        _ = state.handle(.switchTo(workspace1))
        _ = state.handle(workspace1Shown(terminal11At: terminalFrame))
        expectInvariantsHold(state)
        return state
    }

    private func terminal(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: windows)
    }

    private func notes(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: windows)
    }

    /// An observation with workspace 1 shown, window 11 at `frame`, and
    /// workspace 2's windows parked; `beingMoved` are koko's moves still pending.
    private func workspace1Shown(
        terminal11At frame: Frame, beingMoved: Set<WindowKey> = [], isLeftMouseDown: Bool = false
    ) -> Event {
        var observation = Fixtures.observation(apps: [
            terminal([Fixtures.window(11, frame), Fixtures.window(12, vimFrame)]),
            notes([Fixtures.window(21, parked(groceriesFrame)), Fixtures.window(22, parked(recipesFrame))]),
        ])
        observation.windowsBeingMoved = beingMoved
        observation.isLeftMouseDown = isLeftMouseDown
        return .observed(observation)
    }

    /// An observation with workspace 2 shown, window 21 at `frame`, and
    /// workspace 1's windows parked.
    private func workspace2Shown(notes21At frame: Frame) -> Event {
        .observed(
            Fixtures.observation(apps: [
                terminal([Fixtures.window(11, parked(terminalFrame)), Fixtures.window(12, parked(vimFrame))]),
                notes([Fixtures.window(21, frame), Fixtures.window(22, recipesFrame)]),
            ]))
    }

    /// Switches to workspace 2 and back to workspace 1, and returns the
    /// effects of the switch back.
    private func switchAwayAndBack(_ state: inout WorkspaceState) -> [Effect] {
        _ = state.handle(.switchTo(workspace2))
        expectInvariantsHold(state)
        let back = state.handle(.switchTo(workspace1))
        expectInvariantsHold(state)
        return back
    }

    @Test func `a free window another app moved comes back at its new frame after a switch away and back`() throws {
        var state = try twoWorkspaces()

        _ = state.handle(workspace1Shown(terminal11At: movedFrame))
        expectInvariantsHold(state)
        let back = switchAwayAndBack(&state)

        #expect(restored(back, key(1)) == movedFrame)
        #expect(
            state.workspaces[0].arrangements[state.currentConfiguration]?.placements[MemberID(rawValue: 1)]
                == .free(frame: movedFrame, display: Fixtures.mainDisplay.id))
    }

    @Test func `a free window whose app answers koko's restore at another size comes back at that size`() throws {
        var state = try twoWorkspaces()
        _ = state.handle(.switchTo(workspace2))
        #expect(restored(state.handle(.switchTo(workspace1)), key(1)) == terminalFrame)
        // The app widens itself before koko first sees it, and a later scan sees the same.
        let settled = Frame(x: 40, y: 60, width: 1000, height: 500)

        _ = state.handle(workspace1Shown(terminal11At: settled))
        _ = state.handle(workspace1Shown(terminal11At: settled))
        expectInvariantsHold(state)
        let back = switchAwayAndBack(&state)

        #expect(restored(back, key(1)) == settled)
        #expect(
            state.workspaces[0].arrangements[state.currentConfiguration]?.placements[MemberID(rawValue: 1)]
                == .free(frame: settled, display: Fixtures.mainDisplay.id))
    }

    @Test func `an app answering koko's restore with koko's own frame changes nothing`() throws {
        var state = try twoWorkspaces()
        _ = state.handle(.switchTo(workspace2))
        _ = state.handle(.switchTo(workspace1))
        let before = state.workspaces[0].arrangements[state.currentConfiguration]?.placements

        _ = state.handle(workspace1Shown(terminal11At: terminalFrame))
        expectInvariantsHold(state)

        #expect(state.workspaces[0].arrangements[state.currentConfiguration]?.placements == before)
        #expect(restored(switchAwayAndBack(&state), key(1)) == terminalFrame)
    }

    @Test func `an app that answers koko's restore partway and then resizes again keeps the last frame`() throws {
        var state = try twoWorkspaces()
        _ = state.handle(.switchTo(workspace2))
        _ = state.handle(.switchTo(workspace1))
        let partway = Frame(x: 40, y: 60, width: 900, height: 500)
        let settled = Frame(x: 40, y: 60, width: 1000, height: 520)

        _ = state.handle(workspace1Shown(terminal11At: partway))
        _ = state.handle(workspace1Shown(terminal11At: settled))
        expectInvariantsHold(state)

        #expect(restored(switchAwayAndBack(&state), key(1)) == settled)
    }

    @Test func `a zoned window whose app answers koko's restore at another size goes back to its zone`() throws {
        var state = try twoWorkspaces()
        #expect(restored(state.handle(.switchTo(workspace2)), key(3)) == rightHalf)
        let answered = Frame(x: 756, y: 33, width: 700, height: 949)

        _ = state.handle(workspace2Shown(notes21At: answered))
        _ = state.handle(workspace2Shown(notes21At: answered))
        expectInvariantsHold(state)
        _ = state.handle(.switchTo(workspace1))
        expectInvariantsHold(state)
        let back = state.handle(.switchTo(workspace2))

        expectInvariantsHold(state)
        #expect(restored(back, key(3)) == rightHalf)
    }

    @Test func `a frame seen while koko's restore of the window is pending does not become its placement`() throws {
        var state = try twoWorkspaces()

        _ = state.handle(workspace1Shown(terminal11At: movedFrame, beingMoved: [key(1)]))
        expectInvariantsHold(state)
        let back = switchAwayAndBack(&state)

        #expect(restored(back, key(1)) == terminalFrame)
    }

    @Test func `a frame seen with the left mouse button down does not become the placement`() throws {
        var state = try twoWorkspaces()

        _ = state.handle(workspace1Shown(terminal11At: movedFrame, isLeftMouseDown: true))
        _ = state.handle(workspace1Shown(terminal11At: movedFrame))
        expectInvariantsHold(state)
        let back = switchAwayAndBack(&state)

        #expect(restored(back, key(1)) == terminalFrame)
    }

    @Test func `a frame seen while koko's drag holds the window does not become the placement`() throws {
        var state = try twoWorkspaces()
        let titleBar = CGPoint(x: terminalFrame.x + 360, y: terminalFrame.y + 10)
        _ = state.handle(
            .pointer(.down(location: titleBar, window: Fixtures.listed(11, pid: 501, bounds: terminalFrame))))
        #expect(state.drag.grab?.window == key(1))

        // The button reads up, as when the mouse tap missed the mouse-up.
        _ = state.handle(workspace1Shown(terminal11At: movedFrame))

        expectInvariantsHold(state)
        #expect(
            state.workspaces[0].arrangements[state.currentConfiguration]?.placements[MemberID(rawValue: 1)]
                == .free(frame: terminalFrame, display: Fixtures.mainDisplay.id))
    }

    @Test func `a window seen at its park point keeps its placement`() throws {
        var state = try twoWorkspaces()
        _ = state.handle(.switchTo(workspace2))
        _ = state.handle(workspace2Shown(notes21At: rightHalf))

        _ = state.handle(workspace2Shown(notes21At: rightHalf))
        expectInvariantsHold(state)
        let back = state.handle(.switchTo(workspace1))

        expectInvariantsHold(state)
        #expect(restored(back, key(1)) == terminalFrame)
    }

    @Test func `a zoned window another app moved comes back to its zone after a switch away and back`() throws {
        var state = try twoWorkspaces()
        _ = state.handle(.switchTo(workspace2))
        _ = state.handle(workspace2Shown(notes21At: rightHalf))

        _ = state.handle(workspace2Shown(notes21At: movedFrame))
        expectInvariantsHold(state)
        _ = state.handle(.switchTo(workspace1))
        expectInvariantsHold(state)
        let back = state.handle(.switchTo(workspace2))

        expectInvariantsHold(state)
        #expect(restored(back, key(3)) == rightHalf)
    }

    @Test func `the frame koko moves a window below the bar to stays its placement when its app puts it back`() {
        let display = BelowTheBarTests.macBook
        let below = Frame(x: 100, y: display.visibleFrame.y + 100, width: 800, height: 500)
        let overBar = Frame(x: 100, y: display.visibleFrame.y - BelowTheBarTests.inset, width: 800, height: 500)
        let keptBelow = Frame(x: 100, y: display.visibleFrame.y, width: 800, height: 500)
        func observed(_ frame: Frame) -> Event {
            .observed(
                Fixtures.observation(
                    displays: BelowTheBarTests.barred,
                    apps: [Fixtures.app(pid: 501, windows: [Fixtures.window(11, frame)])]))
        }
        var state = Fixtures.launchedState(
            displays: BelowTheBarTests.barred, apps: [Fixtures.app(pid: 501, windows: [Fixtures.window(11, below)])])

        #expect(state.handle(observed(overBar)) == [.restore(window: key(1), binding: terminal11, frame: keptBelow)])
        _ = state.handle(observed(keptBelow))
        #expect(state.handle(observed(overBar)) == [])
        _ = state.handle(observed(overBar))

        expectInvariantsHold(state)
        #expect(
            state.workspaces[0].arrangements[state.currentConfiguration]?.placements[MemberID(rawValue: 1)]
                == .free(frame: keptBelow, display: display.id))
    }

    /// `TwoDisplayDesk` with Terminal's window 11 focused on the MacBook.
    private func twoDisplays() -> WorkspaceState {
        var state = TwoDisplayDesk.launched()
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        expectInvariantsHold(state)
        return state
    }

    /// An observation of fixture A with Terminal's window 11 at `terminal`
    /// and Notes' window 21 at `notes`.
    private func onTwoDisplays(terminal: Frame, notes: Frame) -> Event {
        .observed(
            Fixtures.observation(
                displays: Fixtures.arrangementA,
                apps: [
                    Fixtures.app(pid: 501, windows: [Fixtures.window(11, terminal)]),
                    Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, notes)]),
                ]))
    }

    @Test
    func `a frame macOS answers koko's swap with does not become the placement, so the swap back puts the window back`()
        throws
    {
        var state = twoDisplays()
        let there = state.handle(.swapShownWorkspaces(from: Fixtures.macBookID, to: Fixtures.externalID))
        let terminalThere = try #require(restored(there, key(1)))
        let notesThere = try #require(restored(there, key(2)))
        let answered = Frame(
            x: terminalThere.x, y: terminalThere.y, width: terminalThere.width - 10, height: terminalThere.height)

        _ = state.handle(onTwoDisplays(terminal: answered, notes: notesThere))
        _ = state.handle(onTwoDisplays(terminal: answered, notes: notesThere))
        expectInvariantsHold(state)
        let back = state.handle(.swapShownWorkspaces(from: Fixtures.externalID, to: Fixtures.macBookID))

        expectInvariantsHold(state)
        #expect(restored(back, key(1)) == TwoDisplayDesk.terminalFrame)
    }

    @Test func `a free window another app moved comes back at its new frame after a swap there and back`() throws {
        var state = twoDisplays()
        let moved = Frame(x: 100, y: 120, width: 700, height: 500)

        _ = state.handle(onTwoDisplays(terminal: moved, notes: TwoDisplayDesk.notesFrame))
        expectInvariantsHold(state)
        let there = state.handle(.swapShownWorkspaces(from: Fixtures.macBookID, to: Fixtures.externalID))
        let terminalThere = try #require(restored(there, key(1)))
        let notesThere = try #require(restored(there, key(2)))
        _ = state.handle(onTwoDisplays(terminal: terminalThere, notes: notesThere))
        let back = state.handle(.swapShownWorkspaces(from: Fixtures.externalID, to: Fixtures.macBookID))

        expectInvariantsHold(state)
        #expect(restored(back, key(1)) == moved)
    }

    @Test func `a window whose app widens it after the swap back puts it on the AW2724HF comes back at that width`()
        throws
    {
        var state = twoDisplays()
        let there = state.handle(.swapShownWorkspaces(from: Fixtures.macBookID, to: Fixtures.externalID))
        _ = state.handle(
            onTwoDisplays(terminal: try #require(restored(there, key(1))), notes: try #require(restored(there, key(2))))
        )
        #expect(
            restored(state.handle(.swapShownWorkspaces(from: Fixtures.externalID, to: Fixtures.macBookID)), key(2))
                == TwoDisplayDesk.notesFrame)
        let widened = Frame(x: -142, y: -950, width: 1200, height: 630)

        _ = state.handle(onTwoDisplays(terminal: TwoDisplayDesk.terminalFrame, notes: widened))
        _ = state.handle(onTwoDisplays(terminal: TwoDisplayDesk.terminalFrame, notes: widened))
        expectInvariantsHold(state)
        let thereAgain = state.handle(.swapShownWorkspaces(from: Fixtures.macBookID, to: Fixtures.externalID))
        _ = state.handle(
            onTwoDisplays(
                terminal: try #require(restored(thereAgain, key(1))), notes: try #require(restored(thereAgain, key(2))))
        )
        let back = state.handle(.swapShownWorkspaces(from: Fixtures.externalID, to: Fixtures.macBookID))

        expectInvariantsHold(state)
        #expect(restored(back, key(2)) == widened)
    }
}
