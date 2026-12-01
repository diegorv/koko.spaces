import CoreGraphics
import KokoCore
import Testing

/// At koko's launch the windows of the launch observation fill the waiting
/// places their apps left (`.scratch/apps-come-back/spec.md`, "The fill
/// gate", "The match", "Where a filled window goes", "Launch path").
struct FillAtLaunchTests {
    private let chromeID = "com.google.Chrome"
    private var chrome: BundleID { BundleID(rawValue: chromeID) }
    private let main = Fixtures.mainDisplay.id
    private let otherBoot = BootSessionID(rawValue: 1_763_424_000_000_000)
    private let launchTime = Duration.seconds(1_000)
    /// The halves of the main display's visible frame.
    private let leftHalf = Frame(x: 0, y: 33, width: 756, height: 949)
    private let rightHalf = Frame(x: 756, y: 33, width: 756, height: 949)

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }
    private func member(_ rawValue: Int) -> MemberID { MemberID(rawValue: rawValue) }
    private func workspace(_ rawValue: Int) -> WorkspaceID { WorkspaceID(rawValue: rawValue) }

    /// Chrome as pid `pid` with its start `pid × 10`, unless `processStart`
    /// says otherwise.
    private func chromeApp(_ windows: [WindowCandidate], pid: Int32 = 701, processStart: Double? = nil)
        -> ObservedApp
    {
        var app = Fixtures.app(pid: pid, bundleID: chromeID, windows: windows, name: "Chrome")
        if let processStart { app.processStart = processStart }
        return app
    }

    private func notesApp(_ windows: [WindowCandidate], pid: Int32 = 502) -> ObservedApp {
        Fixtures.app(pid: pid, bundleID: "com.apple.Notes", windows: windows, name: "Notes")
    }

    private func relaunch(
        _ persisted: WorkspaceState, apps: [ObservedApp], alsoListed: [WindowListEntry] = [],
        displays: [Display] = [Fixtures.mainDisplay], bootSession: BootSessionID? = nil,
        settings: WaitingPlaceSettings? = nil
    ) -> (state: WorkspaceState, effects: [Effect]) {
        var state = WorkspaceState()
        if let settings { _ = state.handle(.setWaitingPlaceSettings(settings)) }
        let effects = state.handle(
            .launched(
                persisted: persisted,
                observation: Fixtures.observation(
                    displays: displays, apps: apps, alsoListed: alsoListed, time: launchTime),
                bootSession: bootSession ?? otherBoot))
        expectInvariantsHold(state)
        return (state, effects)
    }

    /// Where a member's window is: its workspace and its CoreGraphics window id.
    private struct Filled: Equatable {
        let workspace: WorkspaceID
        let windowID: UInt32

        init(_ workspace: WorkspaceID, _ windowID: UInt32) {
            self.workspace = workspace
            self.windowID = windowID
        }
    }

    /// The workspace that has `member` as a member, and the CoreGraphics
    /// window id of its window.
    private func filled(_ state: WorkspaceState, _ member: MemberID) -> Filled? {
        for workspace in state.workspaces {
            guard let key = workspace.members[member]?.window, let window = state.windows[key] else { continue }
            return Filled(workspace.id, window.binding.windowID)
        }
        return nil
    }

    private func restoreCount(_ effects: [Effect], of key: WindowKey) -> Int {
        effects.count(where: { if case .restore(key, _, _) = $0 { true } else { false } })
    }

    private func announces(_ effects: [Effect]) -> [String] {
        effects.compactMap { if case .announce(let line) = $0 { line } else { nil } }
    }

    /// Chrome's windows (pid 601, keys and members 1, 2, … in order) in
    /// workspace 1 on the main display, as a first launch leaves them. With
    /// `hidden`, workspace 2 is added and shown, so workspace 1 and its
    /// windows are hidden and parked.
    private func chromeDesk(_ windows: [WindowCandidate], hidden: Bool = false) throws -> WorkspaceState {
        var state = Fixtures.launchedState(apps: [chromeApp(windows, pid: 601)])
        if hidden {
            _ = state.handle(.newWorkspace)
            _ = state.handle(.switchTo(workspace(2)))
            try #require(state.desk.shown[main] == workspace(2))
            try #require(state.namePrompt == nil)
        }
        expectInvariantsHold(state)
        return state
    }

    // MARK: - The three Chromes

    private var macBook: Display { Fixtures.arrangementA[0] }
    private var external: Display { Fixtures.arrangementA[1] }
    /// Zone 1 of Halves in the AW2724HF's visible frame.
    private let externalLeftHalf = Frame(x: -242, y: -1050, width: 960, height: 1050)
    private let hiddenFrame = Frame(x: 300, y: -900, width: 800, height: 600)
    private let builtInFrame = Frame(x: 100, y: 100, width: 900, height: 600)

    /// The owner's desk on arrangement A, as koko wrote it: Chrome's window
    /// 61 (key and member 1) in zone 1 of workspace 1 on the AW2724HF,
    /// window 62 (key and member 2) parked in hidden workspace 3, last shown
    /// on the AW2724HF, and window 63 (key and member 3) free in workspace 5
    /// on the built-in display.
    private func threeChromes() -> WorkspaceState {
        let configuration = DisplayConfigurationID(displays: Fixtures.arrangementA.map(\.id))
        let halves = ZoneLayout(zones: [
            Zone(id: ZoneID(rawValue: 1), rect: ZoneRect(0, 0, 0.5, 1)),
            Zone(id: ZoneID(rawValue: 2), rect: ZoneRect(0.5, 0, 0.5, 1)),
        ])
        func chromeMember(_ id: Int) -> [MemberID: Member] {
            [member(id): Member(id: member(id), app: chrome, window: key(id), fingerprint: nil)]
        }
        func tracked(_ id: Int, title: String, display: Display, visibility: Visibility) -> TrackedWindow {
            TrackedWindow(
                key: key(id), binding: LiveBinding(pid: 601, processStart: 6_010, windowID: UInt32(60 + id)),
                fingerprint: Fingerprint(app: chrome, title: title), display: display.id, visibility: visibility,
                isLeftAlone: false)
        }
        var state = WorkspaceState()
        state.bootSession = Fixtures.bootSession
        state.displays = Fixtures.arrangementA
        state.workspaces = [
            Workspace(
                id: workspace(1), number: 1, name: "Workspace 1", members: chromeMember(1),
                arrangements: [
                    configuration: Arrangement(
                        zoneLayout: halves,
                        placements: [member(1): .zone(id: ZoneID(rawValue: 1), display: external.id)])
                ]),
            Workspace(
                id: workspace(2), number: 3, name: "Workspace 3", members: chromeMember(2),
                arrangements: [
                    configuration: Arrangement(
                        zoneLayout: nil, placements: [member(2): .free(frame: hiddenFrame, display: external.id)])
                ]),
            Workspace(
                id: workspace(3), number: 5, name: "Workspace 5", members: chromeMember(3),
                arrangements: [
                    configuration: Arrangement(
                        zoneLayout: nil, placements: [member(3): .free(frame: builtInFrame, display: macBook.id)])
                ]),
        ]
        state.desk = Desk(shown: [external.id: workspace(1), macBook.id: workspace(3)], view: .normal)
        state.windows = [
            key(1): tracked(1, title: "Docs", display: external, visibility: .shown(frame: externalLeftHalf)),
            key(2): tracked(2, title: "News", display: external, visibility: .parked(lastShown: hiddenFrame)),
            key(3): tracked(3, title: "Mail", display: macBook, visibility: .shown(frame: builtInFrame)),
        ]
        for _ in 1...3 {
            _ = state.nextIDs.mintWorkspaceID()
            _ = state.nextIDs.mintMemberID()
            _ = state.nextIDs.mintWindowKey()
        }
        _ = state.nextIDs.mintZoneID()
        _ = state.nextIDs.mintZoneID()
        expectInvariantsHold(state)
        return state
    }

    @Test
    func
        `after a reboot the three Chromes go back to workspaces 1, 3 and 5: the zone, the park and the built-in display`()
    {
        // Observed out of member order: the pairs, not the observation, give the keys.
        let (state, effects) = relaunch(
            threeChromes(),
            apps: [
                chromeApp([
                    Fixtures.window(93, builtInFrame, title: "Mail"),
                    Fixtures.window(91, externalLeftHalf, title: "Docs"),
                    Fixtures.window(92, hiddenFrame, title: "News"),
                ])
            ],
            displays: Fixtures.arrangementA)

        #expect(filled(state, member(1))?.workspace == workspace(1))
        #expect(filled(state, member(2))?.workspace == workspace(2))
        #expect(filled(state, member(3))?.workspace == workspace(3))
        #expect(
            state.workspaces.map { $0.members.mapValues(\.window) } == [
                [member(1): key(4)], [member(2): key(5)], [member(3): key(6)],
            ])
        #expect(state.windows[key(4)]?.binding == LiveBinding(pid: 701, processStart: 7_010, windowID: 91))
        #expect(state.windows[key(4)]?.visibility == .shown(frame: externalLeftHalf))
        #expect(state.windows[key(4)]?.display == external.id)
        #expect(state.windows[key(5)]?.visibility == .parked(lastShown: hiddenFrame))
        #expect(state.windows[key(6)]?.visibility == .shown(frame: builtInFrame))
        #expect(state.windows[key(6)]?.display == macBook.id)
        #expect(state.waitingPlaces.isEmpty)
        #expect(state.placeClock.validUntil.isEmpty)
        #expect(
            state.workspaces[0].arrangements[state.currentConfiguration]?.placements[member(1)]
                == .zone(id: ZoneID(rawValue: 1), display: external.id))
        #expect(state.restoreBursts.startedAt[RestoreBursts.Key(pid: 701, processStart: 7_010)] == launchTime)
        let parkPoint = TwoDisplayDesk.parkPoint(on: external, app: chromeID, width: hiddenFrame.width)
        #expect(
            effects == [
                .restore(
                    window: key(6), binding: LiveBinding(pid: 701, processStart: 7_010, windowID: 93),
                    frame: builtInFrame),
                .restore(
                    window: key(4), binding: LiveBinding(pid: 701, processStart: 7_010, windowID: 91),
                    frame: externalLeftHalf),
                .park(
                    window: key(5), binding: LiveBinding(pid: 701, processStart: 7_010, windowID: 92),
                    position: parkPoint),
                .announce("Chrome → Workspace 1, Chrome → Workspace 3 (hidden), Chrome → Workspace 5"),
            ])
    }

    @Test
    func `a window that opens on the AW2724HF for a place the MacBook shows is restored there and takes the MacBook`() {
        let opened = Frame(x: 200, y: -800, width: builtInFrame.width, height: builtInFrame.height)

        let (state, effects) = relaunch(
            threeChromes(), apps: [chromeApp([Fixtures.window(94, opened)])], displays: Fixtures.arrangementA)

        #expect(filled(state, member(3)) == Filled(workspace(3), 94))
        #expect(state.windows[key(4)]?.display == macBook.id)
        #expect(state.windows[key(4)]?.visibility == .shown(frame: builtInFrame))
        #expect(restoreCount(effects, of: key(4)) == 1)
        #expect(
            effects.contains(
                .restore(
                    window: key(4), binding: LiveBinding(pid: 701, processStart: 7_010, windowID: 94),
                    frame: builtInFrame)))
        #expect(state.waitingPlaces.map(\.member) == [member(1), member(2)])
    }

    @Test func `a window that opens on the AW2724HF for a hidden place is parked on the AW2724HF`() {
        let opened = Frame(x: 200, y: -800, width: hiddenFrame.width, height: hiddenFrame.height)

        let (state, effects) = relaunch(
            threeChromes(), apps: [chromeApp([Fixtures.window(95, opened)])], displays: Fixtures.arrangementA)

        #expect(filled(state, member(2)) == Filled(workspace(2), 95))
        #expect(state.windows[key(4)]?.display == external.id)
        #expect(state.windows[key(4)]?.visibility == .parked(lastShown: opened))
        let parkPoint = TwoDisplayDesk.parkPoint(on: external, app: chromeID, width: opened.width)
        #expect(
            effects == [
                .park(
                    window: key(4), binding: LiveBinding(pid: 701, processStart: 7_010, windowID: 95),
                    position: parkPoint),
                .announce("Chrome → Workspace 3 (hidden)"),
            ])
    }

    // MARK: - The match

    /// Places: "Docs" (member 1) at (40, 60, 800, 500), "Mail" (member 2) at
    /// (600, 300, 800, 500) and "News" (member 3) at (300, 200, 600, 400).
    private var tieredPlaces: [WindowCandidate] {
        [
            Fixtures.window(61, Frame(x: 40, y: 60, width: 800, height: 500), title: "Docs"),
            Fixtures.window(62, Frame(x: 600, y: 300, width: 800, height: 500), title: "Mail"),
            Fixtures.window(63, Frame(x: 300, y: 200, width: 600, height: 400), title: "News"),
        ]
    }

    @Test(arguments: [
        // Within 8 pt of Mail's frame, with Docs' size and title: the frame wins.
        (Frame(x: 603, y: 305, width: 800, height: 500), "Docs", 2),
        // News' size within 8 pt, with Docs' title: the size wins.
        (Frame(x: 100, y: 500, width: 604, height: 396), "Docs", 3),
        // No frame or size, Mail's title: the title wins over the lower member id.
        (Frame(x: 100, y: 500, width: 700, height: 450), "Mail", 2),
        // Nothing else: the lowest member id.
        (Frame(x: 100, y: 500, width: 700, height: 450), "Other", 1),
        (Frame(x: 100, y: 500, width: 700, height: 450), "", 1),
    ])
    func `frame beats size, size beats title and title beats the lower member id`(
        frame: Frame, title: String, expected: Int
    ) throws {
        let (state, _) = relaunch(
            try chromeDesk(tieredPlaces), apps: [chromeApp([Fixtures.window(71, frame, title: title)])])

        #expect(filled(state, member(expected))?.windowID == 71)
        #expect(state.waitingPlaces.count == 2)
    }

    /// P5: Chrome quit before koko, so its two parked windows come back
    /// clamped to one frame, of their size.
    private let clamped = Frame(x: 700, y: 470, width: 800, height: 500)

    @Test func `two hidden places whose windows come back clamped to one frame are decided by title`() throws {
        let before = try chromeDesk(Array(tieredPlaces.prefix(2)), hidden: true)

        let (state, effects) = relaunch(
            before,
            apps: [
                chromeApp([Fixtures.window(71, clamped, title: "Mail"), Fixtures.window(72, clamped, title: "Docs")])
            ])

        #expect(filled(state, member(1))?.windowID == 72)
        #expect(filled(state, member(2))?.windowID == 71)
        // Docs' pair, member 1, is taken first, so its window gets the lower key.
        #expect(state.workspaces[0].members[member(1)]?.window == key(3))
        #expect(state.workspaces[0].members[member(2)]?.window == key(4))
        #expect(state.waitingPlaces.isEmpty)
        // Two fills in one hidden workspace give one entry.
        #expect(announces(effects) == ["Chrome → Workspace 1 (hidden)"])
    }

    @Test func `two hidden places whose windows come back untitled at one frame go by the lower member id`() throws {
        let before = try chromeDesk(Array(tieredPlaces.prefix(2)), hidden: true)

        let (state, _) = relaunch(
            before, apps: [chromeApp([Fixtures.window(71, clamped), Fixtures.window(72, clamped)])])

        #expect(filled(state, member(1))?.windowID == 71)
        #expect(filled(state, member(2))?.windowID == 72)
        #expect(state.windows.count == 2)
        #expect(state.waitingPlaces.isEmpty)
    }

    @Test
    func `an app with one place fills it at any frame, and a window beyond its places joins the active workspace`()
        throws
    {
        let before = try chromeDesk(
            [Fixtures.window(61, Frame(x: 40, y: 60, width: 800, height: 500), title: "Docs")], hidden: true)
        let far = Frame(x: 500, y: 300, width: 400, height: 300)

        let (state, _) = relaunch(
            before,
            apps: [
                chromeApp([Fixtures.window(71, far, title: "Other"), Fixtures.window(72, far, title: "Docs")])
            ])

        // Window 72 has the place's title, so its pair is taken first.
        #expect(filled(state, member(1)) == Filled(workspace(1), 72))
        let extra = try #require(state.windows.values.first { $0.binding.windowID == 71 })
        #expect(state.workspaces[1].members.values.map(\.window) == [extra.key])
        #expect(state.workspaces[1].members.keys.map(\.self) == [member(2)])
    }

    @Test(arguments: [(nil as Double?, UInt32(72)), (20, 71)])
    func `the fill frame tolerance decides whether a window 15 pt off the place's frame matches by frame`(
        tolerance: Double?, expected: UInt32
    ) throws {
        let before = try chromeDesk([
            Fixtures.window(61, Frame(x: 100, y: 100, width: 800, height: 500), title: "Inbox")
        ])

        let (state, _) = relaunch(
            before,
            apps: [
                chromeApp([
                    Fixtures.window(71, Frame(x: 115, y: 100, width: 800, height: 500)),
                    Fixtures.window(72, Frame(x: 600, y: 400, width: 800, height: 500), title: "Inbox"),
                ])
            ],
            settings: tolerance.map { WaitingPlaceSettings(frameTolerance: $0) })

        #expect(filled(state, member(1))?.windowID == expected)
    }

    // MARK: - The gate

    private let docsFrame = Frame(x: 40, y: 60, width: 800, height: 500)

    /// Chrome's window 61 "Docs" (member 1) in workspace 1.
    private func oneChrome() throws -> WorkspaceState {
        try chromeDesk([Fixtures.window(61, docsFrame, title: "Docs")])
    }

    @Test func `a window of the place's own process does not fill it, and nothing is announced`() throws {
        let (state, effects) = relaunch(
            try oneChrome(),
            apps: [chromeApp([Fixtures.window(61, docsFrame, title: "Docs")], pid: 601, processStart: 6_010.3)])

        #expect(state.waitingPlaces.map(\.member) == [member(1)])
        #expect(filled(state, member(2))?.windowID == 61)
        #expect(announces(effects).isEmpty)
    }

    @Test func `a window of another app does not fill the place`() throws {
        let (state, _) = relaunch(try oneChrome(), apps: [notesApp([Fixtures.window(21, docsFrame, title: "Docs")])])

        #expect(state.waitingPlaces.map(\.member) == [member(1)])
        #expect(filled(state, member(2))?.windowID == 21)
    }

    @Test func `a left-alone window does not fill the place`() throws {
        let (state, _) = relaunch(
            try oneChrome(), apps: [chromeApp([Fixtures.window(71, docsFrame, title: "Docs", isFullscreen: true)])])

        #expect(state.waitingPlaces.map(\.member) == [member(1)])
        #expect(filled(state, member(1)) == nil)
    }

    @Test func `a window of a process that does not answer at launch does not fill the place and starts no burst`()
        throws
    {
        var app = chromeApp([])
        app.answer = .notAnswering

        let (state, _) = relaunch(
            try oneChrome(), apps: [app], alsoListed: [Fixtures.listed(71, pid: 701, bounds: docsFrame)])

        #expect(state.waitingPlaces.map(\.member) == [member(1)])
        #expect(state.restoreBursts == RestoreBursts())
    }

    /// After a reboot under load an app can answer at koko's launch and show
    /// its first window more than a minute later (WhatsApp, 2026-12-01).
    @Test func `an app with no window at launch fills its place with its first window 90 s later`() throws {
        var (state, _) = relaunch(try oneChrome(), apps: [chromeApp([])])
        try #require(state.waitingPlaces.map(\.member) == [member(1)])

        _ = state.handle(
            .observed(
                Fixtures.observation(
                    apps: [chromeApp([Fixtures.window(71, docsFrame, title: "Docs")])],
                    time: launchTime + .seconds(90))))
        expectInvariantsHold(state)

        #expect(state.waitingPlaces.isEmpty)
        #expect(filled(state, member(1)) == Filled(workspace(1), 71))
    }

    /// A Finder or a start-minimized app whose window the owner opens long
    /// after login: it opens where the owner is, not in a hidden place.
    @Test func `an app with no window at launch does not fill with a first window more than 3 min later`() throws {
        var (state, _) = relaunch(try oneChrome(), apps: [chromeApp([])])

        _ = state.handle(
            .observed(
                Fixtures.observation(
                    apps: [chromeApp([Fixtures.window(71, docsFrame, title: "Docs")])],
                    time: launchTime + .seconds(181))))
        expectInvariantsHold(state)

        #expect(state.waitingPlaces.map(\.member) == [member(1)])
        #expect(filled(state, member(2))?.windowID == 71)
    }

    @Test
    func `a new window of a process with a record re-matched by live binding does not fill, and it gets no burst`()
        throws
    {
        // Chrome 555's window 55 (member 1) went with its process: a waiting
        // place. Chrome 601's window 61 (member 2) is still open.
        var before = Fixtures.launchedState(apps: [
            chromeApp([Fixtures.window(55, docsFrame, title: "Docs")], pid: 555),
            chromeApp([Fixtures.window(61, Frame(x: 600, y: 300, width: 800, height: 500))], pid: 601),
        ])
        _ = before.handle(
            .observed(
                Fixtures.observation(apps: [
                    chromeApp([Fixtures.window(61, Frame(x: 600, y: 300, width: 800, height: 500))], pid: 601)
                ])))
        try #require(before.waitingPlaces.map(\.member) == [member(1)])

        let (state, _) = relaunch(
            before,
            apps: [
                chromeApp(
                    [
                        Fixtures.window(61, Frame(x: 600, y: 300, width: 800, height: 500)),
                        Fixtures.window(62, docsFrame, title: "Docs"),
                    ], pid: 601)
            ],
            bootSession: Fixtures.bootSession)

        #expect(state.waitingPlaces.map(\.member) == [member(1)])
        #expect(filled(state, member(2))?.windowID == 61)
        #expect(filled(state, member(3))?.windowID == 62)
        #expect(state.restoreBursts == RestoreBursts(none: [RestoreBursts.Key(pid: 601, processStart: 6_010)]))
    }

    @Test
    func
        `a provisional place loaded in the same boot is never filled: its running process drops it before the fill`()
        throws
    {
        // Window 62 (member 2) closed while Chrome 601 ran: a provisional place.
        var before = try chromeDesk([
            Fixtures.window(61, docsFrame, title: "Docs"),
            Fixtures.window(62, Frame(x: 600, y: 300, width: 800, height: 500), title: "Mail"),
        ])
        _ = before.handle(
            .observed(
                Fixtures.observation(apps: [chromeApp([Fixtures.window(61, docsFrame, title: "Docs")], pid: 601)])))
        try #require(before.waitingPlaces.map(\.isProvisional) == [true])

        // Another Chrome process opens a window at the place's frame.
        let (state, _) = relaunch(
            before,
            apps: [
                chromeApp([Fixtures.window(61, docsFrame, title: "Docs")], pid: 601),
                chromeApp([Fixtures.window(72, Frame(x: 600, y: 300, width: 800, height: 500), title: "Mail")]),
            ],
            bootSession: Fixtures.bootSession)

        #expect(state.waitingPlaces.isEmpty)
        #expect(filled(state, member(2)) == nil)
        #expect(filled(state, member(3))?.windowID == 72)
    }

    @Test func `a launch observation taken after the displays changed while koko was stopped still fills`() throws {
        let (state, _) = relaunch(
            try oneChrome(), apps: [chromeApp([Fixtures.window(71, docsFrame, title: "Docs")])],
            displays: [Fixtures.mainDisplay, Fixtures.sideDisplay])

        #expect(filled(state, member(1)) == Filled(workspace(1), 71))
        #expect(state.waitingPlaces.isEmpty)
    }

    @Test func `a relaunch in build mode fills nothing`() throws {
        var before = try oneChrome()
        before.desk.view = .building
        before.desk.buildDisplay = main

        let (state, effects) = relaunch(before, apps: [chromeApp([Fixtures.window(71, docsFrame, title: "Docs")])])

        #expect(state.desk.view == .building)
        #expect(state.waitingPlaces.map(\.member) == [member(1)])
        #expect(filled(state, member(1)) == nil)
        #expect(announces(effects).isEmpty)
    }

    @Test func `after a relaunch a window of a new process fills the place while koko runs`() throws {
        var (state, _) = relaunch(try oneChrome(), apps: [])

        _ = state.handle(
            .observed(
                Fixtures.observation(
                    apps: [chromeApp([Fixtures.window(71, docsFrame, title: "Docs")], pid: 801)],
                    time: launchTime + .seconds(1))))

        expectInvariantsHold(state)
        #expect(state.waitingPlaces.isEmpty)
        #expect(filled(state, member(1)) == Filled(workspace(1), 71))
    }

    // MARK: - The same boot

    @Test func `in the same boot an app restarted while koko was stopped fills its places at launch`() throws {
        let before = Fixtures.launchedState(apps: [
            chromeApp([Fixtures.window(61, docsFrame, title: "Docs")], pid: 601),
            notesApp([Fixtures.window(21, Frame(x: 600, y: 300, width: 600, height: 400))]),
        ])

        let (state, effects) = relaunch(
            before,
            apps: [
                chromeApp([Fixtures.window(71, docsFrame, title: "Docs")]),
                notesApp([Fixtures.window(21, Frame(x: 600, y: 300, width: 600, height: 400))]),
            ],
            bootSession: Fixtures.bootSession)

        #expect(filled(state, member(1)) == Filled(workspace(1), 71))
        #expect(state.windows[key(2)] == before.windows[key(2)])
        #expect(state.restoreBursts.none == [RestoreBursts.Key(pid: 502, processStart: 5_020)])
        #expect(announces(effects) == ["Chrome → Workspace 1"])
    }

    @Test func `in the same boot a desk where every process is new fills every place, as after a logout`() {
        let notesFrame = Frame(x: 600, y: 300, width: 600, height: 400)
        let before = Fixtures.launchedState(apps: [
            chromeApp([Fixtures.window(61, docsFrame, title: "Docs")], pid: 601),
            notesApp([Fixtures.window(21, notesFrame)]),
        ])

        let (state, effects) = relaunch(
            before,
            apps: [
                chromeApp([Fixtures.window(71, docsFrame, title: "Docs")]),
                notesApp([Fixtures.window(81, notesFrame)], pid: 802),
            ],
            bootSession: Fixtures.bootSession)

        #expect(filled(state, member(1)) == Filled(workspace(1), 71))
        #expect(filled(state, member(2)) == Filled(workspace(1), 81))
        #expect(state.waitingPlaces.isEmpty)
        #expect(announces(effects) == ["Chrome → Workspace 1, Notes → Workspace 1"])
    }

    // MARK: - Placements

    @Test func `a filled window comes back with its placements in every variant and configuration`() throws {
        var before = try oneChrome()
        let configuration = before.currentConfiguration
        let layout = try #require(before.workspaces[0].arrangements[configuration]?.zoneLayout)
        let other = DisplayConfigurationID(displays: [main, Fixtures.sideDisplay.id])
        let sideFrame = Frame(x: 1_700, y: 100, width: 800, height: 500)
        before.workspaces[0].arrangements[configuration]?.placements[member(1)] = .zone(
            id: layout.zones[1].id, display: main)
        before.workspaces[0].arrangements[other] = Arrangement(
            zoneLayout: nil, placements: [member(1): .free(frame: sideFrame, display: Fixtures.sideDisplay.id)])
        before.workspaces[0].variants.append(
            Variant(
                name: "Variant 2",
                arrangements: [
                    configuration: Arrangement(
                        zoneLayout: layout, placements: [member(1): .zone(id: layout.zones[0].id, display: main)])
                ]))

        let (state, effects) = relaunch(before, apps: [chromeApp([Fixtures.window(71, docsFrame, title: "Docs")])])

        let variants = state.workspaces[0].variants
        #expect(
            variants[0].arrangements[configuration]?.placements[member(1)]
                == .zone(id: layout.zones[1].id, display: main))
        #expect(
            variants[0].arrangements[other]?.placements[member(1)]
                == .free(frame: sideFrame, display: Fixtures.sideDisplay.id))
        #expect(
            variants[1].arrangements[configuration]?.placements[member(1)]
                == .zone(id: layout.zones[0].id, display: main))
        #expect(variants.allSatisfy { $0.arrangements.values.allSatisfy(\.remembered.isEmpty) })
        #expect(state.windows[key(2)]?.visibility == .shown(frame: rightHalf))
        #expect(restoreCount(effects, of: key(2)) == 1)
    }

    @Test(arguments: [false, true])
    func `with no placement for the configuration, or one in a zone that is gone, the join's free placement stays`(
        zoneIsGone: Bool
    ) throws {
        var before = try oneChrome()
        let configuration = before.currentConfiguration
        before.workspaces[0].arrangements[configuration]?.placements[member(1)] =
            zoneIsGone ? .zone(id: ZoneID(rawValue: 99), display: main) : nil
        let opened = Frame(x: 300, y: 200, width: 800, height: 500)

        let (state, _) = relaunch(before, apps: [chromeApp([Fixtures.window(71, opened, title: "Docs")])])

        #expect(filled(state, member(1)) == Filled(workspace(1), 71))
        #expect(
            state.workspaces[0].arrangements[configuration]?.placements[member(1)]
                == .free(frame: opened, display: main))
        #expect(state.workspaces[0].arrangements[configuration]?.remembered.isEmpty == true)
    }

    @Test func `a window filled in a workspace its first-variant activation restores is restored once`() throws {
        var before = try oneChrome()
        let configuration = before.currentConfiguration
        let layout = try #require(before.workspaces[0].arrangements[configuration]?.zoneLayout)
        before.workspaces[0].arrangements[configuration]?.placements[member(1)] = .zone(
            id: layout.zones[1].id, display: main)
        before.workspaces[0].variants.append(
            Variant(
                name: "Variant 2",
                arrangements: [
                    configuration: Arrangement(
                        zoneLayout: layout, placements: [member(1): .zone(id: layout.zones[0].id, display: main)])
                ]))
        before.workspaces[0].activeVariant = 1

        let (state, effects) = relaunch(before, apps: [chromeApp([Fixtures.window(71, docsFrame, title: "Docs")])])

        #expect(state.workspaces[0].activeVariant == 0)
        #expect(restoreCount(effects, of: key(2)) == 1)
        #expect(state.windows[key(2)]?.visibility == .shown(frame: rightHalf))
    }

    @Test func `a window filled into an accordion zone takes the last edge`() throws {
        // Chrome's window 61 (member 1, key 1) and Notes' window 21 (member 2,
        // key 2) in zone 2, marked vertical.
        var before = Fixtures.launchedState(apps: [
            chromeApp([Fixtures.window(61, docsFrame, title: "Docs")], pid: 601),
            notesApp([Fixtures.window(21, Frame(x: 600, y: 300, width: 600, height: 400))]),
        ])
        let configuration = before.currentConfiguration
        var layout = try #require(before.workspaces[0].arrangements[configuration]?.zoneLayout)
        layout.zones[1].accordion = .vertical
        before.workspaces[0].arrangements[configuration]?.zoneLayout = layout
        for id in [1, 2] {
            before.workspaces[0].arrangements[configuration]?.placements[member(id)] = .zone(
                id: layout.zones[1].id, display: main)
        }

        let (state, effects) = relaunch(
            before,
            apps: [
                chromeApp([Fixtures.window(71, docsFrame, title: "Docs")]),
                notesApp([Fixtures.window(21, Frame(x: 600, y: 300, width: 600, height: 400))]),
            ],
            bootSession: Fixtures.bootSession)

        #expect(state.workspaces[0].members[member(1)]?.window == key(3))
        #expect(state.windows[key(2)]?.visibility == .shown(frame: Frame(x: 756, y: 33, width: 756, height: 919)))
        #expect(state.windows[key(3)]?.visibility == .shown(frame: Frame(x: 756, y: 63, width: 756, height: 919)))
        #expect(restoreCount(effects, of: key(3)) == 1)
    }
}
