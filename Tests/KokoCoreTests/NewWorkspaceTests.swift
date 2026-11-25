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
                    arrangements: [state.currentConfiguration: Arrangement(zoneLayout: nil, placements: [:])]))
        }
        expectInvariantsHold(state)
        return state
    }

    @Test func `a new workspace starts with one variant, "Variant 1", holding Halves`() throws {
        var state = launched(alsoNumbered: [])

        _ = state.handle(.newWorkspace)

        expectInvariantsHold(state)
        let created = try #require(state.workspaces.first { $0.number == 2 })
        let halves = try #require(BuiltInTemplates.all.first { $0.name == "Halves" })
        #expect(created.variants.map(\.name) == ["Variant 1"])
        #expect(created.activeVariant == 0)
        #expect(
            created.variants[0].arrangements[state.currentConfiguration]?.zoneLayout?.zones.map(\.rect)
                == halves.zones)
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
                    zoneLayout: ZoneLayout(zones: [
                        Zone(id: ZoneID(rawValue: 3), rect: halves.zones[0]),
                        Zone(id: ZoneID(rawValue: 4), rect: halves.zones[1]),
                    ]),
                    placements: [:])
            ])
        #expect(state.workspaces.map(\.number) == [1, 2, 3, 4])
        #expect(
            state.desk
                == Desk(
                    shown: [Fixtures.mainDisplay.id: created.id],
                    previous: [Fixtures.mainDisplay.id: WorkspaceID(rawValue: 1)], view: .building,
                    buildDisplay: main))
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
                    previous: [Fixtures.mainDisplay.id: WorkspaceID(rawValue: 1)], view: .building,
                    buildDisplay: main))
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

    // MARK: On the focused display

    @Test
    func
        `with the focus on the AW2724HF, ⌃⌥⌘N shows the new workspace there, parks only its windows and builds there`()
    {
        var state = TwoDisplayDesk.focusedOnTheExternal()
        let macBook = TwoDisplayDesk.macBook.id
        let external = TwoDisplayDesk.external.id
        let created = WorkspaceID(rawValue: 3)

        let effects = state.handle(.newWorkspace)

        expectInvariantsHold(state)
        #expect(
            state.desk
                == Desk(
                    shown: [macBook: WorkspaceID(rawValue: 1), external: created],
                    previous: [external: WorkspaceID(rawValue: 2)], view: .building, buildDisplay: external))
        let notesPark = TwoDisplayDesk.parkPoint(
            on: TwoDisplayDesk.external, app: "com.apple.Notes", width: TwoDisplayDesk.notesFrame.width)
        #expect(
            effects == [.park(window: WindowKey(rawValue: 2), binding: TwoDisplayDesk.notes21, position: notesPark)])
        #expect(state.windows[WindowKey(rawValue: 1)]?.visibility == .shown(frame: TwoDisplayDesk.terminalFrame))
        #expect(state.focusedDisplay == external)
        #expect(NamePromptModel(state)?.display == external)

        _ = state.handle(.rename(created, to: "Code"))

        expectInvariantsHold(state)
        #expect(state.namePrompt == nil)
        #expect(BuildModePanelModel(state)?.display == external)
        #expect(BuildModePanelModel(state)?.workspace == created)
    }

    @Test
    func
        `cancelling the new workspace on the AW2724HF returns it to its previous one, keeps a window that joined there and leaves the MacBook alone`()
        throws
    {
        var state = TwoDisplayDesk.focusedOnTheExternal()
        let macBook = TwoDisplayDesk.macBook.id
        let external = TwoDisplayDesk.external.id
        _ = state.handle(.newWorkspace)
        let notesPark = TwoDisplayDesk.parkPoint(
            on: TwoDisplayDesk.external, app: "com.apple.Notes", width: TwoDisplayDesk.notesFrame.width)
        let parked = Frame(
            x: notesPark.x, y: notesPark.y, width: TwoDisplayDesk.notesFrame.width,
            height: TwoDisplayDesk.notesFrame.height)
        let joined = Frame(x: 100, y: -800, width: 700, height: 500)
        _ = state.handle(
            .observed(
                Fixtures.observation(
                    displays: Fixtures.arrangementA,
                    apps: [
                        Fixtures.app(pid: 501, windows: [Fixtures.window(11, TwoDisplayDesk.terminalFrame)]),
                        Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, parked)]),
                        Fixtures.app(pid: 503, bundleID: "com.apple.mail", windows: [Fixtures.window(31, joined)]),
                    ])))
        expectInvariantsHold(state)
        let mail = try #require(state.windows.values.first { $0.binding.pid == 503 }?.key)
        let mailMember = try #require(state.workspaces.first { $0.id == WorkspaceID(rawValue: 3) }?.members.keys.first)

        let effects = state.handle(.cancelNewWorkspace)

        expectInvariantsHold(state)
        #expect(
            state.desk
                == Desk(shown: [macBook: WorkspaceID(rawValue: 1), external: WorkspaceID(rawValue: 2)], view: .normal))
        #expect(state.workspaces.map(\.id) == [WorkspaceID(rawValue: 1), WorkspaceID(rawValue: 2)])
        let two = try #require(state.workspaces.first { $0.id == WorkspaceID(rawValue: 2) })
        #expect(
            two.arrangements[state.currentConfiguration]?.placements[mailMember]
                == .free(frame: joined, display: external))
        #expect(state.windows[mail]?.display == external)
        let notes = WindowKey(rawValue: 2)
        #expect(
            effects == [
                .restore(window: notes, binding: TwoDisplayDesk.notes21, frame: TwoDisplayDesk.notesFrame),
                .focus(window: notes, binding: TwoDisplayDesk.notes21),
            ])
        #expect(state.windows[WindowKey(rawValue: 1)]?.visibility == .shown(frame: TwoDisplayDesk.terminalFrame))
        #expect(state.focusedDisplay == external)
    }

    @Test func `cancelling back to an empty workspace on the AW2724HF activates koko and leaves the MacBook alone`() {
        var state = Fixtures.launchedState(
            displays: Fixtures.arrangementA,
            apps: [Fixtures.app(pid: 501, windows: [Fixtures.window(11, TwoDisplayDesk.terminalFrame)])])
        TwoDisplayDesk.focus(TwoDisplayDesk.external.id, in: &state)
        _ = state.handle(.newWorkspace)

        let effects = state.handle(.cancelNewWorkspace)

        expectInvariantsHold(state)
        #expect(effects == [.activateKoko])
        #expect(state.desk.shown[TwoDisplayDesk.external.id] == WorkspaceID(rawValue: 2))
        #expect(state.desk.previous[TwoDisplayDesk.external.id] == nil)
    }

    @Test func `a click on the MacBook while the prompt is open on the AW2724HF, then Cancel, targets the AW2724HF`() {
        var state = Fixtures.launchedState(
            displays: Fixtures.arrangementA,
            apps: [Fixtures.app(pid: 501, windows: [Fixtures.window(11, TwoDisplayDesk.terminalFrame)])])
        TwoDisplayDesk.focus(TwoDisplayDesk.external.id, in: &state)
        _ = state.handle(.newWorkspace)
        TwoDisplayDesk.focus(Fixtures.macBookID, in: &state)
        #expect(state.focusedDisplay == Fixtures.macBookID)

        #expect(state.handle(.cancelNewWorkspace) == [.activateKoko])

        expectInvariantsHold(state)
        #expect(state.focusedDisplay == TwoDisplayDesk.external.id)
        #expect(state.targetDisplay == TwoDisplayDesk.external.id)
    }

    // MARK: createWorkspace, koko new's event

    @Test func `createWorkspace shows a named workspace on the display with no prompt and no build mode`() throws {
        var state = launched(alsoNumbered: [])

        let effects = state.handle(.createWorkspace(name: "  Mail ", display: main))

        expectInvariantsHold(state)
        let created = try #require(state.workspaces.first { $0.id == WorkspaceID(rawValue: 2) })
        #expect(created.name == "Mail")
        #expect(created.number == 2)
        #expect(created.members == [:])
        let halves = try #require(BuiltInTemplates.all.first { $0.name == "Halves" })
        #expect(created.arrangements[state.currentConfiguration]?.zoneLayout?.zones.map(\.rect) == halves.zones)
        #expect(
            state.desk
                == Desk(shown: [main: created.id], previous: [main: WorkspaceID(rawValue: 1)], view: .normal))
        #expect(state.namePrompt == nil)
        #expect(NamePromptModel(state) == nil)
        #expect(
            effects == [
                .park(
                    window: WindowKey(rawValue: 1), binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 11),
                    position: parkPoint),
                .park(
                    window: WindowKey(rawValue: 2), binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 12),
                    position: parkPoint),
                .activateKoko,
            ])
    }

    @Test(arguments: [nil, "   "] as [String?])
    func `createWorkspace with no name is called Workspace n with the lowest free number`(name: String?) throws {
        var state = launched(alsoNumbered: [2, 4])

        _ = state.handle(.createWorkspace(name: name, display: main))

        expectInvariantsHold(state)
        let created = try #require(state.desk.shown[main].flatMap { id in state.workspaces.first { $0.id == id } })
        #expect(created.number == 3)
        #expect(created.name == "Workspace 3")
        #expect(state.workspaces.map(\.number) == [1, 2, 3, 4])
    }

    @Test func `createWorkspace past nine gives an unnumbered workspace`() throws {
        var state = launched(alsoNumbered: Array(2...9))

        _ = state.handle(.createWorkspace(name: nil, display: main))
        expectInvariantsHold(state)
        let first = try #require(state.desk.shown[main].flatMap { id in state.workspaces.first { $0.id == id } })
        _ = state.handle(.createWorkspace(name: "Scratch", display: main))
        expectInvariantsHold(state)
        let second = try #require(state.desk.shown[main].flatMap { id in state.workspaces.first { $0.id == id } })

        #expect(first.number == nil)
        #expect(first.name == "Workspace 10")
        #expect(second.number == nil)
        #expect(second.name == "Scratch")
        #expect(state.desk.previous[main] == first.id)
        #expect(state.desk.view == .normal)
    }

    @Test
    func
        `createWorkspace on fixture A shows it on the display named and the other display keeps its workspace`()
    {
        var state = TwoDisplayDesk.focusedOnTheExternal()
        let macBook = TwoDisplayDesk.macBook.id
        let external = TwoDisplayDesk.external.id

        let effects = state.handle(.createWorkspace(name: "Mail", display: macBook))

        expectInvariantsHold(state)
        #expect(
            state.desk
                == Desk(
                    shown: [macBook: WorkspaceID(rawValue: 3), external: WorkspaceID(rawValue: 2)],
                    previous: [macBook: WorkspaceID(rawValue: 1)], view: .normal, buildDisplay: nil))
        let terminalPark = TwoDisplayDesk.parkPoint(
            on: TwoDisplayDesk.macBook, app: "com.apple.Terminal", width: TwoDisplayDesk.terminalFrame.width)
        #expect(
            effects == [
                .park(window: WindowKey(rawValue: 1), binding: TwoDisplayDesk.terminal11, position: terminalPark),
                .activateKoko,
            ])
        #expect(state.windows[WindowKey(rawValue: 2)]?.visibility == .shown(frame: TwoDisplayDesk.notesFrame))
        #expect(state.windows[WindowKey(rawValue: 2)]?.display == external)
        #expect(state.focusedDisplay == macBook)
    }

    @Test func `createWorkspace with no display uses the target display`() {
        var state = TwoDisplayDesk.focusedOnTheExternal()
        let macBook = TwoDisplayDesk.macBook.id
        let external = TwoDisplayDesk.external.id

        _ = state.handle(.createWorkspace(name: "Mail", display: nil))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: WorkspaceID(rawValue: 1), external: WorkspaceID(rawValue: 3)])
        #expect(state.desk.previous == [external: WorkspaceID(rawValue: 2)])
        #expect(state.focusedDisplay == external)
    }

    @Test func `createWorkspace naming a display that is not connected changes nothing`() {
        var state = TwoDisplayDesk.focusedOnTheExternal()
        let before = state

        let effects = state.handle(.createWorkspace(name: "Mail", display: DisplayID(uuid: "GONE", index: 0)))

        #expect(effects == [])
        #expect(state == before)
    }

    enum ModeBeforeCreate: CaseIterable {
        case showAll, namePrompt
    }

    @Test(arguments: ModeBeforeCreate.allCases)
    func `createWorkspace ends show all and an open name prompt`(mode: ModeBeforeCreate) throws {
        var state = launched(alsoNumbered: [])
        switch mode {
        case .showAll:
            _ = state.handle(.createWorkspace(name: nil, display: main))
            _ = state.handle(.showAll)
            #expect(state.desk.view == .showingAll)
        case .namePrompt:
            _ = state.handle(.newWorkspace)
            #expect(state.namePrompt == WorkspaceID(rawValue: 2))
        }
        expectInvariantsHold(state)

        _ = state.handle(.createWorkspace(name: nil, display: main))

        expectInvariantsHold(state)
        #expect(state.desk.view == .normal)
        #expect(state.desk.buildDisplay == nil)
        #expect(state.namePrompt == nil)
        let created = try #require(state.workspaces.first { $0.id == WorkspaceID(rawValue: 3) })
        #expect(created.number == 3)
        #expect(state.desk.shown[main] == created.id)
        #expect(state.desk.previous[main] == WorkspaceID(rawValue: 2))
        #expect(state.workspaces.first { $0.id == WorkspaceID(rawValue: 2) }?.name == "Workspace 2")
        // Terminal's windows belong to Workspace 1, which no display shows.
        #expect(
            state.windows.mapValues(\.visibility) == [
                WindowKey(rawValue: 1): .parked(lastShown: terminalFrame),
                WindowKey(rawValue: 2): .parked(lastShown: vimFrame),
            ])
    }

    @Test func `createWorkspace before the first launch changes nothing`() {
        var state = WorkspaceState()

        #expect(state.handle(.createWorkspace(name: "Mail", display: nil)) == [])
        #expect(state == WorkspaceState())
    }

    @Test func `createWorkspace on a display that shows no workspace mints nothing`() {
        var state = TwoDisplayDesk.focusedOnTheExternal()
        let macBook = TwoDisplayDesk.macBook.id
        // Unreachable after launch (invariant 1); built by hand to pin the guard.
        state.desk.shown[macBook] = nil
        let before = state

        #expect(state.handle(.createWorkspace(name: "Mail", display: macBook)) == [])
        #expect(state == before)
    }
}
