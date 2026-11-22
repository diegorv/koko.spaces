import KokoCore
import Testing

struct DeleteConfirmationModelTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let main = Fixtures.mainDisplay.id
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)
    private let workspace3 = WorkspaceID(rawValue: 3)
    private let terminalKey = WindowKey(rawValue: 1)

    /// Workspace 1 with Terminal's window 11 (key 1), parked; workspace 2
    /// "Mail" and workspace 3 "Web", empty. Workspace 3 is active in the
    /// normal view and workspace 2 is `previous`.
    private func threeWorkspaces() -> WorkspaceState {
        let terminal = Fixtures.app(
            pid: 501, bundleID: "com.apple.Terminal", windows: [Fixtures.window(11, terminalFrame)])
        var state = Fixtures.launchedState(apps: [terminal])
        let steps: [Event] = [
            .activated(pid: 501, focusedWindow: 11),
            .newWorkspace, .rename(workspace2, to: "Mail"), .setBuildMode(false),
            .newWorkspace, .rename(workspace3, to: "Web"), .setBuildMode(false),
        ]
        for step in steps {
            _ = state.handle(step)
            expectInvariantsHold(state)
        }
        return state
    }

    @Test func `deleting another workspace names it and says its windows come back in the active one`() throws {
        let model = try #require(DeleteConfirmationModel(threeWorkspaces(), deleting: workspace1))

        #expect(model.workspace == workspace1)
        #expect(model.destination == workspace3)
        #expect(model.message == "Delete “Workspace 1”?")
        #expect(model.detail == "Its windows come back on screen and move to “Web”.")
    }

    @Test func `deleting the active workspace names it and says its windows stay on screen in previous`() throws {
        let model = try #require(DeleteConfirmationModel(threeWorkspaces(), deleting: workspace3))

        #expect(model.destination == workspace2)
        #expect(model.message == "Delete “Web”?")
        #expect(model.detail == "Its windows stay on screen and move to “Mail”.")
    }

    @Test func `during show all deleting another workspace says its windows stay on screen`() throws {
        var state = threeWorkspaces()
        _ = state.handle(.showAll)
        expectInvariantsHold(state)

        let model = try #require(DeleteConfirmationModel(state, deleting: workspace1))

        #expect(model.detail == "Its windows stay on screen and move to “Web”.")
    }

    @Test func `nothing is asked with one workspace left or for a workspace that does not exist`() {
        #expect(DeleteConfirmationModel(Fixtures.launchedState(), deleting: workspace1) == nil)
        #expect(DeleteConfirmationModel(threeWorkspaces(), deleting: WorkspaceID(rawValue: 9)) == nil)
    }

    @Test
    func `confirming the delete of another workspace brings its window on screen as a free member of the active one`()
        throws
    {
        var state = threeWorkspaces()
        #expect(state.windows[terminalKey]?.visibility == .parked(lastShown: terminalFrame))
        let model = try #require(DeleteConfirmationModel(state, deleting: workspace1))
        #expect(model.isCurrent(in: state))

        let effects = state.handle(.delete(model.workspace))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .restore(
                    window: terminalKey, binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 11),
                    frame: terminalFrame)
            ])
        #expect(state.workspaces.map(\.id) == [workspace2, workspace3])
        #expect(state.shownOnMainDisplay == workspace3)
        let web = try #require(state.workspaces.first { $0.id == workspace3 })
        #expect(web.members[MemberID(rawValue: 1)]?.window == terminalKey)
        #expect(
            web.arrangements[state.currentConfiguration]?.placements[MemberID(rawValue: 1)]
                == .free(frame: terminalFrame, display: main))
        #expect(state.windows[terminalKey]?.visibility == .shown(frame: terminalFrame))
    }

    @Test(arguments: [1, 3])
    func `a switch while the alert is open makes Delete do nothing`(deleting: Int) throws {
        var state = threeWorkspaces()
        let model = try #require(DeleteConfirmationModel(state, deleting: WorkspaceID(rawValue: deleting)))

        _ = state.handle(.switchTo(workspace2))

        expectInvariantsHold(state)
        #expect(!model.isCurrent(in: state))
    }

    @Test func `Delete does nothing once the workspace is gone`() throws {
        var state = threeWorkspaces()
        let model = try #require(DeleteConfirmationModel(state, deleting: workspace1))

        _ = state.handle(.delete(workspace1))

        expectInvariantsHold(state)
        #expect(!model.isCurrent(in: state))
    }
}
