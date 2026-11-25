import CoreGraphics
import KokoCore
import Testing

struct ShowAllTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let notesFrame = Frame(x: 100, y: 100, width: 600, height: 400)
    private let safariFrame = Frame(x: 300, y: 200, width: 700, height: 500)
    /// One point inside the bottom-right corner of the main display's visible frame.
    private let parkPoint = CGPoint(x: 1511, y: 981)
    private let main = Fixtures.mainDisplay.id
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)

    private let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private let notes21 = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }

    private func terminal(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: windows)
    }

    private func notes(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: windows)
    }

    /// Terminal's window 11 and Notes' window 21 where they were last shown, and `alsoApps`.
    private func observation(notesMinimized: Bool = false, alsoApps: [ObservedApp] = []) -> Observation {
        Fixtures.observation(
            apps: [
                terminal([Fixtures.window(11, terminalFrame)]),
                notes([Fixtures.window(21, notesFrame, isMinimized: notesMinimized)]),
            ] + alsoApps)
    }

    private func observed(notesMinimized: Bool = false, alsoApps: [ObservedApp] = []) -> Event {
        .observed(observation(notesMinimized: notesMinimized, alsoApps: alsoApps))
    }

    /// Workspace 1 active with Terminal's window 11 (key 1, focused), and
    /// workspace 2 "Notes" with Notes' window 21 (key 2), parked from `notesFrame`.
    private func twoWorkspaces() -> WorkspaceState {
        var state = Fixtures.launchedState(apps: [terminal([Fixtures.window(11, terminalFrame)])])
        let steps: [Event] = [
            .activated(pid: 501, focusedWindow: 11), .newWorkspace, .rename(workspace2, to: "Notes"), observed(),
            .switchTo(workspace1),
        ]
        for step in steps {
            _ = state.handle(step)
            expectInvariantsHold(state)
        }
        return state
    }

    @Test
    func `show all restores every parked window to its last shown frame, keeps every membership and parks nothing`() {
        var state = twoWorkspaces()
        #expect(state.windows[key(2)]?.visibility == .parked(lastShown: notesFrame))
        let workspaces = state.workspaces

        let effects = state.handle(.showAll)

        expectInvariantsHold(state)
        #expect(effects == [.restore(window: key(2), binding: notes21, frame: notesFrame)])
        #expect(state.desk.view == .showingAll)
        #expect(state.desk.shown[main] == workspace1)
        #expect(state.workspaces == workspaces)
        #expect(state.windows[key(1)]?.visibility == .shown(frame: terminalFrame))
        #expect(state.windows[key(2)]?.visibility == .shown(frame: notesFrame))
    }

    @Test func `show all restores a parked window that is left alone too, and a second show all ends it`() {
        var state = twoWorkspaces()
        _ = state.handle(observed(notesMinimized: true))
        expectInvariantsHold(state)
        #expect(state.windows[key(2)]?.isLeftAlone == true)

        let effects = state.handle(.showAll)
        expectInvariantsHold(state)
        let again = state.handle(.showAll)

        expectInvariantsHold(state)
        #expect(effects == [.restore(window: key(2), binding: notes21, frame: notesFrame)])
        #expect(again == [.focus(window: key(1), binding: terminal11)])
        #expect(state.desk.view == .normal)
    }

    @Test
    func
        `show all again ends it, parks the other workspaces' windows and focuses the front window, not one it just parked`()
    {
        var state = twoWorkspaces()
        _ = state.handle(.showAll)
        _ = state.handle(.activated(pid: 502, focusedWindow: 21))
        expectInvariantsHold(state)
        let workspaces = state.workspaces.map(\.members)

        let effects = state.handle(.showAll)

        expectInvariantsHold(state)
        #expect(
            effects == [
                .park(window: key(2), binding: notes21, position: parkPoint),
                .focus(window: key(1), binding: terminal11),
            ])
        #expect(
            state.desk
                == Desk(shown: [main: workspace1], previous: [main: workspace2], view: .normal))
        #expect(state.workspaces.map(\.members) == workspaces)
        #expect(state.windows[key(2)]?.visibility == .parked(lastShown: notesFrame))
    }

    @Test func `a switch hotkey during show all ends it and says so in the HUD`() {
        var state = twoWorkspaces()
        _ = state.handle(.showAll)

        let effects = state.handle(.switchToNumber(2, display: nil))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .park(window: key(1), binding: terminal11, position: parkPoint),
                .focus(window: key(2), binding: notes21),
                .announce("Show all ended"),
            ])
        #expect(state.desk.view == .normal)
    }

    @Test func `new workspace during show all ends it and says so in the HUD`() {
        var state = twoWorkspaces()
        _ = state.handle(.showAll)

        let effects = state.handle(.newWorkspace)

        expectInvariantsHold(state)
        #expect(
            effects == [
                .park(window: key(1), binding: terminal11, position: parkPoint),
                .park(window: key(2), binding: notes21, position: parkPoint),
                .announce("Show all ended"),
            ])
        #expect(state.desk.view == .building)
    }

    @Test func `a switch after show all parks again according to the target`() {
        var toOther = twoWorkspaces()
        _ = toOther.handle(.showAll)
        expectInvariantsHold(toOther)
        var toActive = toOther

        let otherEffects = toOther.handle(.switchTo(workspace2))
        let activeEffects = toActive.handle(.switchTo(workspace1))

        expectInvariantsHold(toOther)
        expectInvariantsHold(toActive)
        #expect(
            otherEffects == [
                .park(window: key(1), binding: terminal11, position: parkPoint),
                .focus(window: key(2), binding: notes21),
                .announce("Show all ended"),
            ])
        #expect(
            toOther.desk
                == Desk(
                    shown: [Fixtures.mainDisplay.id: workspace2], previous: [Fixtures.mainDisplay.id: workspace1],
                    view: .normal))
        #expect(
            activeEffects == [
                .park(window: key(2), binding: notes21, position: parkPoint), .announce("Show all ended"),
            ])
        #expect(toActive.desk.view == .normal)
        #expect(toActive.desk.shown[main] == workspace1)
    }

    @Test func `entering build mode ends show all and parks the other workspaces' windows`() {
        var state = twoWorkspaces()
        _ = state.handle(.showAll)
        expectInvariantsHold(state)

        let effects = state.handle(.setBuildMode(true))

        expectInvariantsHold(state)
        #expect(
            effects == [.park(window: key(2), binding: notes21, position: parkPoint), .announce("Show all ended")])
        #expect(state.desk.view == .building)
    }

    @Test func `show all while building leaves build mode, closes the name prompt and keeps the new workspace`() {
        var state = twoWorkspaces()
        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)
        #expect(state.namePrompt == WorkspaceID(rawValue: 3))

        let effects = state.handle(.showAll)

        expectInvariantsHold(state)
        #expect(
            effects == [
                .restore(window: key(1), binding: terminal11, frame: terminalFrame),
                .restore(window: key(2), binding: notes21, frame: notesFrame),
            ])
        #expect(state.desk.view == .showingAll)
        #expect(state.namePrompt == nil)
        #expect(state.workspaces.map(\.id) == [workspace1, workspace2, WorkspaceID(rawValue: 3)])
    }

    @Test
    func
        `show all while building on the AW2724HF clears the build display, and build mode after it starts on the focused display`()
    {
        var state = TwoDisplayDesk.focusedOnTheExternal()
        _ = state.handle(.setBuildMode(true))
        #expect(state.desk.buildDisplay == Fixtures.externalID)

        _ = state.handle(.showAll)

        expectInvariantsHold(state)
        #expect(state.desk.view == .showingAll)
        #expect(state.desk.buildDisplay == nil)

        TwoDisplayDesk.focus(Fixtures.macBookID, in: &state)
        _ = state.handle(.setBuildMode(true))

        expectInvariantsHold(state)
        #expect(state.desk.view == .building)
        #expect(state.desk.buildDisplay == Fixtures.macBookID)
    }

    @Test func `during show all a mouse-down over a window of any workspace arms nothing`() {
        var state = twoWorkspaces()
        _ = state.handle(.showAll)
        expectInvariantsHold(state)
        var overOther = state

        let overActive = state.handle(
            .pointer(
                .down(location: CGPoint(x: 100, y: 70), window: Fixtures.listed(11, pid: 501, bounds: terminalFrame))))
        let overOtherEffects = overOther.handle(
            .pointer(
                .down(location: CGPoint(x: 200, y: 110), window: Fixtures.listed(21, pid: 502, bounds: notesFrame))))

        expectInvariantsHold(state)
        expectInvariantsHold(overOther)
        #expect(overActive == [])
        #expect(overOtherEffects == [])
        #expect(state.drag == .idle)
        #expect(overOther.drag == .idle)
    }

    @Test func `a window opened during show all joins the active workspace, which show all returns to`() throws {
        var state = twoWorkspaces()
        _ = state.handle(.showAll)
        expectInvariantsHold(state)
        let safari = Fixtures.app(pid: 503, bundleID: "com.apple.Safari", windows: [Fixtures.window(31, safariFrame)])

        let effects = state.handle(observed(alsoApps: [safari]))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.desk.view == .showingAll)
        let active = try #require(state.shownWorkspace(on: main))
        let member = try #require(active.members.values.first { $0.window == key(3) })
        #expect(active.id == workspace1)
        #expect(
            active.arrangements[state.currentConfiguration]?.placements[member.id]
                == .free(frame: safariFrame, display: main))

        let switchEffects = state.handle(.switchTo(workspace1))

        expectInvariantsHold(state)
        #expect(
            switchEffects == [
                .park(window: key(2), binding: notes21, position: parkPoint), .announce("Show all ended"),
            ])
        #expect(state.windows[key(3)]?.visibility == .shown(frame: safariFrame))
    }

    @Test func `sending the front window during show all moves its membership and parks it only when show all ends`()
        throws
    {
        var state = twoWorkspaces()
        _ = state.handle(.showAll)

        let effects = state.handle(.sendFrontWindow(toNumber: 2))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.desk.view == .showingAll)
        let target = try #require(state.workspaces.first { $0.id == workspace2 })
        let member = try #require(target.members.values.first { $0.window == key(1) })
        #expect(target.lastFocused == member.id)
        #expect(
            target.arrangements[state.currentConfiguration]?.placements[member.id]
                == .free(frame: terminalFrame, display: main))
        #expect(state.workspaces.first { $0.id == workspace1 }?.members.isEmpty == true)

        let switchEffects = state.handle(.switchTo(workspace1))

        expectInvariantsHold(state)
        #expect(
            switchEffects == [
                .park(window: key(1), binding: terminal11, position: parkPoint),
                .park(window: key(2), binding: notes21, position: parkPoint),
                .announce("Show all ended"),
            ])
    }

    @Test func `a window of another workspace back from being left alone during show all switches nothing`() {
        var state = twoWorkspaces()
        _ = state.handle(.showAll)
        expectInvariantsHold(state)
        _ = state.handle(observed(notesMinimized: true))
        expectInvariantsHold(state)

        let effects = state.handle(observed())

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.desk.view == .showingAll)
        #expect(state.desk.shown[main] == workspace1)
    }

    @Test func `a relaunch from show all resumes the active workspace in the normal view`() {
        var state = twoWorkspaces()
        _ = state.handle(.showAll)
        expectInvariantsHold(state)
        let persisted = state
        var relaunched = WorkspaceState()

        let effects = relaunched.handle(
            .launched(persisted: persisted, observation: observation(), bootSession: Fixtures.bootSession))

        expectInvariantsHold(relaunched)
        #expect(effects == [.park(window: key(2), binding: notes21, position: parkPoint)])
        #expect(relaunched.desk.view == .normal)
        #expect(relaunched.desk.shown[main] == workspace1)
    }

    @Test func `quitting during show all keeps every window on screen`() {
        var state = twoWorkspaces()
        _ = state.handle(.showAll)
        expectInvariantsHold(state)

        let effects = state.handle(.quit)

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.cleanShutdown)
    }
}
