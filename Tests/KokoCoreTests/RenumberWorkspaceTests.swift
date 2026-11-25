import KokoCore
import Testing

/// `koko renumber` (`renumberWorkspace`): a workspace takes the number named,
/// exchanging it with the workspace that held it, or taking it when it is
/// free; the rule ⌃⌥⌘→ and ⌃⌥⌘← share. Nothing moves.
struct RenumberWorkspaceTests {
    private let workspace2 = WorkspaceID(rawValue: 2)
    private let workspace3 = WorkspaceID(rawValue: 3)
    private let scratch = WorkspaceID(rawValue: 10)

    private let chrome = BundleID(rawValue: "com.google.Chrome")
    private let spotify = BundleID(rawValue: "com.spotify.client")

    /// One display, `count` workspaces numbered 1 to `count` with default
    /// names, and workspace 1 on the display.
    private func desk(_ count: Int = 3) -> WorkspaceState {
        var state = Fixtures.launchedState()
        for _ in 1..<count { _ = state.handle(.createWorkspace(name: nil, display: nil)) }
        _ = state.handle(.switchToNumber(1, display: nil))
        return state
    }

    /// Nine numbered workspaces and "Scratch", id 10, created with no number.
    private func fullDesk() -> WorkspaceState {
        var state = desk(9)
        _ = state.handle(.createWorkspace(name: "Scratch", display: nil))
        _ = state.handle(.switchToNumber(1, display: nil))
        return state
    }

    /// Each workspace's id and number, in `workspaces` order.
    private func order(_ state: WorkspaceState) -> [[Int?]] {
        state.workspaces.map { [$0.id.rawValue, $0.number] }
    }

    @Test func `a held number is exchanged, the default names follow, and the desk stays`() {
        var state = desk(4)
        let before = state

        let effects = state.handle(.renumberWorkspace(workspace2, to: 4))

        #expect(effects == [.announce("Workspace 2 is now 4 · Workspace 4 is now 2")])
        #expect(order(state) == [[1, 1], [4, 2], [3, 3], [2, 4]])
        #expect(state.workspaces.map(\.name) == ["Workspace 1", "Workspace 2", "Workspace 3", "Workspace 4"])
        #expect(state.desk == before.desk)
        expectInvariantsHold(state)
    }

    @Test func `a free number is taken and no other workspace changes`() {
        var state = desk()
        _ = state.handle(.rename(workspace2, to: "Code"))

        let effects = state.handle(.renumberWorkspace(workspace2, to: 7))

        #expect(effects == [.announce("Code is now 7")])
        #expect(order(state) == [[1, 1], [3, 3], [2, 7]])
        #expect(state.workspaces.map(\.name) == ["Workspace 1", "Workspace 3", "Code"])
        expectInvariantsHold(state)
    }

    @Test(arguments: [2, 0, 10])
    func `the current number or one outside 1 to 9 changes nothing`(number: Int) {
        var state = desk()
        let before = state

        let effects = state.handle(.renumberWorkspace(workspace2, to: number))

        #expect(effects == [])
        #expect(state == before)
    }

    @Test func `an unnumbered workspace given a held number takes it and the other is left with none`() {
        var state = fullDesk()

        let effects = state.handle(.renumberWorkspace(scratch, to: 3))

        #expect(effects == [.announce("Scratch is now 3 · Workspace 3 now has no number")])
        #expect(state.workspaces.map(\.number) == [1, 2, 3, 4, 5, 6, 7, 8, 9, nil])
        #expect(state.workspaces.map(\.id.rawValue) == [1, 2, 10, 4, 5, 6, 7, 8, 9, 3])
        #expect(state.workspaces.map(\.name)[2] == "Scratch")
        #expect(state.workspaces.last?.name == "Workspace 10")
        expectInvariantsHold(state)
    }

    @Test func `the default names follow when an unnumbered default takes a held number`() {
        var state = desk(9)
        _ = state.handle(.createWorkspace(name: nil, display: nil))
        _ = state.handle(.switchToNumber(1, display: nil))
        #expect(state.workspaces.last?.name == "Workspace 10")

        let effects = state.handle(.renumberWorkspace(scratch, to: 3))

        #expect(effects == [.announce("Workspace 10 is now 3 · Workspace 3 now has no number")])
        #expect(state.workspaces.map(\.id.rawValue) == [1, 2, 10, 4, 5, 6, 7, 8, 9, 3])
        #expect(state.workspaces[2].name == "Workspace 3")
        #expect(state.workspaces.last?.name == "Workspace 10")
        expectInvariantsHold(state)
    }

    @Test func `a workspace that loses its number takes the lowest free name from Workspace 10 up`() {
        var state = desk(9)
        _ = state.handle(.createWorkspace(name: nil, display: nil))
        _ = state.handle(.createWorkspace(name: "Scratch", display: nil))
        _ = state.handle(.switchToNumber(1, display: nil))

        _ = state.handle(.renumberWorkspace(WorkspaceID(rawValue: 11), to: 3))

        #expect(state.workspaces.map(\.id.rawValue) == [1, 2, 11, 4, 5, 6, 7, 8, 9, 3, 10])
        #expect(state.workspaces.map(\.name).suffix(2) == ["Workspace 11", "Workspace 10"])
        expectInvariantsHold(state)
    }

    @Test func `an unnumbered workspace given a free number takes it`() {
        var state = fullDesk()
        _ = state.handle(.delete(workspace3, display: nil))

        let effects = state.handle(.renumberWorkspace(scratch, to: 3))

        #expect(effects == [.announce("Scratch is now 3")])
        #expect(state.workspaces.map(\.number) == [1, 2, 3, 4, 5, 6, 7, 8, 9])
        #expect(state.workspaces[2].id == scratch)
        expectInvariantsHold(state)
    }

    @Test func `an unnumbered default given a free number takes its default name`() {
        var state = desk(9)
        _ = state.handle(.createWorkspace(name: nil, display: nil))
        _ = state.handle(.switchToNumber(1, display: nil))
        _ = state.handle(.delete(workspace3, display: nil))

        let effects = state.handle(.renumberWorkspace(scratch, to: 3))

        #expect(effects == [.announce("Workspace 10 is now 3")])
        #expect(state.workspaces[2].id == scratch)
        #expect(state.workspaces[2].name == "Workspace 3")
        expectInvariantsHold(state)
    }

    @Test func `the core's rules and preferred displays follow an exchange, each rule keeping its switch`() {
        var state = desk()
        _ = state.handle(
            .appRulesChanged(
                rules: [AppRule(app: chrome, workspace: 1, switch: true), AppRule(app: spotify, workspace: 3)],
                preferredDisplays: [1: Fixtures.mainDisplay.id]))

        _ = state.handle(.renumberWorkspace(WorkspaceID(rawValue: 1), to: 3))

        #expect(
            state.appRules == [AppRule(app: chrome, workspace: 3, switch: true), AppRule(app: spotify, workspace: 1)])
        #expect(state.preferredDisplays == [3: Fixtures.mainDisplay.id])
    }

    @Test func `the rules of a number an unnumbered workspace takes are dropped with its old holder's number`() {
        var state = fullDesk()
        _ = state.handle(
            .appRulesChanged(
                rules: [AppRule(app: chrome, workspace: 3), AppRule(app: spotify, workspace: 4)],
                preferredDisplays: [3: Fixtures.mainDisplay.id, 4: Fixtures.mainDisplay.id]))

        _ = state.handle(.renumberWorkspace(scratch, to: 3))

        #expect(state.appRules == [AppRule(app: spotify, workspace: 4)])
        #expect(state.preferredDisplays == [4: Fixtures.mainDisplay.id])
    }
}
