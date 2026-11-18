import KokoCore
import Testing

struct RelaunchTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let notesFrame = Frame(x: 700, y: 300, width: 600, height: 400)
    private let main = Fixtures.mainDisplay.id
    private let otherBoot = BootSessionID(rawValue: 1_763_424_000_000_000)

    private func terminal(_ windows: [WindowCandidate], processStart: Double = 5_010) -> ObservedApp {
        var app = Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: windows)
        app.processStart = processStart
        return app
    }

    private func notes(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: windows)
    }

    /// The state koko wrote before it stopped: Terminal's windows 11 and 12
    /// (keys 1 and 2, members 1 and 2), window 11 snapped to the right half.
    private func persisted() throws -> WorkspaceState {
        var state = Fixtures.launchedState(apps: [
            terminal([Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(12, notesFrame, title: "vim")])
        ])
        let configuration = state.currentConfiguration
        let rightHalf = try #require(state.workspaces[0].arrangements[configuration]?.zoneLayouts[main]?.zones.last)
        state.workspaces[0].arrangements[configuration]?.placements[MemberID(rawValue: 1)] = .zone(
            id: rightHalf.id, display: main)
        return state
    }

    private func relaunch(
        _ persisted: WorkspaceState?, apps: [ObservedApp], alsoListed: [WindowListEntry] = [],
        bootSession: BootSessionID = Fixtures.bootSession
    ) -> (state: WorkspaceState, effects: [Effect]) {
        var state = WorkspaceState()
        let effects = state.handle(
            .launched(
                persisted: persisted, observation: Fixtures.observation(apps: apps, alsoListed: alsoListed),
                bootSession: bootSession))
        return (state, effects)
    }

    // MARK: Same boot session

    @Test
    func `in the same boot a window whose pid, window id and process start match keeps its membership and placement`()
        throws
    {
        let before = try persisted()

        let (state, effects) = relaunch(
            before,
            apps: [
                terminal(
                    [Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(12, notesFrame, title: "vim")],
                    processStart: 5_010.4)
            ])

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.windows == before.windows)
        #expect(state.workspaces == before.workspaces)
        #expect(state.desk == before.desk)
        #expect(state.nextIDs == before.nextIDs)
    }

    @Test func `in the same boot a window whose process start differs by more than half a second is dropped`() throws {
        let before = try persisted()

        let (state, _) = relaunch(
            before,
            apps: [
                terminal(
                    [Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(12, notesFrame, title: "vim")],
                    processStart: 5_010.6)
            ])

        expectInvariantsHold(state)
        #expect(state.windows[WindowKey(rawValue: 1)] == nil)
        #expect(state.windows[WindowKey(rawValue: 2)] == nil)
        // The restarted app's windows are unknown windows, so they join again under new keys.
        #expect(state.windows.values.map(\.binding.processStart).sorted() == [5_010.6, 5_010.6])
        #expect(Set(state.windows.keys) == [WindowKey(rawValue: 3), WindowKey(rawValue: 4)])
        let workspace = try #require(state.workspaces.first)
        #expect(Set(workspace.members.keys) == [MemberID(rawValue: 3), MemberID(rawValue: 4)])
        #expect(
            workspace.arrangements[state.currentConfiguration]?.placements.keys.contains(MemberID(rawValue: 1)) == false
        )
    }

    @Test
    func
        `in the same boot a record whose window is gone is dropped and an unknown managed window joins the active workspace`()
        throws
    {
        let before = try persisted()

        let (state, _) = relaunch(
            before,
            apps: [
                terminal([Fixtures.window(11, terminalFrame, title: "~")]),
                notes([Fixtures.window(21, notesFrame, title: "Groceries")]),
            ])

        expectInvariantsHold(state)
        #expect(state.windows[WindowKey(rawValue: 1)] == before.windows[WindowKey(rawValue: 1)])
        #expect(state.windows[WindowKey(rawValue: 2)] == nil)
        let joined = TrackedWindow(
            key: WindowKey(rawValue: 3), binding: LiveBinding(pid: 502, processStart: 5_020, windowID: 21),
            fingerprint: Fingerprint(app: BundleID(rawValue: "com.apple.Notes"), title: "Groceries"), display: main,
            visibility: .shown(frame: notesFrame), isLeftAlone: false)
        #expect(state.windows[WindowKey(rawValue: 3)] == joined)
        let workspace = try #require(state.workspaces.first)
        #expect(
            workspace.members.mapValues(\.window) == [
                MemberID(rawValue: 1): WindowKey(rawValue: 1), MemberID(rawValue: 3): WindowKey(rawValue: 3),
            ])
        #expect(
            workspace.arrangements[state.currentConfiguration]?.placements[MemberID(rawValue: 3)]
                == .free(frame: notesFrame, display: main))
    }

    @Test func `in the same boot the windows of an app that is not answering are matched through the window list`()
        throws
    {
        let before = try persisted()
        var hung = terminal([])
        hung.answer = .notAnswering

        let (state, _) = relaunch(
            before, apps: [hung],
            alsoListed: [Fixtures.listed(11, pid: 501), Fixtures.listed(12, pid: 501)])

        expectInvariantsHold(state)
        #expect(state.windows == before.windows)
        #expect(state.workspaces == before.workspaces)
    }

    @Test func `a matched window's title and frame are refreshed from the observation`() throws {
        let before = try persisted()
        let moved = Frame(x: 100, y: 120, width: 800, height: 500)

        let (state, _) = relaunch(
            before,
            apps: [
                terminal([Fixtures.window(11, moved, title: "make"), Fixtures.window(12, notesFrame, title: "vim")])
            ])

        expectInvariantsHold(state)
        #expect(state.windows[WindowKey(rawValue: 1)]?.fingerprint.title == "make")
        #expect(state.windows[WindowKey(rawValue: 1)]?.visibility == .shown(frame: moved))
    }

    @Test func `a relaunch is running again, so the clean-shutdown flag is cleared`() throws {
        var before = try persisted()
        _ = before.handle(.quit)

        let (state, _) = relaunch(
            before,
            apps: [
                terminal([
                    Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(12, notesFrame, title: "vim"),
                ])
            ])

        #expect(before.cleanShutdown)
        #expect(state.cleanShutdown == false)
        #expect(state.bootSession == Fixtures.bootSession)
    }

    // MARK: Another boot session

    @Test
    func
        `after a reboot workspaces, numbers, names and zone layouts are kept, every window joins the active workspace, and nothing is returned`()
        throws
    {
        var before = try persisted()
        let configuration = before.currentConfiguration
        let thirds = ZoneLayout(zones: [
            Zone(id: ZoneID(rawValue: 3), rect: ZoneRect(0, 0, 1.0 / 3, 1)),
            Zone(id: ZoneID(rawValue: 4), rect: ZoneRect(1.0 / 3, 0, 2.0 / 3, 1)),
        ])
        let member = try #require(before.workspaces[0].members[MemberID(rawValue: 2)])
        before.workspaces[0].members[member.id] = nil
        before.workspaces[0].arrangements[configuration]?.placements[member.id] = nil
        before.workspaces.append(
            Workspace(
                id: WorkspaceID(rawValue: 2), number: 2, name: "Music", members: [member.id: member],
                arrangements: [
                    configuration: Arrangement(
                        zoneLayouts: [main: thirds], placements: [member.id: .free(frame: notesFrame, display: main)])
                ]))
        before.desk = Desk(active: WorkspaceID(rawValue: 2), previous: WorkspaceID(rawValue: 1), view: .normal)
        before.windows[WindowKey(rawValue: 1)]?.visibility = .parked(lastShown: terminalFrame)

        let (state, effects) = relaunch(
            before,
            apps: [
                terminal(
                    [Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(12, notesFrame, title: "vim")],
                    processStart: 5_010),
                notes([Fixtures.window(21, notesFrame)]),
            ],
            bootSession: otherBoot)

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.bootSession == otherBoot)
        #expect(state.workspaces.map(\.id) == [WorkspaceID(rawValue: 1), WorkspaceID(rawValue: 2)])
        #expect(state.workspaces.map(\.number) == [1, 2])
        #expect(state.workspaces.map(\.name) == ["Workspace 1", "Music"])
        #expect(
            state.workspaces.map { $0.arrangements[configuration]?.zoneLayouts }
                == before.workspaces.map { $0.arrangements[configuration]?.zoneLayouts })
        #expect(state.desk == before.desk)

        #expect(Set(state.windows.keys) == [WindowKey(rawValue: 3), WindowKey(rawValue: 4), WindowKey(rawValue: 5)])
        #expect(state.windows.values.allSatisfy { $0.visibility != .parked(lastShown: terminalFrame) })
        #expect(state.workspaces[0].members.isEmpty)
        #expect(state.workspaces[0].arrangements[configuration]?.placements.isEmpty == true)
        #expect(state.workspaces[0].lastFocused == nil)
        #expect(Set(state.workspaces[1].members.values.compactMap(\.window)) == Set(state.windows.keys))
    }

    // MARK: Damaged and quit states

    @Test func `a persisted state without its active workspace launches as a first launch`() throws {
        var before = try persisted()
        before.workspaces = []
        let apps = [terminal([Fixtures.window(11, terminalFrame, title: "~")])]

        let (state, _) = relaunch(before, apps: apps)

        expectInvariantsHold(state)
        #expect(state == Fixtures.launchedState(apps: apps))
    }

    @Test func `quit sets the clean-shutdown flag and keeps everything else`() throws {
        let before = try persisted()
        var state = before

        let effects = state.handle(.quit)

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.cleanShutdown)
        state.cleanShutdown = false
        #expect(state == before)
    }

    @Test func `quit before the first launch changes nothing`() {
        var state = WorkspaceState()

        let effects = state.handle(.quit)

        #expect(effects == [])
        #expect(state == WorkspaceState())
    }
}
