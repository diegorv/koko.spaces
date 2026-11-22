import CoreGraphics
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

        let effects = state.handle(.delete(model.workspace, display: nil))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .restore(
                    window: terminalKey, binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 11),
                    frame: terminalFrame)
            ])
        #expect(state.workspaces.map(\.id) == [workspace2, workspace3])
        #expect(state.desk.shown[main] == workspace3)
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

        _ = state.handle(.delete(workspace1, display: nil))

        expectInvariantsHold(state)
        #expect(!model.isCurrent(in: state))
    }

    // MARK: Per display (ADR-0010)

    private let macBook = Fixtures.macBookID
    private let external = Fixtures.externalID
    private let notesKey = WindowKey(rawValue: 2)

    /// Arrangement A: Workspace 1 on the MacBook with Terminal's window 11
    /// (key 1), Workspace 2 on the AW2724HF, Workspace 3 "Mail", hidden,
    /// with Notes' window 21 (key 2), sent there from the AW2724HF, and
    /// Workspace 4 "Web", hidden and empty. Terminal has the focus, on the
    /// MacBook.
    private func twoDisplays() -> WorkspaceState {
        let terminal = Fixtures.app(
            pid: 501, bundleID: "com.apple.Terminal", windows: [Fixtures.window(11, terminalFrame)])
        let notes = Fixtures.app(
            pid: 502, bundleID: "com.apple.Notes",
            windows: [Fixtures.window(21, Frame(x: -142, y: -950, width: 960, height: 630))])
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA, apps: [terminal, notes])
        for (id, name) in [(workspace3, "Mail"), (WorkspaceID(rawValue: 4), "Web")] {
            _ = state.handle(.newWorkspace)
            _ = state.handle(.rename(id, to: name))
            _ = state.handle(.switchTo(workspace1))
        }
        _ = state.handle(.activated(pid: 502, focusedWindow: 21))
        _ = state.handle(.sendFrontWindow(toNumber: 3))
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        #expect(state.focusedDisplay == macBook)
        #expect(state.windows[notesKey]?.display == external)
        return state
    }

    @Test(arguments: [true, false])
    func `a switch on either display while the alert is open makes Delete do nothing`(onTheExternal: Bool) throws {
        var state = twoDisplays()
        let model = try #require(DeleteConfirmationModel(state, deleting: workspace3))
        #expect(model.destination == workspace1)

        _ = state.handle(.switchToNumber(4, display: onTheExternal ? external : macBook))

        expectInvariantsHold(state)
        #expect(!model.isCurrent(in: state))
    }

    @Test func `deleting the workspace shown on the AW2724HF says its windows stay on screen`() throws {
        let model = try #require(DeleteConfirmationModel(twoDisplays(), deleting: workspace2))

        #expect(model.destination == workspace3)
        #expect(model.display == macBook)
        #expect(model.detail == "Its windows stay on screen and move to “Mail”.")
    }

    @Test
    func
        `a click on the AW2724HF before Delete, with the alert opened from the MacBook, keeps Delete current and restores on the MacBook`()
        throws
    {
        var state = twoDisplays()
        let model = try #require(DeleteConfirmationModel(state, deleting: workspace3))
        #expect(model.detail == "Its windows come back on screen and move to “Workspace 1”.")

        _ = state.handle(.pointer(.down(location: CGPoint(x: 1500, y: -100), window: nil)))
        #expect(state.focusedDisplay == external)
        #expect(model.isCurrent(in: state))
        let effects = state.handle(.delete(model.workspace, display: model.display))

        expectInvariantsHold(state)
        #expect(effects.count == 1)
        guard case .restore(notesKey, _, let frame)? = effects.first else {
            Issue.record("the delete does not restore Notes' window: \(effects)")
            return
        }
        #expect(Fixtures.arrangementA[0].visibleFrame.rect.contains(frame.rect))
        #expect(state.windows[notesKey]?.display == macBook)
        #expect(
            state.workspaces.first { $0.id == workspace1 }?.members.values.contains { $0.window == notesKey } == true)
    }
}
