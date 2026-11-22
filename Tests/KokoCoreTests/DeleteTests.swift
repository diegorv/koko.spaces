import CoreGraphics
import KokoCore
import Testing

struct DeleteTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let notesFrame = Frame(x: 100, y: 100, width: 600, height: 400)
    private let safariFrame = Frame(x: 300, y: 200, width: 700, height: 500)
    /// One point inside the bottom-right corner of the main display's visible frame.
    private let parkPoint = CGPoint(x: 1511, y: 981)
    private let main = Fixtures.mainDisplay.id
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)
    private let workspace3 = WorkspaceID(rawValue: 3)

    private let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private let notes21 = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }

    private var terminal: ObservedApp {
        Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: [Fixtures.window(11, terminalFrame)])
    }

    private var notes: ObservedApp {
        Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, notesFrame)])
    }

    private var safari: ObservedApp {
        Fixtures.app(pid: 503, bundleID: "com.apple.Safari", windows: [Fixtures.window(31, safariFrame)])
    }

    /// Workspace 1 with Terminal's window 11 (key 1), workspace 2 "Notes"
    /// with Notes' window 21 (key 2) and workspace 3 "Web" with Safari's
    /// window 31 (key 3), each focused in its workspace. Workspace 3 is
    /// active in the normal view, workspace 2 is `previous`, and windows 11
    /// and 21 are parked from where they opened.
    private func threeWorkspaces() -> WorkspaceState {
        var state = Fixtures.launchedState(apps: [terminal])
        let steps: [Event] = [
            .activated(pid: 501, focusedWindow: 11),
            .newWorkspace, .rename(workspace2, to: "Notes"),
            .observed(Fixtures.observation(apps: [terminal, notes])), .activated(pid: 502, focusedWindow: 21),
            .newWorkspace, .rename(workspace3, to: "Web"),
            .observed(Fixtures.observation(apps: [terminal, notes, safari])), .activated(pid: 503, focusedWindow: 31),
            .setBuildMode(false),
        ]
        for step in steps {
            _ = state.handle(step)
            expectInvariantsHold(state)
        }
        return state
    }

    private func workspace(_ id: WorkspaceID, in state: WorkspaceState) throws -> Workspace {
        try #require(state.workspaces.first { $0.id == id })
    }

    @Test
    func
        `deleting another workspace makes its members members of the active one, freely placed at their last shown frames, and restores them`()
        throws
    {
        var state = threeWorkspaces()
        // A zone placement in the deleted workspace does not travel: the last shown frame does.
        let zone = try #require(
            workspace(workspace1, in: state).arrangements[state.currentConfiguration]?.zoneLayouts[main]?.zones.first
        )
        state.workspaces[0].arrangements[state.currentConfiguration]?.placements[MemberID(rawValue: 1)] = .zone(
            id: zone.id, display: main)
        expectInvariantsHold(state)

        let effects = state.handle(.delete(workspace1))

        expectInvariantsHold(state)
        #expect(effects == [.restore(window: key(1), binding: terminal11, frame: terminalFrame)])
        #expect(state.workspaces.map(\.id) == [workspace2, workspace3])
        #expect(
            state.desk
                == Desk(
                    shown: [Fixtures.mainDisplay.id: workspace3], previous: [Fixtures.mainDisplay.id: workspace2],
                    view: .normal))
        let web = try workspace(workspace3, in: state)
        #expect(web.members[MemberID(rawValue: 1)]?.window == key(1))
        #expect(
            web.arrangements[state.currentConfiguration]?.placements[MemberID(rawValue: 1)]
                == .free(frame: terminalFrame, display: main))
        #expect(state.windows[key(1)]?.visibility == .shown(frame: terminalFrame))
    }

    @Test func `deleting the active workspace switches to previous first and takes its windows along`() throws {
        var state = threeWorkspaces()

        let effects = state.handle(.delete(workspace3))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .restore(window: key(2), binding: notes21, frame: notesFrame),
                .focus(window: key(2), binding: notes21),
            ])
        #expect(state.workspaces.map(\.id) == [workspace1, workspace2])
        #expect(state.desk == Desk(shown: [Fixtures.mainDisplay.id: workspace2], view: .normal))
        let notesWorkspace = try workspace(workspace2, in: state)
        #expect(
            notesWorkspace.arrangements[state.currentConfiguration]?.placements[MemberID(rawValue: 3)]
                == .free(frame: safariFrame, display: main))
        #expect(state.windows[key(3)]?.visibility == .shown(frame: safariFrame))
        #expect(state.windows[key(1)]?.visibility == .parked(lastShown: terminalFrame))
    }

    @Test
    func `deleting previous clears it, and then deleting the active workspace switches to the lowest-numbered one`()
        throws
    {
        var state = threeWorkspaces()

        _ = state.handle(.delete(workspace2))

        expectInvariantsHold(state)
        #expect(state.desk == Desk(shown: [Fixtures.mainDisplay.id: workspace3], view: .normal))

        let effects = state.handle(.delete(workspace3))

        expectInvariantsHold(state)
        #expect(state.workspaces.map(\.id) == [workspace1])
        #expect(state.desk == Desk(shown: [Fixtures.mainDisplay.id: workspace1], view: .normal))
        #expect(try workspace(workspace1, in: state).members.count == 3)
        #expect(
            effects == [
                .restore(window: key(1), binding: terminal11, frame: terminalFrame),
                .focus(window: key(1), binding: terminal11),
            ])
    }

    @Test func `deleting the only workspace is refused, and so is deleting one that does not exist`() {
        var only = Fixtures.launchedState(apps: [terminal])
        let before = only
        var three = threeWorkspaces()
        let threeBefore = three

        #expect(only.handle(.delete(workspace1)) == [])
        #expect(three.handle(.delete(WorkspaceID(rawValue: 9))) == [])

        expectInvariantsHold(only)
        expectInvariantsHold(three)
        #expect(only == before)
        #expect(three == threeBefore)
    }

    @Test func `deleting the workspace being built leaves build mode and closes the name prompt`() {
        var state = threeWorkspaces()
        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)
        #expect(state.namePrompt == WorkspaceID(rawValue: 4))

        _ = state.handle(.delete(WorkspaceID(rawValue: 4)))

        expectInvariantsHold(state)
        #expect(state.desk == Desk(shown: [Fixtures.mainDisplay.id: workspace3], view: .normal))
        #expect(state.namePrompt == nil)
        #expect(state.workspaces.map(\.id) == [workspace1, workspace2, workspace3])
    }

    @Test func `deleting previous while the name prompt is open is refused, so Cancel still returns to it`() {
        var state = threeWorkspaces()
        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)
        let prompting = state

        #expect(state.deleteDestination(of: workspace3) == nil)
        #expect(state.handle(.delete(workspace3)) == [])
        #expect(state == prompting)

        _ = state.handle(.cancelNewWorkspace)

        expectInvariantsHold(state)
        #expect(state.namePrompt == nil)
        #expect(state.desk == Desk(shown: [Fixtures.mainDisplay.id: workspace3], view: .normal))
    }

    @Test func `deleting another workspace during show all keeps show all and moves nothing`() throws {
        var state = threeWorkspaces()
        _ = state.handle(.showAll)
        expectInvariantsHold(state)

        let effects = state.handle(.delete(workspace1))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.desk.view == .showingAll)
        #expect(try workspace(workspace3, in: state).members.count == 2)
    }

    @Test func `the windows of a deleted workspace go to the workspace its delete would switch to`() {
        let state = threeWorkspaces()

        #expect(state.deleteDestination(of: workspace1) == workspace3)
        #expect(state.deleteDestination(of: workspace3) == workspace2)
        #expect(Fixtures.launchedState().deleteDestination(of: workspace1) == nil)
    }
}
