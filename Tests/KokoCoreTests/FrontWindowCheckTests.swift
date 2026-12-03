import KokoCore
import Testing

/// The front-window query (`WorkspaceState.frontWindowCheck(on:)`) and the
/// send and zone hotkeys' (`frontWindowRefusal(of:)`): why ⌃⌥⌘⇧N or
/// ⌃⌥⌘F-n found no window to act on. The rules take their guards from them,
/// so the Engine's `did nothing` line names the reason the core decided by.
/// The states edited by hand below break invariants on purpose: each nil
/// case of the query is one no event reaches on a sound desk.
struct FrontWindowCheckTests {
    private let macBook = Fixtures.macBookID
    private let gone = DisplayID(uuid: "0F0F0F0F-0000-0000-0000-000000000000", index: 0)
    private let terminal = WindowKey(rawValue: 1)

    /// `TwoDisplayDesk.launched()` with Terminal's window 11 (key 1) focused:
    /// the front window of Workspace 1 on the MacBook, the target display.
    private func desk() -> WorkspaceState {
        var state = TwoDisplayDesk.launched()
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        expectInvariantsHold(state)
        #expect(state.targetDisplay == macBook)
        return state
    }

    /// `desk()` during show all.
    private func showingAll() -> WorkspaceState {
        var state = desk()
        _ = state.handle(.showAll)
        expectInvariantsHold(state)
        #expect(state.desk.view == .showingAll)
        #expect(state.focusedWindow == terminal)
        return state
    }

    /// A launch whose one display is not the main one: no main display and no target display.
    private func noMainDisplay() -> WorkspaceState {
        Fixtures.launchedState(displays: [Fixtures.sideDisplay])
    }

    private func edited(_ state: WorkspaceState, _ edit: (inout WorkspaceState) -> Void) -> WorkspaceState {
        var state = state
        edit(&state)
        return state
    }

    private func refusal(on display: DisplayID, in state: WorkspaceState) -> FrontWindowRefusal? {
        guard case .failure(let refusal) = state.frontWindowCheck(on: display) else { return nil }
        return refusal
    }

    // MARK: The query's nil cases

    @Test func `the front window is the shown workspace's most recently focused member`() throws {
        #expect(try desk().frontWindowCheck(on: macBook).get().window.key == terminal)
    }

    @Test func `a display that shows nothing has no front window`() {
        #expect(refusal(on: gone, in: desk()) == .displayShowsNothing)
    }

    @Test func `a workspace with no focused member has no front window`() {
        let state = TwoDisplayDesk.launched()
        #expect(state.shownWorkspace(on: macBook)?.lastFocused == nil)
        #expect(refusal(on: macBook, in: state) == .noFocusedMember)
    }

    @Test func `a focused member the workspace no longer has is no front window`() {
        let state = edited(desk()) { $0.workspaces[0].lastFocused = MemberID(rawValue: 99) }
        #expect(refusal(on: macBook, in: state) == .memberGone)
    }

    @Test func `a focused member whose window is not tracked is no front window`() {
        let state = edited(desk()) { $0.windows[terminal] = nil }
        #expect(refusal(on: macBook, in: state) == .windowGone)
    }

    @Test func `a focused member whose window is left alone is no front window`() {
        let state = edited(desk()) { $0.windows[terminal]?.isLeftAlone = true }
        #expect(refusal(on: macBook, in: state) == .leftAlone)
    }

    @Test func `a focused member whose window is parked is no front window`() {
        let state = edited(desk()) {
            $0.windows[terminal]?.visibility = .parked(lastShown: TwoDisplayDesk.terminalFrame)
        }
        #expect(refusal(on: macBook, in: state) == .notShown)
    }

    // MARK: The hotkeys' reasons

    private var cases: [(name: String, state: WorkspaceState, event: Event, refusal: FrontWindowRefusal?)] {
        let parked = edited(desk()) {
            $0.windows[terminal]?.visibility = .parked(lastShown: TwoDisplayDesk.terminalFrame)
        }
        return [
            ("send before the launch", WorkspaceState(), .sendFrontWindow(toNumber: 2), .notLaunched),
            ("zone before the launch", WorkspaceState(), .putFrontWindowInZone(1), .notLaunched),
            ("send with no main display", noMainDisplay(), .sendFrontWindow(toNumber: 1), .noMainDisplay),
            ("zone with no target display", noMainDisplay(), .putFrontWindowInZone(1), .noTargetDisplay),
            ("zone during show all", showingAll(), .putFrontWindowInZone(1), .showingAll),
            ("send to its own workspace", desk(), .sendFrontWindow(toNumber: 1), .sameWorkspace),
            ("send with no focused member", TwoDisplayDesk.launched(), .sendFrontWindow(toNumber: 2), .noFocusedMember),
            ("zone with no focused member", TwoDisplayDesk.launched(), .putFrontWindowInZone(1), .noFocusedMember),
            ("send of a parked front window", parked, .sendFrontWindow(toNumber: 2), .notShown),
            ("zone of a parked front window", parked, .putFrontWindowInZone(1), .notShown),
            ("send during show all to its own workspace", showingAll(), .sendFrontWindow(toNumber: 1), .sameWorkspace),
            (
                "send during show all of a left-alone window",
                edited(showingAll()) { $0.windows[terminal]?.isLeftAlone = true }, .sendFrontWindow(toNumber: 2),
                .leftAlone
            ),
            (
                "send during show all of a window in no workspace",
                edited(showingAll()) { $0.workspaces[0].members = [:] }, .sendFrontWindow(toNumber: 2), .noWorkspace
            ),
            (
                "send during show all of a parked window",
                edited(showingAll()) {
                    $0.windows[terminal]?.visibility = .parked(lastShown: TwoDisplayDesk.terminalFrame)
                },
                .sendFrontWindow(toNumber: 2), .notShown
            ),
            ("a send that moves the window", desk(), .sendFrontWindow(toNumber: 2), nil),
            ("a send during show all that moves the window", showingAll(), .sendFrontWindow(toNumber: 2), nil),
            ("a zone that snaps the window", desk(), .putFrontWindowInZone(1), nil),
            ("a send to no workspace announces", desk(), .sendFrontWindow(toNumber: 9), nil),
            ("a zone past the layout announces", desk(), .putFrontWindowInZone(9), nil),
            ("another event", desk(), .cycleZone, nil),
            ("a switch", desk(), .switchToPrevious, nil),
        ]
    }

    @Test func `a send or zone hotkey that stops gives the guard's reason, and one that acts or announces none`() {
        for (name, state, event, expected) in cases {
            #expect(state.frontWindowRefusal(of: event) == expected, "\(name)")
        }
    }

    @Test func `each send and zone rule returns no effects exactly when the query gives a reason`() {
        for (name, before, event, _) in cases {
            switch event {
            case .sendFrontWindow, .putFrontWindowInZone: break
            default: continue
            }
            var after = before
            let effects = after.handle(event)
            #expect((before.frontWindowRefusal(of: event) != nil) == effects.isEmpty, "\(name): \(effects)")
        }
    }
}
