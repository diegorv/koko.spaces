import CoreGraphics
import KokoCore
import Testing

/// `focusDisplay` (`koko focus-display`): the display becomes the focused
/// display and its front window is focused; no mode ends, no window moves,
/// and no display's `shown` or `previous` changes.
struct FocusDisplayTests {
    private let macBook = Fixtures.macBookID
    private let external = Fixtures.externalID
    private let terminalMember = MemberID(rawValue: 1)
    private let notesMember = MemberID(rawValue: 2)

    /// `TwoDisplayDesk` with Notes' window focused on the AW2724HF, then
    /// Terminal's on the MacBook, so the MacBook is the focused display.
    private func desk() -> WorkspaceState {
        var state = TwoDisplayDesk.launched()
        _ = state.handle(.activated(pid: 502, focusedWindow: 21))
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        expectInvariantsHold(state)
        #expect(state.focusedDisplay == macBook)
        #expect(state.focusHistory == [terminalMember, notesMember])
        return state
    }

    /// `before` with only what a focus of the AW2724HF changes: the focused
    /// display, and Notes' member first in the focus history.
    private func focusedOnTheExternal(_ before: WorkspaceState) -> WorkspaceState {
        var expected = before
        expected.focusedDisplay = external
        expected.focusHistory = [notesMember, terminalMember]
        return expected
    }

    private var notesFocus: [Effect] { [.focus(window: WindowKey(rawValue: 2), binding: TwoDisplayDesk.notes21)] }

    @Test func `focusDisplay focuses that display's front window and changes nothing else`() {
        var state = desk()
        let before = state

        let effects = state.handle(.focusDisplay(external))

        expectInvariantsHold(state)
        #expect(effects == notesFocus)
        #expect(state == focusedOnTheExternal(before))
    }

    @Test func `focusDisplay during show all keeps show all and moves no window`() {
        var state = desk()
        _ = state.handle(.showAll)
        expectInvariantsHold(state)
        #expect(state.desk.view == .showingAll)
        let before = state

        let effects = state.handle(.focusDisplay(external))

        expectInvariantsHold(state)
        #expect(effects == notesFocus)
        #expect(state == focusedOnTheExternal(before))
        #expect(state.desk.view == .showingAll)
    }

    @Test func `focusDisplay in build mode keeps build mode on its display and moves no window`() {
        var state = desk()
        _ = state.handle(.setBuildMode(true))
        expectInvariantsHold(state)
        #expect(state.desk.view == .building)
        #expect(state.desk.buildDisplay == macBook)
        let before = state

        let effects = state.handle(.focusDisplay(external))

        expectInvariantsHold(state)
        #expect(effects == notesFocus)
        #expect(state == focusedOnTheExternal(before))
        #expect(state.desk.buildDisplay == macBook)
    }

    @Test func `focusDisplay on a display that shows no window activates koko`() {
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA)
        expectInvariantsHold(state)
        var expected = state
        expected.focusedDisplay = external

        let effects = state.handle(.focusDisplay(external))

        expectInvariantsHold(state)
        #expect(effects == [.activateKoko])
        #expect(state == expected)
    }

    /// koko's own activation after the move is that of an app with no tracked
    /// window, so a bare-desktop click before it would pull the focus back.
    @Test func `focusDisplay forgets a bare-desktop click, so koko's activation keeps that display`() {
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA)
        _ = state.handle(.pointer(.down(location: CGPoint(x: 1200, y: 700), window: nil)))
        #expect(state.desktopClickDisplay == macBook)

        let effects = state.handle(.focusDisplay(external))
        _ = state.handle(.activated(pid: 9999, focusedWindow: nil))

        expectInvariantsHold(state)
        #expect(effects == [.activateKoko])
        #expect(state.desktopClickDisplay == nil)
        #expect(state.focusedDisplay == external)
    }

    @Test func `focusDisplay on a display that is not connected changes nothing`() {
        var state = desk()
        let before = state

        let effects = state.handle(.focusDisplay(DisplayID(uuid: "GONE", index: 0)))

        #expect(effects == [])
        #expect(state == before)
    }
}
