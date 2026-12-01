import CoreGraphics
import KokoCore
import Testing

/// The empty workspace shown on the AW2724HF: switching to it moves the
/// focus there and activates koko, as it shows no window, and moves the
/// pointer to the centre of that display's visible frame; sending to it
/// moves the window there, it can be deleted while a spare workspace is
/// left, and the main display's own actions leave its desk entries alone.
struct OtherDisplayWorkspaceTests {
    private let macBook = Fixtures.macBookID
    private let external = Fixtures.externalID
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)
    private let workspace3 = WorkspaceID(rawValue: 3)
    /// The pointer move onto the AW2724HF, which shows no window.
    private var pointerMove: Effect {
        let external = Fixtures.arrangementA[1]
        return .movePointer(to: external.visibleFrame.center, display: external.frame)
    }

    /// Arrangement A: Workspace 1 on the MacBook with Terminal's window 11
    /// (key and member 1), the front window; Workspace 2, empty, on the
    /// AW2724HF; with `withHidden`, an empty, hidden Workspace 3 and
    /// `previous[MacBook]` Workspace 3.
    private func desk(withHidden: Bool = true) -> WorkspaceState {
        let window = Fixtures.window(11, Frame(x: 40, y: 60, width: 800, height: 500))
        let terminal = Fixtures.app(pid: 501, windows: [window])
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA, apps: [terminal])
        if withHidden {
            _ = state.handle(.newWorkspace)
            _ = state.handle(.rename(workspace3, to: "Mail"))
            _ = state.handle(.switchTo(workspace1))
        }
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        return state
    }

    // MARK: Switch

    @Test(arguments: ["number", "previous", "menu row"])
    func
        `switching to the empty workspace shown on the AW2724HF only activates koko and moves the focus and the pointer there`(
            how: String
        )
    {
        var state = desk()
        state.desk.previous[macBook] = workspace2
        let before = state

        let event: Event =
            switch how {
            case "number": .switchToNumber(2, display: nil)
            case "previous": .switchToPrevious
            default: .switchTo(workspace2)
            }

        let effects = state.handle(event)

        expectInvariantsHold(state)
        #expect(effects == [.activateKoko, pointerMove])
        var expected = before
        expected.focusedDisplay = external
        #expect(state == expected)
    }

    @Test(arguments: ["show all", "build mode", "name prompt"])
    func
        `switching to the workspace shown on the AW2724HF ends the main display's mode as a switch to its own workspace does, then moves the focus and the pointer there`(
            mode: String
        ) throws
    {
        var state = desk()
        switch mode {
        case "show all": _ = state.handle(.showAll)
        case "build mode": _ = state.handle(.setBuildMode(true))
        default: _ = state.handle(.newWorkspace)
        }
        let own = try #require(state.desk.shown[macBook])
        var expected = state
        let ownEffects = expected.handle(.switchTo(own))
        expected.focusedDisplay = external

        let effects = state.handle(.switchToNumber(2, display: nil))

        expectInvariantsHold(state)
        let hud: [Effect] = mode == "show all" ? [.announce("Show all ended")] : []
        #expect(effects == ownEffects.dropLast(hud.count) + [.activateKoko, pointerMove] + hud)
        #expect(state == expected)
        #expect(state.desk.view == .normal)
        #expect(state.namePrompt == nil)
        #expect(state.desk.shown[external] == workspace2)
        if mode == "name prompt" { #expect(state.workspaces.map(\.id).contains(own)) }
    }

    // MARK: Send

    /// `SendTests` holds the per-display send rules; this pins that the
    /// empty workspace on the AW2724HF takes a window too.
    @Test func `sending the front window to the empty workspace shown on the AW2724HF moves it there`() {
        var state = desk()
        let before = state
        let key = WindowKey(rawValue: 1)

        let effects = state.handle(.sendFrontWindow(toNumber: 2))

        expectInvariantsHold(state)
        #expect(effects.count == 3)
        guard case .restore(key, _, _)? = effects.first else {
            Issue.record("the send does not start with window 1's restore: \(effects)")
            return
        }
        #expect(
            Array(effects.dropFirst()) == [.announce("com.apple.Terminal moved to \(external.key)"), .activateKoko])
        #expect(state.workspaces.first { $0.id == workspace2 }?.members.values.map(\.window) == [key])
        #expect(state.windows[key]?.display == external)
        #expect(state.desk == before.desk)
        #expect(state.focusedDisplay == macBook)
    }

    // MARK: Delete

    /// The status menu's section for the target display's workspace.
    private func section(of state: WorkspaceState) throws -> StatusMenuModel.FocusedWorkspace {
        try #require(
            StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false).items.lazy.compactMap { item in
                if case .focusedWorkspace(let section) = item { section } else { nil }
            }.first)
    }

    @Test func `delete is refused while there are no more workspaces than connected displays`() throws {
        var state = desk(withHidden: false)
        let before = state

        #expect(state.workspaces.count == state.displays.count)
        #expect(state.deleteDestination(of: workspace1, on: macBook) == nil)
        #expect(state.handle(.delete(workspace1, display: nil)) == [])
        #expect(state == before)
        #expect(try section(of: state).canDelete == false)
        _ = state.handle(.setBuildMode(true))
        #expect(try #require(BuildModePanelModel(state)).canDelete == false)
    }

    /// `DeleteTests` holds the per-display delete rules.
    @Test func `with a spare workspace, the workspace shown on the AW2724HF can be deleted, as the others can`() throws
    {
        var state = desk()

        #expect(state.deleteDestination(of: workspace2, on: macBook) == workspace3)
        _ = state.handle(.pointer(.down(location: CGPoint(x: 1500, y: -100), window: nil)))
        #expect(state.targetWorkspace?.id == workspace2)
        #expect(try section(of: state).canDelete)
        _ = state.handle(.setBuildMode(true))
        #expect(try #require(BuildModePanelModel(state)).canDelete)
    }

    @Test func `deleting the main display's workspace never switches to the one shown on the AW2724HF`() {
        var state = desk()
        state.desk.previous[macBook] = workspace2

        _ = state.handle(.delete(workspace1, display: nil))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace3, external: workspace2])
    }

    @Test(arguments: [false, true])
    func `deleting a workspace clears every previous and returning entry that names it`(isShownOnMain: Bool) {
        var state = desk()
        if isShownOnMain { _ = state.handle(.switchTo(workspace3)) }
        let gone = Fixtures.sideDisplay.id
        state.desk.previous[external] = workspace3
        state.desk.returning[gone] = workspace3
        expectInvariantsHold(state)

        _ = state.handle(.delete(workspace3, display: nil))

        expectInvariantsHold(state)
        #expect(!state.workspaces.map(\.id).contains(workspace3))
        #expect(!state.desk.previous.values.contains(workspace3))
        #expect(state.desk.returning == [:])
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
    }

    // MARK: The main display's own actions

    /// The AW2724HF's `shown`, `previous` and `returning` entries.
    private func externalEntries(_ state: WorkspaceState) -> [WorkspaceID?] {
        [state.desk.shown[external], state.desk.previous[external], state.desk.returning[external]]
    }

    @Test(arguments: [false, true])
    func `new workspace, its cancel or name, show all, build mode and rename leave the AW2724HF's entries alone`(
        isUnplugged: Bool
    ) throws {
        var state = desk()
        if isUnplugged {
            _ = state.handle(.observed(Fixtures.observation(displays: [Fixtures.arrangementA[0]], apps: [])))
            #expect(state.desk.returning == [external: workspace2])
        } else {
            state.desk.previous[external] = workspace3
        }
        expectInvariantsHold(state)
        let entries = externalEntries(state)
        let steps: [Event] = [
            .newWorkspace, .cancelNewWorkspace, .newWorkspace, .rename(WorkspaceID(rawValue: 5), to: "Notes"),
            .setBuildMode(false), .showAll, .switchTo(workspace1), .setBuildMode(true), .setBuildMode(false),
            .rename(workspace1, to: "Code"),
        ]

        for step in steps {
            _ = state.handle(step)
            expectInvariantsHold(state)
            #expect(externalEntries(state) == entries, "after \(step)")
        }
        #expect(state.workspaces.contains { $0.name == "Notes" })
    }

    /// No display change gives the AW2724HF the MacBook's previous
    /// workspace any more (a lid close and open gives each display its own
    /// back), so the test puts the desk in that state.
    @Test func `with the MacBook's previous workspace on the AW2724HF, cancel shows the lowest-numbered hidden one`()
        throws
    {
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA)
        let notesFrame = Frame(x: 200, y: 150, width: 600, height: 400)
        _ = state.handle(.newWorkspace)
        #expect(state.desk.shown == [macBook: workspace3, external: workspace2])
        #expect(state.desk.previous == [macBook: workspace1])

        state.desk.shown[external] = workspace1
        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace3, external: workspace1])
        #expect(state.desk.previous[macBook] == workspace1)
        _ = state.handle(
            .observed(
                Fixtures.observation(
                    displays: Fixtures.arrangementA,
                    apps: [
                        Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, notesFrame)])
                    ])))
        let notes = try #require(state.windows.keys.first)
        #expect(state.workspaces.first { $0.id == workspace3 }?.members.values.map(\.window) == [notes])

        _ = state.handle(.cancelNewWorkspace)

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace2, external: workspace1])
        #expect(!state.workspaces.map(\.id).contains(workspace3))
        #expect(state.workspaces.first { $0.id == workspace2 }?.members.values.map(\.window) == [notes])
        #expect(state.namePrompt == nil)
    }
}
