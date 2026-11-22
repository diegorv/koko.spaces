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
        #expect(
            state.desk
                == Desk(
                    shown: [Fixtures.mainDisplay.id: created.id],
                    previous: [Fixtures.mainDisplay.id: WorkspaceID(rawValue: 1)], view: .building))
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
        _ = state.handle(.rename(try #require(state.namePrompt), to: ""))
        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)

        let unnumbered = state.workspaces.filter { $0.number == nil }
        #expect(unnumbered.map(\.name) == ["Workspace 10", "Workspace 11"])
        #expect(state.workspaces.suffix(2).map(\.name) == ["Workspace 10", "Workspace 11"])
        #expect(state.desk.shown[main] == unnumbered.last?.id)
        #expect(state.desk.previous[main] == unnumbered.first?.id)
        #expect(state.desk.view == .building)
    }

    @Test func `switching from a workspace being built returns to the normal view`() {
        var state = launched(alsoNumbered: [])
        _ = state.handle(.newWorkspace)

        _ = state.handle(.switchTo(WorkspaceID(rawValue: 1)))

        expectInvariantsHold(state)
        #expect(
            state.desk
                == Desk(
                    shown: [Fixtures.mainDisplay.id: WorkspaceID(rawValue: 1)],
                    previous: [Fixtures.mainDisplay.id: WorkspaceID(rawValue: 2)], view: .normal))
        #expect(state.namePrompt == nil)
    }

    @Test func `a new workspace opens the name prompt for it`() {
        var state = launched(alsoNumbered: [])

        _ = state.handle(.newWorkspace)

        expectInvariantsHold(state)
        #expect(state.namePrompt == WorkspaceID(rawValue: 2))
    }

    @Test func `a second new workspace while the prompt is open changes nothing, so a cancel returns to the first`() {
        var state = launched(alsoNumbered: [])
        _ = state.handle(.newWorkspace)
        let prompting = state

        #expect(state.handle(.newWorkspace) == [])
        #expect(state == prompting)

        _ = state.handle(.cancelNewWorkspace)

        expectInvariantsHold(state)
        #expect(state.workspaces.map(\.id) == [WorkspaceID(rawValue: 1)])
        #expect(state.desk == Desk(shown: [Fixtures.mainDisplay.id: WorkspaceID(rawValue: 1)], view: .normal))
        #expect(
            state.windows.mapValues(\.visibility) == [
                WindowKey(rawValue: 1): .shown(frame: terminalFrame),
                WindowKey(rawValue: 2): .shown(frame: vimFrame),
            ])
    }

    @Test func `confirming the name renames the new workspace, keeps its number and stays in build mode`() {
        var state = launched(alsoNumbered: [2])
        _ = state.handle(.newWorkspace)
        let created = WorkspaceID(rawValue: 3)

        let effects = state.handle(.rename(created, to: "Code"))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.namePrompt == nil)
        #expect(state.workspaces.map(\.name) == ["Workspace 1", "Workspace 2", "Code"])
        #expect(state.workspaces.map(\.number) == [1, 2, 3])
        #expect(
            state.desk
                == Desk(
                    shown: [Fixtures.mainDisplay.id: created],
                    previous: [Fixtures.mainDisplay.id: WorkspaceID(rawValue: 1)], view: .building))
    }

    @Test func `confirming a blank name keeps the pre-filled one and closes the prompt`() {
        var state = launched(alsoNumbered: [])
        _ = state.handle(.newWorkspace)

        #expect(state.handle(.rename(WorkspaceID(rawValue: 2), to: "  ")) == [])

        expectInvariantsHold(state)
        #expect(state.namePrompt == nil)
        #expect(state.workspaces.map(\.name) == ["Workspace 1", "Workspace 2"])
        #expect(state.desk.view == .building)
    }

    @Test func `renaming another workspace leaves the prompt open`() {
        var state = launched(alsoNumbered: [])
        _ = state.handle(.newWorkspace)

        _ = state.handle(.rename(WorkspaceID(rawValue: 1), to: "Code"))

        expectInvariantsHold(state)
        #expect(state.namePrompt == WorkspaceID(rawValue: 2))
    }

    @Test
    func
        `cancelling the new workspace removes it and returns what switching to the previous one returns, and the next new workspace gets its number again`()
    {
        var state = launched(alsoNumbered: [])
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))
        _ = state.handle(.newWorkspace)
        var switched = state
        let switchEffects = switched.handle(.switchTo(WorkspaceID(rawValue: 1)))

        let effects = state.handle(.cancelNewWorkspace)

        expectInvariantsHold(state)
        #expect(effects == switchEffects)
        let terminal = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
        let vim = LiveBinding(pid: 501, processStart: 5_010, windowID: 12)
        #expect(
            effects == [
                .restore(window: WindowKey(rawValue: 1), binding: terminal, frame: terminalFrame),
                .restore(window: WindowKey(rawValue: 2), binding: vim, frame: vimFrame),
                .focus(window: WindowKey(rawValue: 2), binding: vim),
            ])
        #expect(state.workspaces.map(\.id) == [WorkspaceID(rawValue: 1)])
        #expect(state.desk == Desk(shown: [Fixtures.mainDisplay.id: WorkspaceID(rawValue: 1)], view: .normal))
        #expect(state.namePrompt == nil)

        _ = state.handle(.newWorkspace)

        expectInvariantsHold(state)
        #expect(state.workspaces.map(\.number) == [1, 2])
        #expect(state.workspaces.map(\.name) == ["Workspace 1", "Workspace 2"])
    }

    @Test func `cancelling back to a workspace with no members activates koko`() throws {
        var state = launched(alsoNumbered: [2])
        let empty = try #require(state.workspaces.first { $0.number == 2 }).id
        _ = state.handle(.switchTo(empty))
        _ = state.handle(.newWorkspace)

        let effects = state.handle(.cancelNewWorkspace)

        expectInvariantsHold(state)
        #expect(state.desk == Desk(shown: [Fixtures.mainDisplay.id: empty], view: .normal))
        #expect(effects == [.activateKoko])
    }

    @Test func `a window that joined the new workspace before the cancel becomes a shown member of the previous one`()
        throws
    {
        var state = launched(alsoNumbered: [])
        _ = state.handle(.newWorkspace)
        let parked = { (id: UInt32, frame: Frame) in
            Fixtures.window(id, Frame(x: 1511, y: 981, width: frame.width, height: frame.height))
        }
        let notesFrame = Frame(x: 200, y: 150, width: 600, height: 400)
        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    Fixtures.app(pid: 501, windows: [parked(11, terminalFrame), parked(12, vimFrame)]),
                    Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, notesFrame)]),
                ])))
        let notes = WindowKey(rawValue: 3)
        #expect(state.shownWorkspace(on: main)?.members.values.map(\.window) == [notes])

        _ = state.handle(.cancelNewWorkspace)

        expectInvariantsHold(state)
        let previous = try #require(state.workspaces.first)
        let member = try #require(previous.members.values.first { $0.window == notes })
        #expect(
            previous.arrangements[state.currentConfiguration]?.placements[member.id]
                == .free(frame: notesFrame, display: main))
        #expect(state.windows[notes]?.visibility == .shown(frame: notesFrame))
        #expect(state.workspaces.count == 1)
    }

    @Test(arguments: [
        Event.switchTo(WorkspaceID(rawValue: 2)), .switchTo(WorkspaceID(rawValue: 1)), .setBuildMode(false),
        .toggleBuildMode,
    ])
    func `a switch or leaving build mode closes the prompt and keeps the new workspace`(event: Event) {
        var state = launched(alsoNumbered: [])
        _ = state.handle(.newWorkspace)

        _ = state.handle(event)

        expectInvariantsHold(state)
        #expect(state.namePrompt == nil)
        #expect(state.workspaces.count == 2)
    }

    @Test func `cancelling with no name prompt open changes nothing`() {
        var state = launched(alsoNumbered: [])
        #expect(state.handle(.cancelNewWorkspace) == [])
        expectInvariantsHold(state)

        _ = state.handle(.newWorkspace)
        _ = state.handle(.rename(WorkspaceID(rawValue: 2), to: "Code"))
        let confirmed = state

        #expect(state.handle(.cancelNewWorkspace) == [])
        #expect(state == confirmed)

        var empty = WorkspaceState()
        #expect(empty.handle(.cancelNewWorkspace) == [])
        #expect(empty == WorkspaceState())
    }

    @Test func `a new workspace before the first launch changes nothing`() {
        var state = WorkspaceState()

        #expect(state.handle(.newWorkspace) == [])
        #expect(state == WorkspaceState())
    }
}
