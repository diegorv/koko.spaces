import CoreGraphics
import KokoCore
import Testing

struct NewWorkspaceTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let vimFrame = Frame(x: 600, y: 200, width: 800, height: 500)
    private let parkPoint = CGPoint(x: 1511, y: 981)
    private let main = Fixtures.mainDisplay.id

    /// Workspace 1 with Terminal's windows 11 and 12 (keys 1 and 2), plus
    /// empty workspaces with the given numbers.
    private func launched(alsoNumbered numbers: [Int]) -> WorkspaceState {
        var state = Fixtures.launchedState(apps: [
            Fixtures.app(pid: 501, windows: [Fixtures.window(11, terminalFrame), Fixtures.window(12, vimFrame)])
        ])
        for number in numbers {
            state.workspaces.append(
                Workspace(
                    id: state.nextIDs.mintWorkspaceID(), number: number, name: "Workspace \(number)",
                    arrangements: [state.currentConfiguration: Arrangement(zoneLayouts: [:], placements: [:])]))
        }
        expectInvariantsHold(state)
        return state
    }

    @Test
    func
        `a new workspace takes the lowest free number and its name, is active and empty with Halves on the main display, and parks every window`()
        throws
    {
        var state = launched(alsoNumbered: [2, 4])

        let effects = state.handle(.newWorkspace)

        expectInvariantsHold(state)
        let created = try #require(state.workspaces.first { $0.number == 3 })
        #expect(created.name == "Workspace 3")
        #expect(created.members == [:])
        #expect(created.lastFocused == nil)
        let halves = try #require(BuiltInTemplates.all.first { $0.name == "Halves" })
        #expect(
            created.arrangements == [
                state.currentConfiguration: Arrangement(
                    zoneLayouts: [
                        main: ZoneLayout(zones: [
                            Zone(id: ZoneID(rawValue: 3), rect: halves.zones[0]),
                            Zone(id: ZoneID(rawValue: 4), rect: halves.zones[1]),
                        ])
                    ],
                    placements: [:])
            ])
        #expect(state.workspaces.map(\.number) == [1, 2, 3, 4])
        #expect(state.desk == Desk(active: created.id, previous: WorkspaceID(rawValue: 1), view: .building))
        #expect(
            effects == [
                .park(
                    window: WindowKey(rawValue: 1), binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 11),
                    position: parkPoint),
                .park(
                    window: WindowKey(rawValue: 2), binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 12),
                    position: parkPoint),
            ])
        #expect(
            state.windows.mapValues(\.visibility) == [
                WindowKey(rawValue: 1): .parked(lastShown: terminalFrame),
                WindowKey(rawValue: 2): .parked(lastShown: vimFrame),
            ])
    }

    @Test func `with 1 to 9 taken a new workspace has no number and counts on past 9 in its name`() throws {
        var state = launched(alsoNumbered: Array(2...9))

        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)
        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)

        let unnumbered = state.workspaces.filter { $0.number == nil }
        #expect(unnumbered.map(\.name) == ["Workspace 10", "Workspace 11"])
        #expect(state.workspaces.suffix(2).map(\.name) == ["Workspace 10", "Workspace 11"])
        #expect(state.desk.active == unnumbered.last?.id)
        #expect(state.desk.previous == unnumbered.first?.id)
        #expect(state.desk.view == .building)
    }

    @Test func `switching from a workspace being built returns to the normal view`() {
        var state = launched(alsoNumbered: [])
        _ = state.handle(.newWorkspace)

        _ = state.handle(.switchTo(WorkspaceID(rawValue: 1)))

        expectInvariantsHold(state)
        #expect(state.desk == Desk(active: WorkspaceID(rawValue: 1), previous: WorkspaceID(rawValue: 2), view: .normal))
    }

    @Test func `a new workspace before the first launch changes nothing`() {
        var state = WorkspaceState()

        #expect(state.handle(.newWorkspace) == [])
        #expect(state == WorkspaceState())
    }
}
