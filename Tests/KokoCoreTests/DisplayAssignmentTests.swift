import KokoCore
import Testing

/// The rule that gives every connected display a workspace, and where it
/// runs: the first launch, every observation and a relaunch.
struct DisplayAssignmentTests {
    private let macBook = Fixtures.macBookID
    private let external = Fixtures.externalID
    private let terminal = BundleID(rawValue: "com.apple.Terminal")
    private let frame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let workspace1 = WorkspaceID(rawValue: 1)

    /// Terminal's window 11 centred on the MacBook and window 12 centred on the AW2724HF.
    private func terminalApp() -> ObservedApp {
        Fixtures.app(
            pid: 501,
            windows: [Fixtures.window(11, frame), Fixtures.window(12, Frame(x: 0, y: -900, width: 800, height: 500))])
    }

    /// Workspace 1 on the MacBook in arrangement A, and no entry for the
    /// AW2724HF: the workspace a launch gave it is removed again, so the
    /// tests below choose the workspaces the rule picks from.
    private func withoutTheExternalEntry() -> WorkspaceState {
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA)
        state.workspaces.removeAll { $0.id != workspace1 }
        state.desk.shown = [macBook: workspace1]
        return state
    }

    /// Adds a hidden workspace, in number then creation order; with
    /// `withMember`, one parked Terminal window belongs to it.
    @discardableResult
    private func addWorkspace(
        _ state: inout WorkspaceState, number: Int?, name: String, withMember: Bool = false
    ) -> WorkspaceID {
        let configuration = state.currentConfiguration
        var workspace = Workspace(
            id: state.nextIDs.mintWorkspaceID(), number: number, name: name,
            arrangements: [configuration: Arrangement(zoneLayout: nil, placements: [:])])
        if withMember {
            let key = state.nextIDs.mintWindowKey()
            let member = state.nextIDs.mintMemberID()
            state.windows[key] = TrackedWindow(
                key: key, binding: LiveBinding(pid: 501, processStart: 5_010, windowID: UInt32(100 + key.rawValue)),
                fingerprint: Fingerprint(app: terminal, title: nil), display: macBook,
                visibility: .parked(lastShown: frame), isLeftAlone: false)
            workspace.members[member] = Member(id: member, app: terminal, window: key, fingerprint: nil)
            workspace.arrangements[configuration]?.placements[member] = .free(frame: frame, display: macBook)
        }
        let index =
            number.flatMap { number in state.workspaces.firstIndex { ($0.number ?? .max) > number } }
            ?? state.workspaces.endIndex
        state.workspaces.insert(workspace, at: index)
        return workspace.id
    }

    // MARK: First launch

    @Test
    func
        `a first launch in arrangement A shows Workspace 1 on the MacBook and Workspace 2 on the AW2724HF, each with its display's window`()
        throws
    {
        var state = WorkspaceState()

        let effects = state.handle(Fixtures.firstLaunch(displays: Fixtures.arrangementA, apps: [terminalApp()]))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.workspaces.map(\.name) == ["Workspace 1", "Workspace 2"])
        #expect(state.workspaces.map(\.number) == [1, 2])
        let workspace2 = try #require(state.workspaces.last?.id)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        func windowIDs(_ workspace: Workspace) -> [UInt32?] {
            workspace.members.values.map { $0.window.flatMap { state.windows[$0]?.binding.windowID } }
        }
        #expect(windowIDs(state.workspaces[0]) == [11])
        #expect(windowIDs(state.workspaces[1]) == [12])
        #expect(state.shownWorkspace(on: macBook)?.id == workspace1)
    }

    // MARK: The rule

    @Test func `the rule gives a display its returning workspace when it exists`() {
        var state = withoutTheExternalEntry()
        addWorkspace(&state, number: 2, name: "Workspace 2")
        let returning = addWorkspace(&state, number: 3, name: "Workspace 3")
        state.desk.returning[external] = returning

        state.assignWorkspacesToDisplays()

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace1, external: returning])
        #expect(state.desk.returning == [:])
    }

    @Test(arguments: [true, false])
    func
        `the rule gives a display its returning workspace from the display holding it since the unplug, which then shows its previous one`(
            hasPrevious: Bool
        )
    {
        var state = withoutTheExternalEntry()
        let five = addWorkspace(&state, number: 5, name: "Workspace 5")
        let seven = addWorkspace(&state, number: 7, name: "Workspace 7")
        if hasPrevious { state.desk.previous[macBook] = seven }
        state.desk.returning[external] = workspace1
        state.desk.held[macBook] = workspace1

        state.assignWorkspacesToDisplays()

        expectInvariantsHold(state)
        #expect(state.desk.shown == [external: workspace1, macBook: hasPrevious ? seven : five])
        #expect(state.desk.previous[macBook] == workspace1)
        #expect(state.desk.returning == [:])
        #expect(state.desk.held == [:])
    }

    /// The display showing the returning workspace does not hold it: the
    /// owner switched or moved it there. It stays, and the display coming
    /// back is filled as a workspace move fills the display it left.
    @Test(arguments: ["prefers it", "empty", "none"])
    func
        `the rule leaves a returning workspace the owner put on another display there, and fills the display coming back as a move fills its source`(
            hidden: String
        ) throws
    {
        var state = withoutTheExternalEntry()
        let two = addWorkspace(&state, number: 2, name: "Workspace 2", withMember: true)
        state.desk.previous[macBook] = two
        let prefersTheMacBook = addWorkspace(&state, number: 3, name: "Workspace 3")
        let five = addWorkspace(&state, number: 5, name: "Workspace 5")
        var preferred = [3: macBook]
        switch hidden {
        case "prefers it":
            // Lower than Workspace 5 and empty: the preference wins over it.
            addWorkspace(&state, number: 4, name: "Workspace 4")
            preferred[5] = external
        case "empty": break
        default: state.workspaces.removeAll { $0.id == five }
        }
        state.prefer(preferred)
        state.desk.returning[external] = workspace1

        state.assignWorkspacesToDisplays()

        expectInvariantsHold(state)
        #expect(state.desk.shown[macBook] == workspace1)
        let filler = try #require(state.desk.shown[external])
        if hidden == "none" {
            #expect(![workspace1, prefersTheMacBook].contains(filler))
            #expect(state.workspaces.first { $0.id == filler }?.number == 4)
        } else {
            #expect(filler == five)
        }
        #expect(state.desk.previous[macBook] == two)
        #expect(state.desk.returning == [:])
        #expect(state.desk.held == [:])
    }

    @Test(arguments: ["none", "deleted"])
    func `without a returning workspace the rule gives the lowest-numbered empty hidden one`(returning: String) {
        var state = withoutTheExternalEntry()
        let occupied = addWorkspace(&state, number: 2, name: "Workspace 2", withMember: true)
        let unnumbered = addWorkspace(&state, number: nil, name: "Workspace 10")
        let five = addWorkspace(&state, number: 5, name: "Workspace 5")
        let seven = addWorkspace(&state, number: 7, name: "Workspace 7")
        if returning == "deleted" { state.desk.returning[external] = WorkspaceID(rawValue: 99) }

        state.assignWorkspacesToDisplays()

        #expect(state.desk.shown == [macBook: workspace1, external: five])
        #expect(state.desk.returning == [:])
        #expect(state.workspaces.map(\.id) == [workspace1, occupied, five, seven, unnumbered])
        expectInvariantsHold(state)
    }

    @Test
    func `with no empty hidden workspace the rule mints one with the lowest free number, as a new workspace does`()
        throws
    {
        var state = withoutTheExternalEntry()
        addWorkspace(&state, number: 2, name: "Workspace 2", withMember: true)
        addWorkspace(&state, number: 4, name: "Workspace 4", withMember: true)

        state.assignWorkspacesToDisplays()

        expectInvariantsHold(state)
        let minted = try #require(state.workspaces.first { $0.number == 3 })
        #expect(minted.name == "Workspace 3")
        #expect(minted.members == [:])
        #expect(state.workspaces.map(\.number) == [1, 2, 3, 4])
        #expect(state.desk.shown == [macBook: workspace1, external: minted.id])
        let layout = try #require(minted.arrangements[state.currentConfiguration]?.zoneLayout)
        let template = BuiltInTemplates.all.first { $0.name == BuiltInTemplates.defaultName }
        #expect(layout.zones.map(\.rect) == template?.zones)
    }

    @Test func `with 1 to 9 taken the minted workspace is unnumbered and named from Workspace 10 up`() throws {
        var state = withoutTheExternalEntry()
        for number in 2...9 { addWorkspace(&state, number: number, name: "Workspace \(number)", withMember: true) }
        addWorkspace(&state, number: nil, name: "Workspace 10", withMember: true)

        state.assignWorkspacesToDisplays()

        expectInvariantsHold(state)
        let minted = try #require(state.workspaces.last)
        #expect(minted.number == nil)
        #expect(minted.name == "Workspace 11")
        #expect(state.desk.shown[external] == minted.id)
    }

    // MARK: Relaunch

    /// The desk an Issue 02 build wrote in arrangement A, in today's schema
    /// (a schema 2 file itself is set aside): one desk entry, the MacBook's,
    /// and Workspace 1 holding Terminal's window 11. It breaks today's
    /// invariant 1 on purpose.
    private func issue02State() -> WorkspaceState {
        var state = Fixtures.launchedState(
            displays: [Fixtures.arrangementA[0]], apps: [Fixtures.app(pid: 501, windows: [Fixtures.window(11, frame)])])
        let arrangement = state.workspaces[0].arrangements.values.first
        state.displays = Fixtures.arrangementA
        state.workspaces[0].arrangements = [state.currentConfiguration: arrangement].compactMapValues { $0 }
        #expect(state.schemaVersion == RuntimeStateCodec.currentSchemaVersion)
        #expect(state.desk.shown == [macBook: workspace1])
        return state
    }

    @Test(arguments: [false, true])
    func
        `a relaunch from an Issue 02 state gives the AW2724HF a workspace, which its window joins, and moves no window`(
            isLocked: Bool
        )
        throws
    {
        var state = WorkspaceState()
        let observation = Fixtures.observation(
            displays: Fixtures.arrangementA, apps: [terminalApp()], isSessionLocked: isLocked)

        let saved = try RuntimeStateCodec.decode(RuntimeStateCodec.encode(issue02State()))

        let effects = state.handle(
            .launched(persisted: saved, observation: observation, bootSession: Fixtures.bootSession))

        expectInvariantsHold(state)
        let minted = try #require(state.workspaces.last)
        #expect(state.workspaces.count == 2)
        #expect(minted.name == "Workspace 2")
        // A locked session's observation is ignored: the window joins at the next one.
        #expect(minted.members.values.map(\.window) == (isLocked ? [] : [WindowKey(rawValue: 2)]))
        #expect(state.desk.shown == [macBook: workspace1, external: minted.id])
        #expect(
            !effects.contains {
                switch $0 {
                case .restore, .park: true
                default: false
                }
            })
    }
}
