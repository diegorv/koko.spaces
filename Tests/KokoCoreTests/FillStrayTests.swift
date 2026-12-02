import CoreGraphics
import KokoCore
import Testing

/// A window that comes back off every display, a stray `rescue` would move,
/// fills its app's waiting place instead, at its placement's frame on the
/// display the place was left on, else on the main display
/// (`.scratch/archived/apps-come-back/spec.md`, "Where a filled window goes"
/// step 3, "Running path", "Launch path").
struct FillStrayTests {
    private let chromeID = "com.google.Chrome"
    private var chrome: BundleID { BundleID(rawValue: chromeID) }
    private let otherBoot = BootSessionID(rawValue: 1_763_424_000_000_000)
    private let launchTime = Duration.seconds(1_000)
    private let quitTime = Duration.seconds(100)

    private var macBook: Display { Fixtures.arrangementA[0] }
    private var external: Display { Fixtures.arrangementA[1] }
    /// Zone 1 of Halves in the AW2724HF's visible frame.
    private let externalLeftHalf = Frame(x: -242, y: -1050, width: 960, height: 1050)
    /// On the AW2724HF.
    private let hiddenFrame = Frame(x: 300, y: -900, width: 800, height: 600)
    private let builtInFrame = Frame(x: 100, y: 100, width: 900, height: 600)

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }
    private func member(_ rawValue: Int) -> MemberID { MemberID(rawValue: rawValue) }
    private func workspace(_ rawValue: Int) -> WorkspaceID { WorkspaceID(rawValue: rawValue) }

    /// A window of `width` × `height` far off every display.
    private func offScreen(_ width: Double, _ height: Double) -> Frame {
        Frame(x: 5_000, y: 5_000, width: width, height: height)
    }

    /// A window of `width` × `height` centred on the MacBook's visible frame.
    private func centredOnMacBook(_ width: Double, _ height: Double) -> Frame {
        Frame(x: (1_470 - width) / 2, y: 33 + (857 - height) / 2, width: width, height: height)
    }

    /// Chrome as pid `pid`, its start `pid × 10`.
    private func chromeApp(_ windows: [WindowCandidate], pid: Int32 = 701) -> ObservedApp {
        Fixtures.app(pid: pid, bundleID: chromeID, windows: windows, name: "Chrome")
    }

    private func notesApp(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: windows, name: "Notes")
    }

    private func restoreCount(_ effects: [Effect], of key: WindowKey) -> Int {
        effects.count(where: { if case .restore(key, _, _) = $0 { true } else { false } })
    }

    private func announces(_ effects: [Effect]) -> [String] {
        effects.compactMap { if case .announce(let line) = $0 { line } else { nil } }
    }

    /// The workspace that has the window `windowID` as a member, and its member id.
    private func membership(of windowID: UInt32, in state: WorkspaceState) -> (WorkspaceID, MemberID)? {
        guard let key = state.windows.values.first(where: { $0.binding.windowID == windowID })?.key else {
            return nil
        }
        for workspace in state.workspaces {
            if let member = workspace.members.values.first(where: { $0.window == key }) {
                return (workspace.id, member.id)
            }
        }
        return nil
    }

    /// The owner's Chromes on arrangement A: Chrome 601's window 61 (key and
    /// member 1, "Docs") in zone 1 of workspace 1 on the AW2724HF, window 62
    /// (key and member 2, "News") free in hidden workspace 3, parked, last
    /// shown on the AW2724HF, and window 63 (key and member 3, "Mail") free
    /// in workspace 5 on the MacBook. Workspaces 1 and 3 have Halves.
    private func chromes() -> WorkspaceState {
        let configuration = DisplayConfigurationID(displays: Fixtures.arrangementA.map(\.id))
        let halves = ZoneLayout(zones: [
            Zone(id: ZoneID(rawValue: 1), rect: ZoneRect(0, 0, 0.5, 1)),
            Zone(id: ZoneID(rawValue: 2), rect: ZoneRect(0.5, 0, 0.5, 1)),
        ])
        func chromeMember(_ id: Int) -> [MemberID: Member] {
            [member(id): Member(id: member(id), app: chrome, window: key(id))]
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
                        zoneLayout: halves, placements: [member(2): .free(frame: hiddenFrame, display: external.id)])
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

    private func relaunch(_ persisted: WorkspaceState, apps: [ObservedApp]) -> (
        state: WorkspaceState, effects: [Effect]
    ) {
        var state = WorkspaceState()
        let effects = state.handle(
            .launched(
                persisted: persisted,
                observation: Fixtures.observation(displays: Fixtures.arrangementA, apps: apps, time: launchTime),
                bootSession: otherBoot))
        expectInvariantsHold(state)
        return (state, effects)
    }

    private func observe(
        _ state: inout WorkspaceState, _ apps: [ObservedApp], at time: Duration,
        displays: [Display] = Fixtures.arrangementA
    ) -> [Effect] {
        let effects = state.handle(.observed(Fixtures.observation(displays: displays, apps: apps, time: time)))
        expectInvariantsHold(state)
        return effects
    }

    /// `chromes()` after Chrome 601 quit, seen at `quitTime`: three waiting
    /// places, the News place remembering `newsPlacement` (none for nil).
    private func quitChromes(
        newsPlacement: Placement? = .free(
            frame: Frame(x: 300, y: -900, width: 800, height: 600), display: Fixtures.externalID)
    ) throws -> WorkspaceState {
        var state = chromes()
        _ = observe(&state, [], at: quitTime)
        try #require(state.waitingPlaces.map(\.member) == [member(1), member(2), member(3)])
        state.workspaces[1].arrangements[state.currentConfiguration]?.remembered[member(2)] = newsPlacement
        expectInvariantsHold(state)
        return state
    }

    // MARK: - At launch

    /// Where the hidden News place's stray joins: each case's name, the
    /// placement the place remembers, the frame the stray joins at, and
    /// whether it joins on the MacBook (else on the AW2724HF). The place
    /// was left on the AW2724HF, whatever display the placement names.
    static let hiddenPlacements: [(String, Placement?, Frame, Bool)] = [
        (
            "free", .free(frame: Frame(x: 300, y: -900, width: 800, height: 600), display: Fixtures.externalID),
            Frame(x: 300, y: -900, width: 800, height: 600), false
        ),
        (
            "zone on the AW2724HF", .zone(id: ZoneID(rawValue: 1), display: Fixtures.externalID),
            Frame(x: -242, y: -1050, width: 960, height: 1050), false
        ),
        (
            "zone naming the MacBook", .zone(id: ZoneID(rawValue: 1), display: Fixtures.macBookID),
            Frame(x: -242, y: -1050, width: 960, height: 1050), false
        ),
        (
            "free on the MacBook",
            .free(frame: Frame(x: 0, y: 33, width: 1470, height: 857), display: Fixtures.macBookID),
            Frame(x: -242, y: -1050, width: 1920, height: 1050), false
        ),
        (
            "zone on a display not connected",
            .zone(id: ZoneID(rawValue: 1), display: DisplayID(uuid: "00000000-0000-0000-0000-00000000DEAD", index: 0)),
            Frame(x: -242, y: -1050, width: 960, height: 1050), false
        ),
        ("no placement", nil, Frame(x: 335, y: 161.5, width: 800, height: 600), true),
        (
            "zone the layout lacks", .zone(id: ZoneID(rawValue: 9), display: Fixtures.externalID),
            Frame(x: 335, y: 161.5, width: 800, height: 600), true
        ),
    ]

    @Test(arguments: hiddenPlacements)
    func `after a reboot a stray off every display fills its hidden place at its placement and is parked, not rescued`(
        name: String, placement: Placement?, joinFrame: Frame, onMacBook: Bool
    ) throws {
        let (state, effects) = relaunch(
            try quitChromes(newsPlacement: placement), apps: [chromeApp([Fixtures.window(92, offScreen(800, 600))])])

        let display = onMacBook ? macBook : external
        let news = LiveBinding(pid: 701, processStart: 7_010, windowID: 92)
        #expect(membership(of: 92, in: state)! == (workspace(2), member(2)))
        #expect(state.workspaces[1].members[member(2)]?.window == key(4))
        #expect(state.windows[key(4)]?.visibility == .parked(lastShown: joinFrame))
        #expect(state.windows[key(4)]?.display == display.id)
        #expect(state.waitingPlaces.map(\.member) == [member(1), member(3)])
        #expect(
            effects == [
                .park(
                    window: key(4), binding: news,
                    position: TwoDisplayDesk.parkPoint(on: display, app: chromeID, width: joinFrame.width)),
                .announce("Chrome → Workspace 3 (hidden)"),
            ])
    }

    @Test
    func `after a reboot a stray whose place's display is not connected fills its hidden place on the main display`()
        throws
    {
        var persisted = try quitChromes(newsPlacement: .zone(id: ZoneID(rawValue: 1), display: Fixtures.externalID))
        let index = try #require(persisted.waitingPlaces.firstIndex { $0.member == member(2) })
        persisted.waitingPlaces[index].display = DisplayID(uuid: "00000000-0000-0000-0000-00000000DEAD", index: 0)
        expectInvariantsHold(persisted)

        let (state, effects) = relaunch(persisted, apps: [chromeApp([Fixtures.window(92, offScreen(800, 600))])])

        let macBookLeftHalf = Frame(x: 0, y: 33, width: 735, height: 857)
        #expect(state.workspaces[1].members[member(2)]?.window == key(4))
        #expect(state.windows[key(4)]?.visibility == .parked(lastShown: macBookLeftHalf))
        #expect(state.windows[key(4)]?.display == macBook.id)
        #expect(
            effects == [
                .park(
                    window: key(4), binding: LiveBinding(pid: 701, processStart: 7_010, windowID: 92),
                    position: TwoDisplayDesk.parkPoint(on: macBook, app: chromeID, width: macBookLeftHalf.width)),
                .announce("Chrome → Workspace 3 (hidden)"),
            ])
    }

    @Test(arguments: [(UInt32(91), 960.0, 1_050.0, 1), (93, 900, 600, 3)])
    func `after a reboot a stray off every display fills its shown place and is restored to its placement`(
        windowID: UInt32, width: Double, height: Double, place: Int
    ) {
        let (state, effects) = relaunch(
            chromes(), apps: [chromeApp([Fixtures.window(windowID, offScreen(width, height))])])

        let placed = place == 1 ? externalLeftHalf : builtInFrame
        let display = place == 1 ? external : macBook
        let binding = LiveBinding(pid: 701, processStart: 7_010, windowID: windowID)
        #expect(state.workspaces[place - 1].members[member(place)]?.window == key(4))
        #expect(state.windows[key(4)]?.visibility == .shown(frame: placed))
        #expect(state.windows[key(4)]?.display == display.id)
        #expect(
            effects == [
                .restore(window: key(4), binding: binding, frame: placed),
                .announce(place == 1 ? "Chrome → Workspace 1" : "Chrome → Workspace 5"),
            ])
    }

    /// Centred off both displays of arrangement A, but 370 points of it on the MacBook.
    private let overlapping = Frame(x: 1_100, y: 100, width: 900, height: 600)

    @Test func `after a reboot a window centred off every display that still overlaps one fills its place`() {
        let (state, effects) = relaunch(chromes(), apps: [chromeApp([Fixtures.window(93, overlapping)])])

        #expect(state.workspaces[2].members[member(3)]?.window == key(4))
        #expect(restoreCount(effects, of: key(4)) == 1)
        #expect(
            effects.contains(
                .restore(
                    window: key(4), binding: LiveBinding(pid: 701, processStart: 7_010, windowID: 93),
                    frame: builtInFrame)))
        #expect(announces(effects) == ["Chrome → Workspace 5"])
    }

    @Test func `after a reboot a window centred off every display that still overlaps one, with no place, is rescued`()
    {
        let (state, effects) = relaunch(chromes(), apps: [notesApp([Fixtures.window(21, overlapping)])])

        let rescued = state.windows.values.first { $0.binding.windowID == 21 }
        #expect(rescued?.visibility == .shown(frame: centredOnMacBook(900, 600)))
        #expect(
            effects.contains(
                .restore(
                    window: key(4), binding: LiveBinding(pid: 502, processStart: 5_020, windowID: 21),
                    frame: centredOnMacBook(900, 600))))
        #expect(state.waitingPlaces.map(\.member) == [member(1), member(2), member(3)])
    }

    @Test
    func
        `after a reboot a stray centred off every display but not at its park point, of a hidden place, gets a park`()
    {
        let notAtParkPoint = Frame(x: 1_300, y: 400, width: 800, height: 600)
        let (state, effects) = relaunch(
            chromes(),
            apps: [chromeApp([Fixtures.window(92, notAtParkPoint)])])

        #expect(state.windows[key(4)]?.visibility == .parked(lastShown: hiddenFrame))
        #expect(
            effects.contains(
                .park(
                    window: key(4), binding: LiveBinding(pid: 701, processStart: 7_010, windowID: 92),
                    position: TwoDisplayDesk.parkPoint(on: external, app: chromeID, width: hiddenFrame.width))))
        #expect(restoreCount(effects, of: key(4)) == 0)
    }

    // MARK: - While running

    @Test(arguments: [true, false])
    func `while running a stray of the new process fills its hidden place inside observe, settled or not`(
        isSettled: Bool
    ) throws {
        var state = try quitChromes()
        if !isSettled { state.isDeskReassertPending = true }

        let effects = observe(
            &state, [chromeApp([Fixtures.window(92, offScreen(800, 600))])], at: quitTime + .seconds(3))

        let news = LiveBinding(pid: 701, processStart: 7_010, windowID: 92)
        #expect(state.workspaces[1].members[member(2)]?.window == key(4))
        #expect(state.windows[key(4)]?.visibility == .parked(lastShown: hiddenFrame))
        #expect(state.windows[key(4)]?.display == external.id)
        #expect(
            effects.contains(
                .park(
                    window: key(4), binding: news,
                    position: TwoDisplayDesk.parkPoint(on: external, app: chromeID, width: hiddenFrame.width))))
        #expect(restoreCount(effects, of: key(4)) == 0)
        #expect(announces(effects) == ["Chrome → Workspace 3 (hidden)"])
    }

    /// Chrome 601's window 61 on the MacBook, zoned in zone 1 of Halves or
    /// free over the whole visible frame, then its workspace shown on the
    /// AW2724HF and hidden there: its placement still names the MacBook,
    /// and its place was left on the AW2724HF at `lastShown`.
    @Test(arguments: [
        (true, Frame(x: -242, y: -1050, width: 960, height: 1050)),
        (false, Frame(x: -242, y: -1050, width: 1920, height: 1050)),
    ])
    func `while running a stray filling a hidden place parks where the window it replaces parked`(
        isZoned: Bool, lastShown: Frame
    ) throws {
        var state = Fixtures.launchedState(
            displays: Fixtures.arrangementA,
            apps: [chromeApp([Fixtures.window(61, Frame(x: 0, y: 33, width: 1_470, height: 857))], pid: 601)])
        expectInvariantsHold(state)
        let window61 = try #require(state.windows.values.first { $0.binding.windowID == 61 }?.key)
        let chromeWorkspace = state.shownID(on: macBook.id)
        let externalWorkspace = state.shownID(on: external.id)
        var events: [Event] = [
            .createWorkspace(name: nil, display: macBook.id), .switchTo(chromeWorkspace, display: external.id),
            .switchTo(externalWorkspace, display: external.id),
        ]
        if isZoned { events.insert(.putWindowInZone(window61, zone: 1), at: 0) }
        for event in events {
            _ = state.handle(event)
            expectInvariantsHold(state)
        }
        _ = observe(&state, [], at: quitTime)
        let place = try #require(state.waitingPlaces.first)
        try #require(place.display == external.id)
        try #require(place.frame == lastShown)
        let index = try #require(state.workspaces.firstIndex { $0.id == chromeWorkspace })
        let placement = state.workspaces[index].arrangements[state.currentConfiguration]?.remembered[place.member]
        let named: DisplayID? =
            switch placement {
            case .zone(_, let display)?, .free(_, let display)?: display
            case nil: nil
            }
        try #require(named == macBook.id)

        let effects = observe(
            &state, [chromeApp([Fixtures.window(92, offScreen(lastShown.width, lastShown.height))])],
            at: quitTime + .seconds(3))

        let joined = try #require(state.windows.values.first { $0.binding.windowID == 92 })
        #expect(membership(of: 92, in: state)! == (chromeWorkspace, place.member))
        #expect(joined.display == external.id)
        #expect(joined.visibility == .parked(lastShown: lastShown))
        #expect(
            effects.contains(
                .park(
                    window: joined.key, binding: joined.binding,
                    position: TwoDisplayDesk.parkPoint(on: external, app: chromeID, width: lastShown.width))))
        #expect(restoreCount(effects, of: joined.key) == 0)
    }

    @Test func `while running a stray of the new process fills its shown place and is restored to its placement`()
        throws
    {
        var state = try quitChromes()

        let effects = observe(
            &state, [chromeApp([Fixtures.window(93, offScreen(900, 600))])], at: quitTime + .seconds(3))

        let mail = LiveBinding(pid: 701, processStart: 7_010, windowID: 93)
        #expect(state.workspaces[2].members[member(3)]?.window == key(4))
        #expect(
            effects == [
                .restore(window: key(4), binding: mail, frame: builtInFrame), .announce("Chrome → Workspace 5"),
            ])
    }

    // MARK: - While running, on the main display

    /// A window of 600 × 400 at the main display's park point.
    private let atParkPoint = Frame(x: 1_511, y: 981, width: 600, height: 400)
    /// A window of 600 × 400 centred on the main display's visible frame.
    private let centredOnMain = Frame(x: 456, y: 307.5, width: 600, height: 400)
    private let placeFrame = Frame(x: 40, y: 60, width: 600, height: 400)

    private func observeOnMain(_ state: inout WorkspaceState, _ apps: [ObservedApp], at seconds: Int) -> [Effect] {
        observe(&state, apps, at: .seconds(seconds), displays: [Fixtures.mainDisplay])
    }

    /// Chrome 601's window 61 (member 1) free in workspace 1 on the main
    /// display at `placeFrame`, after Chrome quit at time 0.
    private func quitOnMain() throws -> WorkspaceState {
        var state = Fixtures.launchedState(apps: [chromeApp([Fixtures.window(61, placeFrame)], pid: 601)])
        expectInvariantsHold(state)
        _ = observeOnMain(&state, [], at: 0)
        try #require(state.waitingPlaces.map(\.member) == [member(1)])
        return state
    }

    /// Whether the window `windowID` was rescued: centred on the main
    /// display in workspace 1, under a member other than 1, with its
    /// restore there in `effects`.
    private func isRescued(_ windowID: UInt32, _ state: WorkspaceState, _ effects: [Effect]) -> Bool {
        guard let window = state.windows.values.first(where: { $0.binding.windowID == windowID }),
            let joined = membership(of: windowID, in: state)
        else { return false }
        return joined.0 == workspace(1) && joined.1 != member(1)
            && effects.contains(.restore(window: window.key, binding: window.binding, frame: centredOnMain))
    }

    @Test func `while running a stray with no place of its app is rescued`() throws {
        var state = try quitOnMain()

        let effects = observeOnMain(&state, [notesApp([Fixtures.window(21, atParkPoint)])], at: 3)

        #expect(isRescued(21, state, effects))
        #expect(state.waitingPlaces.map(\.member) == [member(1)])
    }

    @Test func `while running a stray after its process's burst fills nothing and is rescued`() throws {
        var state = try quitOnMain()
        let fullScreen = Fixtures.window(91, placeFrame, isFullscreen: true)
        _ = observeOnMain(&state, [chromeApp([fullScreen])], at: 10)

        let effects = observeOnMain(&state, [chromeApp([fullScreen, Fixtures.window(92, atParkPoint)])], at: 75)

        #expect(isRescued(92, state, effects))
        #expect(state.waitingPlaces.map(\.member) == [member(1)])
    }

    @Test func `while running a stray of the process that left the place fills nothing and is rescued`() throws {
        var state = Fixtures.launchedState(apps: [
            chromeApp([Fixtures.window(61, placeFrame), Fixtures.window(62, builtInFrame)], pid: 601)
        ])
        expectInvariantsHold(state)
        _ = observeOnMain(&state, [chromeApp([Fixtures.window(62, builtInFrame)], pid: 601)], at: 5)
        // The closed window's place, made waiting by hand: no real path
        // makes a place of a running process waiting.
        try #require(state.waitingPlaces.map(\.member) == [member(1)])
        state.waitingPlaces[0].isProvisional = false
        state.placeClock.closedAt = [:]
        state.placeClock.validUntil[member(1)] = .seconds(600)
        expectInvariantsHold(state)

        let effects = observeOnMain(
            &state, [chromeApp([Fixtures.window(62, builtInFrame), Fixtures.window(63, atParkPoint)], pid: 601)],
            at: 10)

        #expect(isRescued(63, state, effects))
        #expect(state.waitingPlaces.map(\.member) == [member(1)])
    }

    @Test func `a stray that filled nothing in an unsettled observation is not a candidate when seen again`() throws {
        var state = try quitOnMain()
        let stray = chromeApp([Fixtures.window(92, atParkPoint)])
        // Nothing fills while the name prompt is open, and nothing is rescued before a settled observation.
        state.isDeskReassertPending = true
        state.namePrompt = workspace(1)
        _ = observeOnMain(&state, [stray], at: 3)
        try #require(membership(of: 92, in: state) == nil)
        state.namePrompt = nil

        let effects = observeOnMain(&state, [stray], at: 4)

        #expect(isRescued(92, state, effects))
        #expect(state.waitingPlaces.map(\.member) == [member(1)])
    }

    // MARK: - One match

    @Test func `a newcomer and a stray of one new process fill two places, one each, by the match tiers`() throws {
        let wide = Frame(x: 100, y: 100, width: 800, height: 500)
        var state = Fixtures.launchedState(apps: [
            chromeApp([Fixtures.window(61, placeFrame), Fixtures.window(62, wide)], pid: 601)
        ])
        expectInvariantsHold(state)
        _ = observeOnMain(&state, [], at: 0)
        try #require(state.waitingPlaces.map(\.member) == [member(1), member(2)])

        // The stray comes first in observation order and matches member 2 by size only.
        let effects = observeOnMain(
            &state,
            [
                chromeApp([
                    Fixtures.window(92, Frame(x: 1_511, y: 981, width: 800, height: 500)),
                    Fixtures.window(91, placeFrame),
                ])
            ],
            at: 3)

        #expect(membership(of: 91, in: state)! == (workspace(1), member(1)))
        #expect(membership(of: 92, in: state)! == (workspace(1), member(2)))
        #expect(state.waitingPlaces.isEmpty)
        let stray = try #require(state.windows.values.first { $0.binding.windowID == 92 })
        #expect(stray.visibility == .shown(frame: wide))
        #expect(restoreCount(effects, of: stray.key) == 1)
        #expect(announces(effects) == ["Chrome → Workspace 1"])
    }

    /// Two places, 600 × 400 and 800 × 500, and a newcomer and a stray of one
    /// new process that both fit the first by size: the match runs once over
    /// both, so the better pair takes the place whichever of them it is.
    @Test(arguments: [true, false])
    func `a newcomer and a stray compete for one place in one match, the better pair winning it`(
        isStrayBetter: Bool
    ) throws {
        let wide = Frame(x: 100, y: 100, width: 800, height: 500)
        var state = Fixtures.launchedState(apps: [
            chromeApp([Fixtures.window(61, placeFrame), Fixtures.window(62, wide)], pid: 601)
        ])
        expectInvariantsHold(state)
        _ = observeOnMain(&state, [], at: 0)
        try #require(state.waitingPlaces.map(\.member) == [member(1), member(2)])

        // The stray fits the first place by size only. The newcomer fits it by frame, or fits neither place.
        let newcomerFrame = isStrayBetter ? Frame(x: 100, y: 100, width: 700, height: 300) : placeFrame
        _ = observeOnMain(
            &state,
            [chromeApp([Fixtures.window(91, newcomerFrame), Fixtures.window(92, atParkPoint)])],
            at: 3)

        #expect(membership(of: 92, in: state)! == (workspace(1), member(isStrayBetter ? 1 : 2)))
        #expect(membership(of: 91, in: state)! == (workspace(1), member(isStrayBetter ? 2 : 1)))
        #expect(state.waitingPlaces.isEmpty)
    }
}
