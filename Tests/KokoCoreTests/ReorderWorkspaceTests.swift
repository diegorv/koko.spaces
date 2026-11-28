import KokoCore
import Testing

/// ⌃⌥⌘→ and ⌃⌥⌘← (`reorderWorkspace`): the workspace the focused display
/// shows takes the next number up or down, exchanging it with the workspace
/// that held it, or taking it when it is free; nothing moves.
struct ReorderWorkspaceTests {
    private let macBook = Fixtures.macBookID
    private let external = Fixtures.externalID
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)
    private let workspace3 = WorkspaceID(rawValue: 3)
    private let workspace4 = WorkspaceID(rawValue: 4)

    private let chrome = BundleID(rawValue: "com.google.Chrome")
    private let spotify = BundleID(rawValue: "com.spotify.client")
    private let terminal = BundleID(rawValue: "com.apple.Terminal")

    /// One display, `count` workspaces numbered 1 to `count` with default
    /// names, Terminal's window a member of workspace 1, and the workspace
    /// numbered `shown` on the display.
    private func desk(_ count: Int = 3, showing shown: Int = 2) -> WorkspaceState {
        let app = Fixtures.app(pid: 501, windows: [Fixtures.window(11, Frame(x: 40, y: 60, width: 600, height: 400))])
        var state = Fixtures.launchedState(apps: [app])
        for _ in 1..<count { _ = state.handle(.createWorkspace(name: nil, display: nil)) }
        _ = state.handle(.switchToNumber(shown, display: nil))
        return state
    }

    /// Each workspace's id and number, in `workspaces` order.
    private func order(_ state: WorkspaceState) -> [[Int?]] {
        state.workspaces.map { [$0.id.rawValue, $0.number] }
    }

    /// `state` with its workspaces' numbers, names and order and the core's
    /// rules and preferred displays taken from `other`: what a reorder may change.
    private func withNumbering(of other: WorkspaceState, _ state: WorkspaceState) -> WorkspaceState {
        var state = state
        state.workspaces = other.workspaces.map { renumbered in
            var workspace = state.workspaces.first { $0.id == renumbered.id } ?? renumbered
            workspace.number = renumbered.number
            workspace.name = renumbered.name
            return workspace
        }
        state.appRules = other.appRules
        state.displayProfiles = other.displayProfiles
        return state
    }

    @Test func `→ on 2 with 3 taken exchanges the two numbers, the default names follow, and nothing else changes`() {
        var state = desk()
        let before = state

        let effects = state.handle(.reorderWorkspace(.right))

        #expect(effects == [.announce("Workspace 2 is now 3 · Workspace 3 is now 2")])
        #expect(order(state) == [[1, 1], [3, 2], [2, 3]])
        #expect(state.workspaces.map(\.name) == ["Workspace 1", "Workspace 2", "Workspace 3"])
        #expect(state.desk == before.desk)
        #expect(withNumbering(of: state, before) == state)
        expectInvariantsHold(state)
    }

    @Test func `← on 3 with 2 taken exchanges them the other way`() {
        var state = desk(showing: 3)

        let effects = state.handle(.reorderWorkspace(.left))

        #expect(effects == [.announce("Workspace 3 is now 2 · Workspace 2 is now 3")])
        #expect(order(state) == [[1, 1], [3, 2], [2, 3]])
        #expect(state.desk.shown[Fixtures.mainDisplay.id] == workspace3)
        expectInvariantsHold(state)
    }

    @Test func `a name the owner gave is kept on either side of an exchange`() {
        var moved = desk()
        _ = moved.handle(.rename(workspace2, to: "Code"))
        var other = desk()
        _ = other.handle(.rename(workspace3, to: "Mail"))

        let movedEffects = moved.handle(.reorderWorkspace(.right))
        let otherEffects = other.handle(.reorderWorkspace(.right))

        #expect(movedEffects == [.announce("Code is now 3 · Workspace 3 is now 2")])
        #expect(moved.workspaces.map(\.name) == ["Workspace 1", "Workspace 2", "Code"])
        #expect(otherEffects == [.announce("Workspace 2 is now 3 · Mail is now 2")])
        #expect(other.workspaces.map(\.name) == ["Workspace 1", "Mail", "Workspace 3"])
        expectInvariantsHold(moved)
        expectInvariantsHold(other)
    }

    @Test func `→ into a gap takes the free number and no other workspace changes`() {
        var state = desk(4, showing: 2)
        _ = state.handle(.delete(workspace3, display: nil))
        #expect(state.workspaces.compactMap(\.number) == [1, 2, 4])
        let before = state

        let effects = state.handle(.reorderWorkspace(.right))

        #expect(effects == [.announce("Workspace 2 is now 3")])
        #expect(order(state) == [[1, 1], [2, 3], [4, 4]])
        #expect(state.workspaces.map(\.name) == ["Workspace 1", "Workspace 3", "Workspace 4"])
        #expect(withNumbering(of: state, before) == state)
        expectInvariantsHold(state)
    }

    @Test func `← into a gap takes the free number below, a name the owner gave kept`() {
        var state = desk(4, showing: 4)
        _ = state.handle(.delete(workspace3, display: nil))
        _ = state.handle(.rename(workspace4, to: "Music"))

        let effects = state.handle(.reorderWorkspace(.left))

        #expect(effects == [.announce("Music is now 3")])
        #expect(order(state) == [[1, 1], [2, 2], [4, 3]])
        #expect(state.workspaces.map(\.name) == ["Workspace 1", "Workspace 2", "Music"])
        expectInvariantsHold(state)
    }

    @Test func `→ on the highest number below 9 takes the next one`() {
        var state = desk(3, showing: 3)

        let effects = state.handle(.reorderWorkspace(.right))

        #expect(effects == [.announce("Workspace 3 is now 4")])
        #expect(order(state) == [[1, 1], [2, 2], [3, 4]])
        #expect(state.workspaces.map(\.name) == ["Workspace 1", "Workspace 2", "Workspace 4"])
        expectInvariantsHold(state)
    }

    @Test(arguments: [(9, ReorderDirection.right, "Already last"), (1, .left, "Already first")])
    func `→ on 9 and ← on 1 change nothing and say so`(number: Int, direction: ReorderDirection, message: String) {
        var state = desk(9, showing: number)
        let before = state

        let effects = state.handle(.reorderWorkspace(direction))

        #expect(effects == [.announce(message)])
        #expect(state == before)
    }

    @Test(arguments: [ReorderDirection.right, .left])
    func `an unnumbered workspace changes nothing and says it has no number`(direction: ReorderDirection) {
        var state = desk(9, showing: 1)
        _ = state.handle(.createWorkspace(name: "Scratch", display: nil))
        #expect(state.targetWorkspace?.number == nil)
        let before = state

        let effects = state.handle(.reorderWorkspace(direction))

        #expect(effects == [.announce("Scratch has no number")])
        #expect(state == before)
    }

    @Test func `the workspaces stay sorted by number with the unnumbered ones last`() {
        var state = desk(9, showing: 1)
        _ = state.handle(.createWorkspace(name: "Scratch", display: nil))
        _ = state.handle(.switchToNumber(9, display: nil))

        _ = state.handle(.reorderWorkspace(.left))

        #expect(state.workspaces.map(\.number) == [1, 2, 3, 4, 5, 6, 7, 8, 9, nil])
        #expect(state.workspaces.map(\.id.rawValue) == [1, 2, 3, 4, 5, 6, 7, 9, 8, 10])
        expectInvariantsHold(state)
    }

    @Test func `the core's rules and preferred displays follow both sides of an exchange`() {
        var state = desk()
        _ = state.handle(
            .appRulesChanged(
                rules: [
                    AppRule(app: chrome, workspace: 2), AppRule(app: spotify, workspace: 3),
                    AppRule(app: terminal, workspace: 1),
                ]))
        state.prefer([2: external, 3: macBook])

        _ = state.handle(.reorderWorkspace(.right))

        #expect(
            state.appRules == [
                AppRule(app: chrome, workspace: 3), AppRule(app: spotify, workspace: 2),
                AppRule(app: terminal, workspace: 1),
            ])
        // Neither display is connected, so the slots, named by `prefer` after their UUIDs, tell.
        #expect(state.preferredSlots == [3: external.uuid, 2: macBook.uuid])
    }

    @Test func `into a gap the rules and preferred displays of the free number go to the old one`() {
        var state = desk(4, showing: 2)
        _ = state.handle(.delete(workspace3, display: nil))
        _ = state.handle(
            .appRulesChanged(
                rules: [AppRule(app: chrome, workspace: 2), AppRule(app: spotify, workspace: 3)]))
        state.prefer([2: external])

        _ = state.handle(.reorderWorkspace(.right))

        #expect(state.appRules == [AppRule(app: chrome, workspace: 3), AppRule(app: spotify, workspace: 2)])
        #expect(state.preferredSlots == [3: external.uuid])
    }

    @Test
    func
        `with two displays the focused display's workspace is the one reordered, and no display changes what it shows`()
    {
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA)
        _ = state.handle(.focusDisplay(external))
        let shownOnExternal = state.desk.shown[external]
        let shownOnMacBook = state.desk.shown[macBook]
        #expect(state.shownWorkspace(on: external)?.number == 2)
        let before = state

        let effects = state.handle(.reorderWorkspace(.left))

        #expect(effects == [.announce("Workspace 2 is now 1 · Workspace 1 is now 2")])
        #expect(state.shownWorkspace(on: external)?.number == 1)
        #expect(state.shownWorkspace(on: macBook)?.number == 2)
        #expect(state.desk.shown == [external: shownOnExternal, macBook: shownOnMacBook])
        #expect(state.desk == before.desk)
        #expect(state.focusedDisplay == external)
        expectInvariantsHold(state)
    }

    @Test func `⌃⌥⌘ and the new number switches to the reordered workspace`() {
        var state = desk()
        _ = state.handle(.reorderWorkspace(.right))
        _ = state.handle(.switchToNumber(1, display: nil))

        _ = state.handle(.switchToNumber(3, display: nil))

        #expect(state.desk.shown[Fixtures.mainDisplay.id] == workspace2)
        expectInvariantsHold(state)
    }
}
