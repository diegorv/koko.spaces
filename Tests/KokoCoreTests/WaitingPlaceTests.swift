import KokoCore
import Testing

/// A window whose app's process ends leaves a waiting place
/// (`.scratch/archived/apps-come-back/spec.md`, "Capture" and "Validity and expiry").
struct WaitingPlaceTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let vimFrame = Frame(x: 700, y: 300, width: 600, height: 400)
    private let notesFrame = Frame(x: 100, y: 100, width: 600, height: 400)
    private let main = Fixtures.mainDisplay.id
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)
    private let elsewhere = DisplayConfigurationID(rawValue: "elsewhere")

    private func member(_ rawValue: Int) -> MemberID { MemberID(rawValue: rawValue) }

    private func terminal(_ windows: [WindowCandidate], processStart: Double = 5_010) -> ObservedApp {
        var app = Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: windows)
        app.processStart = processStart
        return app
    }

    private var terminalWindows: [WindowCandidate] {
        [Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(12, vimFrame, title: "vim")]
    }

    private var notes: ObservedApp {
        Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, notesFrame)])
    }

    private func run(_ state: inout WorkspaceState, _ events: [Event]) {
        for event in events {
            _ = state.handle(event)
            expectInvariantsHold(state)
        }
    }

    /// Whether any arrangement of any workspace, in any variant and
    /// configuration, places or remembers `member`.
    private func isKnown(_ state: WorkspaceState, _ member: MemberID) -> Bool {
        state.workspaces.contains { workspace in
            workspace.variants.contains { variant in
                variant.arrangements.values.contains { $0.placements[member] != nil || $0.remembered[member] != nil }
            }
        }
    }

    /// Workspace 1 holding Terminal's windows 11 ("~", member 1) and 12
    /// ("vim", member 2), parked, with a second variant and a second
    /// configuration placing both, window 11 focused before the switch.
    /// Workspace 2 is shown, holds Notes' window 21 (member 3) and remembers
    /// member 1 from a crossing.
    private func desk() throws -> WorkspaceState {
        var state = Fixtures.launchedState(apps: [terminal(terminalWindows)])
        run(&state, [.activated(pid: 501, focusedWindow: 11)])
        let configuration = state.currentConfiguration
        let free = Arrangement(
            zoneLayout: nil,
            placements: [
                member(1): .free(frame: terminalFrame, display: main), member(2): .free(frame: vimFrame, display: main),
            ])
        state.workspaces[0].arrangements[elsewhere] = free
        state.workspaces[0].variants.append(Variant(name: "stacked", arrangements: state.workspaces[0].arrangements))
        run(
            &state,
            [
                .createWorkspace(name: "Notes", display: main),
                .observed(Fixtures.observation(apps: [terminal([]), notes], alsoListed: listedParked())),
                .activated(pid: 502, focusedWindow: 21),
            ])
        state.workspaces[1].arrangements[configuration]?.remembered[member(1)] = .free(
            frame: terminalFrame, display: main)
        expectInvariantsHold(state)
        try #require(state.workspaces.map(\.id) == [workspace1, workspace2])
        try #require(state.desk.shown[main] == workspace2)
        try #require(state.focusHistory.contains(member(1)))
        try #require(state.workspaces[0].lastFocused == member(1))
        return state
    }

    /// Terminal's windows 11 and 12 as CoreGraphics lists them while parked.
    private func listedParked() -> [WindowListEntry] {
        [Fixtures.listed(11, pid: 501, bounds: terminalFrame), Fixtures.listed(12, pid: 501, bounds: vimFrame)]
    }

    // MARK: Capture

    @Test
    func
        `an app that quits leaves a waiting place per window with its placements in the owner's remembered and no effect`()
        throws
    {
        var state = try desk()
        let before = state

        let effects = state.handle(
            .observed(Fixtures.observation(apps: [notes], time: .seconds(42))))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(
            state.waitingPlaces == [
                WaitingPlace(
                    member: member(1), bundleID: BundleID(rawValue: "com.apple.Terminal"), workspace: workspace1,
                    pid: 501, processStart: 5_010, frame: terminalFrame, display: main, title: "~",
                    isProvisional: false),
                WaitingPlace(
                    member: member(2), bundleID: BundleID(rawValue: "com.apple.Terminal"), workspace: workspace1,
                    pid: 501, processStart: 5_010, frame: vimFrame, display: main, title: "vim",
                    isProvisional: false),
            ])
        #expect(state.windows.values.map(\.binding.pid) == [502])
        #expect(state.workspaces[0].members.isEmpty)
        #expect(state.workspaces[0].lastFocused == nil)
        #expect(!state.focusHistory.contains(member(1)))
        #expect(!state.focusHistory.contains(member(2)))
        #expect(
            state.workspaces[1].variants.allSatisfy { variant in
                variant.arrangements.values.allSatisfy { $0.remembered[member(1)] == nil }
            })
        let owner = state.workspaces[0]
        for (index, variant) in owner.variants.enumerated() {
            for (configuration, arrangement) in variant.arrangements {
                let placed = before.workspaces[0].variants[index].arrangements[configuration]?.placements
                #expect(arrangement.placements.isEmpty)
                #expect(arrangement.remembered[member(1)] == placed?[member(1)])
                #expect(arrangement.remembered[member(2)] == placed?[member(2)])
                #expect(arrangement.remembered[member(1)] != nil)
            }
        }
        #expect(owner.variants.count == 2)
        #expect(owner.variants.allSatisfy { $0.arrangements[elsewhere] != nil })
        #expect(state.placeClock.validUntil == [member(1): .seconds(642), member(2): .seconds(642)])
        #expect(state.placeClock.closedAt.isEmpty)
    }

    @Test(arguments: [5_010.6, 5_009.4, 0])
    func `a window gone under its pid seen with another process start leaves a waiting place`(start: Double) {
        var state = Fixtures.launchedState(apps: [terminal(terminalWindows)])

        _ = state.handle(
            .observed(Fixtures.observation(apps: [terminal([], processStart: start)], time: .seconds(1))))

        expectInvariantsHold(state)
        #expect(state.windows.isEmpty)
        #expect(state.waitingPlaces.map(\.member) == [member(1), member(2)])
        #expect(state.waitingPlaces.allSatisfy { !$0.isProvisional })
        #expect(state.placeClock.validUntil[member(1)] == .seconds(601))
    }

    // MARK: No place

    @Test func `a window of an app with an empty bundle id is forgotten and leaves no place`() {
        let nameless = Fixtures.app(pid: 503, bundleID: "", windows: [Fixtures.window(31, notesFrame)])
        var state = Fixtures.launchedState(apps: [terminal(terminalWindows), nameless])

        _ = state.handle(.observed(Fixtures.observation(apps: [terminal(terminalWindows)])))

        expectInvariantsHold(state)
        #expect(state.windows.count == 2)
        #expect(state.waitingPlaces.isEmpty)
        #expect(!isKnown(state, member(3)))
    }

    @Test func `a native-tab swap re-binds its window and leaves no place`() {
        var state = Fixtures.launchedState(apps: [terminal(terminalWindows)])

        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(13, vimFrame)])
                ])))

        expectInvariantsHold(state)
        #expect(state.waitingPlaces.isEmpty)
        #expect(state.windows[WindowKey(rawValue: 2)]?.binding.windowID == 13)
    }

    @Test func `a quit seen while the session is locked is captured at the first unlocked observation`() {
        var state = Fixtures.launchedState(apps: [terminal(terminalWindows), notes])
        let before = state

        _ = state.handle(.observed(Fixtures.observation(apps: [notes], isSessionLocked: true, time: .seconds(5))))

        #expect(state == before)

        _ = state.handle(.observed(Fixtures.observation(apps: [notes], time: .seconds(9))))

        expectInvariantsHold(state)
        #expect(state.waitingPlaces.map(\.member) == [member(1), member(2)])
        #expect(state.placeClock.validUntil[member(1)] == .seconds(609))
    }

    @Test(arguments: [true, false])
    func `a locked or display-less observation neither expires nor captures`(isLocked: Bool) {
        var state = Fixtures.launchedState(apps: [terminal(terminalWindows), notes])
        _ = state.handle(.observed(Fixtures.observation(apps: [notes], time: .seconds(10))))
        let before = state
        var ignored = Fixtures.observation(apps: [], isSessionLocked: isLocked, time: .seconds(700))
        if !isLocked { ignored.displays = [] }

        _ = state.handle(.observed(ignored))

        #expect(state == before)
        #expect(state.waitingPlaces.count == 2)

        _ = state.handle(.observed(Fixtures.observation(apps: [], time: .seconds(701))))

        expectInvariantsHold(state)
        #expect(state.waitingPlaces.map(\.member) == [member(3)])
    }

    // MARK: Expiry

    @Test func `a place is kept 9 min 59 s after its quit and deleted by the first observation 10 min after it`() {
        var state = Fixtures.launchedState(apps: [terminal(terminalWindows), notes])
        _ = state.handle(.observed(Fixtures.observation(apps: [notes], time: .seconds(10))))

        _ = state.handle(.observed(Fixtures.observation(apps: [notes], time: .seconds(10 + 599))))

        expectInvariantsHold(state)
        #expect(state.waitingPlaces.count == 2)
        #expect(isKnown(state, member(1)))

        _ = state.handle(.observed(Fixtures.observation(apps: [notes], time: .seconds(10 + 600))))

        expectInvariantsHold(state)
        #expect(state.waitingPlaces.isEmpty)
        #expect(state.placeClock == PlaceClock())
        #expect(!isKnown(state, member(1)))
        #expect(!isKnown(state, member(2)))
    }

    @Test func `a place loaded by relaunch is valid until 10 min after the launch observation whatever it had before`()
    {
        var persisted = Fixtures.launchedState(apps: [terminal(terminalWindows), notes])
        _ = persisted.handle(.observed(Fixtures.observation(apps: [notes], time: .seconds(10))))
        var state = WorkspaceState()

        _ = state.handle(
            .launched(
                persisted: persisted, observation: Fixtures.observation(apps: [notes], time: .seconds(5_000)),
                bootSession: Fixtures.bootSession))

        expectInvariantsHold(state)
        #expect(state.placeClock.validUntil == [member(1): .seconds(5_600), member(2): .seconds(5_600)])
        _ = state.handle(.observed(Fixtures.observation(apps: [notes], time: .seconds(5_599))))
        #expect(state.waitingPlaces.count == 2)
        _ = state.handle(.observed(Fixtures.observation(apps: [notes], time: .seconds(5_600))))
        expectInvariantsHold(state)
        #expect(state.waitingPlaces.isEmpty)
        #expect(!isKnown(state, member(1)))
    }

    // MARK: Workspaces that go

    @Test func `deleting a workspace drops its places and every remembered entry for them, and its members move`()
        throws
    {
        var state = try desk()
        let safari = Fixtures.app(
            pid: 503, bundleID: "com.apple.Safari", windows: [Fixtures.window(31, terminalFrame)])
        run(
            &state,
            [
                .switchToNumber(1, display: main),
                .observed(Fixtures.observation(apps: [terminal(terminalWindows), notes, safari])),
                .observed(Fixtures.observation(apps: [notes, safari], time: .seconds(3))),
            ])
        try #require(state.waitingPlaces.map(\.member) == [member(1), member(2)])
        let safariMember = try #require(state.workspaces[0].members.keys.first)

        run(&state, [.delete(workspace1, display: main)])

        #expect(state.workspaces.map(\.id) == [workspace2])
        #expect(state.waitingPlaces.isEmpty)
        #expect(state.placeClock == PlaceClock())
        #expect(!isKnown(state, member(1)))
        #expect(!isKnown(state, member(2)))
        #expect(state.workspaces[0].members[safariMember] != nil)
    }

    @Test func `cancelling a new workspace's name prompt drops the places of its windows whose app quit`() throws {
        var state = Fixtures.launchedState(apps: [terminal(terminalWindows)])
        let safari = Fixtures.app(
            pid: 503, bundleID: "com.apple.Safari", windows: [Fixtures.window(31, terminalFrame)])
        run(
            &state,
            [
                .newWorkspace,
                .observed(
                    Fixtures.observation(apps: [terminal([]), notes, safari], alsoListed: listedParked())),
                .observed(
                    Fixtures.observation(apps: [terminal([]), notes], alsoListed: listedParked(), time: .seconds(2))),
            ])
        let created = try #require(state.namePrompt)
        try #require(state.waitingPlaces.map(\.workspace) == [created])
        let place = try #require(state.waitingPlaces.first?.member)
        let notesMember = try #require(state.workspaces.first { $0.id == created }?.members.keys.first)

        run(&state, [.cancelNewWorkspace])

        #expect(!state.workspaces.contains { $0.id == created })
        #expect(state.waitingPlaces.isEmpty)
        #expect(!isKnown(state, place))
        #expect(state.workspaces[0].members[notesMember] != nil)
    }

    // MARK: Settings

    /// A launched state whose `setWaitingPlaceSettings` came before the
    /// launch: 120 s of validity and a 5 s provisional window.
    private func launchedWithShortTimes(apps: [ObservedApp]) -> WorkspaceState {
        var state = WorkspaceState()
        _ = state.handle(
            .setWaitingPlaceSettings(WaitingPlaceSettings(waitingPlaceSeconds: 120, provisionalPlaceSeconds: 5)))
        _ = state.handle(Fixtures.firstLaunch(apps: apps))
        return state
    }

    @Test func `with a 120 s validity a place is kept 119 s after its quit and deleted at 120 s`() {
        var state = launchedWithShortTimes(apps: [terminal(terminalWindows), notes])
        #expect(state.waitingPlaceSettings.validity == .seconds(120))
        _ = state.handle(.observed(Fixtures.observation(apps: [notes], time: .seconds(10))))

        _ = state.handle(.observed(Fixtures.observation(apps: [notes], time: .seconds(129))))
        #expect(state.waitingPlaces.count == 2)

        _ = state.handle(.observed(Fixtures.observation(apps: [notes], time: .seconds(130))))
        expectInvariantsHold(state)
        #expect(state.waitingPlaces.isEmpty)
    }

    /// Expiry runs before capture, so a place is never expired by the
    /// observation that captured it.
    @Test func `with a 0 s validity a place outlives the observation of its quit and is deleted at the next`() {
        var state = WorkspaceState()
        _ = state.handle(
            .setWaitingPlaceSettings(WaitingPlaceSettings(waitingPlaceSeconds: 0, provisionalPlaceSeconds: 5)))
        _ = state.handle(Fixtures.firstLaunch(apps: [terminal(terminalWindows), notes]))

        _ = state.handle(.observed(Fixtures.observation(apps: [notes], time: .seconds(10))))

        expectInvariantsHold(state)
        #expect(state.waitingPlaces.map(\.member) == [member(1), member(2)])
        #expect(isKnown(state, member(1)))

        _ = state.handle(.observed(Fixtures.observation(apps: [notes], time: .milliseconds(10_001))))

        expectInvariantsHold(state)
        #expect(state.waitingPlaces.isEmpty)
        #expect(!isKnown(state, member(1)))
    }

    @Test func `with a 5 s provisional window a provisional place whose process runs is deleted at 5.1 s`() {
        var state = launchedWithShortTimes(apps: [terminal(terminalWindows)])
        let closed = [Fixtures.window(11, terminalFrame, title: "~")]
        _ = state.handle(.observed(Fixtures.observation(apps: [terminal(closed)], time: .seconds(10))))
        #expect(state.waitingPlaces.map(\.isProvisional) == [true])

        _ = state.handle(.observed(Fixtures.observation(apps: [terminal(closed)], time: .seconds(15))))
        #expect(state.waitingPlaces.count == 1)

        _ = state.handle(.observed(Fixtures.observation(apps: [terminal(closed)], time: .milliseconds(15_100))))
        expectInvariantsHold(state)
        #expect(state.waitingPlaces.isEmpty)
        #expect(!isKnown(state, member(2)))
    }

    @Test func `with a 120 s validity a place known at launch is gone 120 s after the launch observation`() {
        var persisted = Fixtures.launchedState(apps: [terminal(terminalWindows), notes])
        _ = persisted.handle(.observed(Fixtures.observation(apps: [notes], time: .seconds(10))))
        var state = WorkspaceState()
        _ = state.handle(
            .setWaitingPlaceSettings(WaitingPlaceSettings(waitingPlaceSeconds: 120, provisionalPlaceSeconds: 5)))

        _ = state.handle(
            .launched(
                persisted: persisted, observation: Fixtures.observation(apps: [notes], time: .seconds(1_000)),
                bootSession: Fixtures.bootSession))

        #expect(state.waitingPlaceSettings.validity == .seconds(120))
        _ = state.handle(.observed(Fixtures.observation(apps: [notes], time: .seconds(1_119))))
        #expect(state.waitingPlaces.count == 2)
        _ = state.handle(.observed(Fixtures.observation(apps: [notes], time: .seconds(1_120))))
        expectInvariantsHold(state)
        #expect(state.waitingPlaces.isEmpty)
    }

    @Test func `the waiting place settings are no part of the runtime state`() {
        let state = Fixtures.launchedState(apps: [terminal(terminalWindows)])
        var other = state
        _ = other.handle(
            .setWaitingPlaceSettings(WaitingPlaceSettings(waitingPlaceSeconds: 120, provisionalPlaceSeconds: 5)))

        #expect(other != state)
        #expect(state.runtimeStateChange(to: other) == .none)
    }
}
