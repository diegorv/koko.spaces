import KokoCore
import Testing

/// At koko's launch, records that do not re-match become waiting places
/// (`.scratch/archived/apps-come-back/spec.md`, "Capture", "At koko's launch").
struct PlacesAtLaunchTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let vimFrame = Frame(x: 700, y: 300, width: 600, height: 400)
    private let notesFrame = Frame(x: 100, y: 100, width: 600, height: 400)
    private let safariFrame = Frame(x: 300, y: 200, width: 700, height: 500)
    private let otherBoot = BootSessionID(rawValue: 1_763_424_000_000_000)
    private let launchTime = Duration.seconds(1_000)

    private func member(_ rawValue: Int) -> MemberID { MemberID(rawValue: rawValue) }

    private func terminal(_ windows: [WindowCandidate], processStart: Double = 5_010) -> ObservedApp {
        var app = Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: windows)
        app.processStart = processStart
        return app
    }

    private var terminalWindows: [WindowCandidate] {
        [Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(12, vimFrame, title: "vim")]
    }

    private func notes(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: windows)
    }

    private var notesWindow: WindowCandidate { Fixtures.window(21, notesFrame, title: "Groceries") }

    private func safari(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 503, bundleID: "com.apple.Safari", windows: windows)
    }

    private var safariWindow: WindowCandidate { Fixtures.window(31, safariFrame, title: "Start") }

    private func relaunch(
        _ persisted: WorkspaceState, apps: [ObservedApp], alsoListed: [WindowListEntry] = [],
        bootSession: BootSessionID = Fixtures.bootSession
    ) -> WorkspaceState {
        var state = WorkspaceState()
        _ = state.handle(
            .launched(
                persisted: persisted,
                observation: Fixtures.observation(apps: apps, alsoListed: alsoListed, time: launchTime),
                bootSession: bootSession))
        expectInvariantsHold(state)
        return state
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

    private func remembered(_ state: WorkspaceState, _ member: MemberID) -> Placement? {
        state.workspaces[0].arrangements[state.currentConfiguration]?.remembered[member]
    }

    /// Terminal's windows 11 ("~", member 1) and 12 ("vim", member 2) and
    /// Notes' window 21 (member 3) in workspace 1, as koko wrote them.
    private func written() -> WorkspaceState {
        Fixtures.launchedState(apps: [terminal(terminalWindows), notes([notesWindow])])
    }

    // MARK: Records

    @Test func `after a reboot every record becomes a waiting place, even under a pid and start that run again`() {
        let before = written()

        let state = relaunch(before, apps: [terminal(terminalWindows), notes([notesWindow])], bootSession: otherBoot)

        #expect(state.waitingPlaces.map(\.member) == [member(1), member(2), member(3)])
        #expect(state.waitingPlaces.allSatisfy { !$0.isProvisional })
        #expect(state.waitingPlaces.map(\.title) == ["~", "vim", "Groceries"])
        #expect(state.waitingPlaces.map(\.frame) == [terminalFrame, vimFrame, notesFrame])
        for id in [1, 2, 3] {
            #expect(
                remembered(state, member(id))
                    == before.workspaces[0].arrangements[before.currentConfiguration]?.placements[member(id)])
        }
        // The launch observation's windows still join, under new member ids.
        #expect(Set(state.workspaces[0].members.keys) == [member(4), member(5), member(6)])
        #expect(state.windows.count == 3)
    }

    @Test(arguments: [5_010.6, 0])
    func `in the same boot a record whose process is gone becomes a waiting place`(start: Double) {
        let before = written()

        // The restarted Terminal lists no window yet, so nothing fills the places.
        let state = relaunch(before, apps: [terminal([], processStart: start), notes([notesWindow])])

        #expect(state.waitingPlaces.map(\.member) == [member(1), member(2)])
        #expect(state.waitingPlaces.allSatisfy { !$0.isProvisional })
        #expect(state.workspaces[0].members[member(3)] != nil)
        #expect(remembered(state, member(1)) != nil)
    }

    @Test func `in the same boot a record of an app that quit while the session was locked becomes a waiting place`() {
        var before = written()
        // koko saw the quit only locked, so it wrote the windows as they were.
        _ = before.handle(.observed(Fixtures.observation(apps: [notes([notesWindow])], isSessionLocked: true)))

        let state = relaunch(before, apps: [notes([notesWindow])])

        #expect(state.waitingPlaces.map(\.member) == [member(1), member(2)])
        #expect(state.placeClock.validUntil[member(1)] == launchTime + .seconds(600))
    }

    @Test func `in the same boot a record whose process runs without listing its window is forgotten`() {
        let before = written()

        let state = relaunch(before, apps: [terminal([Fixtures.window(11, terminalFrame)]), notes([notesWindow])])

        #expect(state.waitingPlaces.isEmpty)
        #expect(!isKnown(state, member(2)))
        #expect(state.workspaces[0].members[member(1)] != nil)
    }

    @Test(arguments: [true, false])
    func `a record of an app with no bundle id is forgotten`(isSameBoot: Bool) {
        let nameless = Fixtures.app(pid: 504, bundleID: "", windows: [safariWindow])
        let before = Fixtures.launchedState(apps: [nameless])

        let state = relaunch(before, apps: [], bootSession: isSameBoot ? Fixtures.bootSession : otherBoot)

        #expect(state.waitingPlaces.isEmpty)
        #expect(!isKnown(state, member(1)))
    }

    // MARK: Provisional places on disk

    /// `written()` with window 12 closed while Terminal ran (a provisional
    /// place for member 2) and Safari's window 31 (member 4) left behind
    /// by Safari's quit (a waiting place).
    private func writtenWithPlaces() throws -> WorkspaceState {
        var state = Fixtures.launchedState(apps: [
            terminal(terminalWindows), notes([notesWindow]), safari([safariWindow]),
        ])
        _ = state.handle(
            .observed(
                Fixtures.observation(
                    apps: [terminal([Fixtures.window(11, terminalFrame, title: "~")]), notes([notesWindow])],
                    time: .seconds(5))))
        expectInvariantsHold(state)
        try #require(state.waitingPlaces.map(\.member) == [member(2), member(4)])
        try #require(state.waitingPlaces.map(\.isProvisional) == [true, false])
        return try RuntimeStateCodec.decode(RuntimeStateCodec.encode(state))
    }

    @Test func `after a reboot every provisional place on disk becomes waiting, even when its pid and start run`()
        throws
    {
        let before = try writtenWithPlaces()

        let state = relaunch(
            before, apps: [terminal([Fixtures.window(11, terminalFrame)]), notes([notesWindow])], bootSession: otherBoot
        )

        let provisional = state.waitingPlaces.first { $0.member == member(2) }
        #expect(provisional?.isProvisional == false)
        #expect(state.waitingPlaces.allSatisfy { !$0.isProvisional })
        #expect(state.placeClock.closedAt.isEmpty)
    }

    @Test func `in the same boot a provisional place whose process is gone becomes waiting`() throws {
        let before = try writtenWithPlaces()

        let state = relaunch(before, apps: [notes([notesWindow])])

        #expect(state.waitingPlaces.first { $0.member == member(2) }?.isProvisional == false)
        #expect(remembered(state, member(2)) != nil)
    }

    @Test func `in the same boot a provisional place whose process runs is deleted with its remembered entries`() throws
    {
        let before = try writtenWithPlaces()

        let state = relaunch(before, apps: [terminal([Fixtures.window(11, terminalFrame)]), notes([notesWindow])])

        #expect(state.waitingPlaces.map(\.member) == [member(4)])
        #expect(!isKnown(state, member(2)))
        #expect(state.placeClock.validUntil.keys.map(\.self) == [member(4)])
    }

    // MARK: Validity

    @Test
    func
        `every place known at launch is kept 9 min 59 s after the launch observation and gone at 10 min 1 s`()
        throws
    {
        // On disk: waiting member 4; settled at launch: provisional member 2;
        // captured at the drop: member 1, whose Terminal is gone.
        let before = try writtenWithPlaces()
        var state = relaunch(before, apps: [notes([notesWindow])])
        #expect(
            state.waitingPlaces.map(\.member).sorted { $0.rawValue < $1.rawValue } == [member(1), member(2), member(4)])

        _ = state.handle(
            .observed(Fixtures.observation(apps: [notes([notesWindow])], time: launchTime + .seconds(599))))

        expectInvariantsHold(state)
        #expect(state.waitingPlaces.count == 3)

        _ = state.handle(
            .observed(Fixtures.observation(apps: [notes([notesWindow])], time: launchTime + .seconds(601))))

        expectInvariantsHold(state)
        #expect(state.waitingPlaces.isEmpty)
        #expect(!isKnown(state, member(1)))
        #expect(!isKnown(state, member(2)))
        #expect(!isKnown(state, member(4)))
    }
}
