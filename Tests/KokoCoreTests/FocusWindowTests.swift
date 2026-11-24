import CoreGraphics
import KokoCore
import Testing

/// `focusWindow` (`koko focus`): one focus effect for a shown window and no
/// state change; the `activated` that macOS's report causes does the
/// bookkeeping.
struct FocusWindowTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let vimFrame = Frame(x: 700, y: 300, width: 600, height: 400)
    private let mailFrame = Frame(x: 100, y: 100, width: 600, height: 400)
    /// One point inside the bottom-right corner of the main display's visible frame.
    private let parkPoint = CGPoint(x: 1511, y: 981)

    private let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }

    private func terminal(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: windows)
    }

    private func mail(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 503, bundleID: "com.apple.mail", windows: windows)
    }

    private func parked(_ frame: Frame) -> Frame {
        Frame(x: parkPoint.x, y: parkPoint.y, width: frame.width, height: frame.height)
    }

    /// Workspace 1 with Terminal's windows 11 and 12 (keys 1 and 2), window 12 focused last.
    private func oneWorkspace() -> WorkspaceState {
        var state = Fixtures.launchedState(
            apps: [terminal([Fixtures.window(11, terminalFrame), Fixtures.window(12, vimFrame)])])
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))
        expectInvariantsHold(state)
        return state
    }

    /// Workspace 1 parked with Terminal's window 11 and Mail's window 31
    /// (keys 1 and 2), and workspace 2 active with Terminal's window 12
    /// (key 3, focused last).
    private func twoWorkspaces() -> WorkspaceState {
        var state = Fixtures.launchedState(
            apps: [terminal([Fixtures.window(11, terminalFrame)]), mail([Fixtures.window(31, mailFrame)])])
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        _ = state.handle(.newWorkspace)
        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([Fixtures.window(11, parked(terminalFrame)), Fixtures.window(12, vimFrame)]),
                    mail([Fixtures.window(31, parked(mailFrame))]),
                ])))
        _ = state.handle(.setBuildMode(false))
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))
        expectInvariantsHold(state)
        return state
    }

    @Test func `focusWindow on a shown window returns one focus effect and changes no state`() {
        var state = oneWorkspace()
        let before = state

        let effects = state.handle(.focusWindow(key(1)))

        expectInvariantsHold(state)
        #expect(effects == [.focus(window: key(1), binding: terminal11)])
        #expect(state == before)
        #expect(state.focusedWindow == key(2))
    }

    enum Unfocusable: CaseIterable, Sendable {
        case parked, minimized, unknown
    }

    @Test(arguments: Unfocusable.allCases)
    func `focusWindow on a parked, left-alone or unknown window changes nothing and returns no effect`(
        _ situation: Unfocusable
    ) {
        var state: WorkspaceState
        let target: WindowKey
        switch situation {
        case .parked:
            state = twoWorkspaces()
            target = key(1)
        case .minimized:
            state = oneWorkspace()
            _ = state.handle(
                .observed(
                    Fixtures.observation(apps: [
                        terminal([
                            Fixtures.window(11, terminalFrame, isMinimized: true), Fixtures.window(12, vimFrame),
                        ])
                    ])))
            #expect(state.windows[key(1)]?.isLeftAlone == true)
            target = key(1)
        case .unknown:
            state = oneWorkspace()
            target = key(99)
        }
        expectInvariantsHold(state)
        let before = state

        let effects = state.handle(.focusWindow(target))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state == before)
    }

    @Test func `focusWindow during show all focuses a window of a hidden workspace`() {
        var state = twoWorkspaces()
        _ = state.handle(.showAll)
        expectInvariantsHold(state)
        let before = state

        let effects = state.handle(.focusWindow(key(1)))

        expectInvariantsHold(state)
        #expect(effects == [.focus(window: key(1), binding: terminal11)])
        #expect(state == before)
    }

    @Test func `focusWindow while building focuses the window and keeps build mode`() {
        var state = oneWorkspace()
        _ = state.handle(.setBuildMode(true))
        expectInvariantsHold(state)
        #expect(state.desk.view == .building)
        let before = state

        let effects = state.handle(.focusWindow(key(1)))

        expectInvariantsHold(state)
        #expect(effects == [.focus(window: key(1), binding: terminal11)])
        #expect(state.desk.view == .building)
        #expect(state.desk.buildDisplay == before.desk.buildDisplay)
        #expect(state == before)
    }

    @Test
    func
        `focusWindow on fixture A focuses the AW2724HF's window, and the activation that follows moves the focused display there`()
    {
        var state = TwoDisplayDesk.launched()
        TwoDisplayDesk.focus(TwoDisplayDesk.macBook.id, in: &state)
        expectInvariantsHold(state)
        #expect(state.focusedDisplay == Fixtures.macBookID)
        let before = state

        let effects = state.handle(.focusWindow(key(2)))

        expectInvariantsHold(state)
        #expect(effects == [.focus(window: key(2), binding: TwoDisplayDesk.notes21)])
        #expect(state == before)
        #expect(state.focusedDisplay == Fixtures.macBookID)

        let activated = state.handle(.activated(pid: 502, focusedWindow: 21))

        expectInvariantsHold(state)
        #expect(activated == [])
        #expect(state.focusedDisplay == Fixtures.externalID)
        #expect(state.focusedWindow == key(2))
        #expect(state.workspaces.first { $0.id == WorkspaceID(rawValue: 2) }?.lastFocused == MemberID(rawValue: 2))
        #expect(state.focusHistory.first == MemberID(rawValue: 2))
    }
}
