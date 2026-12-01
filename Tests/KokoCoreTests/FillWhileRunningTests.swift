import CoreGraphics
import KokoCore
import Testing

/// While koko runs, the windows of an app's new process that arrive inside
/// its restore burst fill the waiting places the app left
/// (`.scratch/apps-come-back/spec.md`, "The fill gate", "Where a filled
/// window goes", "Running path", "Order inside one observation", "What the
/// owner sees").
struct FillWhileRunningTests {
    private let chromeID = "com.google.Chrome"
    private var chrome: BundleID { BundleID(rawValue: chromeID) }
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

    /// Chrome as pid `pid`, its start `pid × 10`.
    private func chromeApp(_ windows: [WindowCandidate], pid: Int32 = 701) -> ObservedApp {
        Fixtures.app(pid: pid, bundleID: chromeID, windows: windows, name: "Chrome")
    }

    private func notesApp(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: windows, name: "Notes")
    }

    private func observe(
        _ state: inout WorkspaceState, _ apps: [ObservedApp], at time: Duration,
        displays: [Display] = Fixtures.arrangementA, isLeftMouseDown: Bool = false
    ) -> [Effect] {
        var observation = Fixtures.observation(displays: displays, apps: apps, time: time)
        observation.isLeftMouseDown = isLeftMouseDown
        let effects = state.handle(.observed(observation))
        expectInvariantsHold(state)
        return effects
    }

    private func run(_ state: inout WorkspaceState, _ event: Event) {
        _ = state.handle(event)
        expectInvariantsHold(state)
    }

    private func announces(_ effects: [Effect]) -> [String] {
        effects.compactMap { if case .announce(let line) = $0 { line } else { nil } }
    }

    private func restoreCount(_ effects: [Effect], of key: WindowKey) -> Int {
        effects.count(where: { if case .restore(key, _, _) = $0 { true } else { false } })
    }

    private func parkCount(_ effects: [Effect], of key: WindowKey) -> Int {
        effects.count(where: { if case .park(key, _, _) = $0 { true } else { false } })
    }

    private func windowKey(of windowID: UInt32, in state: WorkspaceState) throws -> WindowKey {
        try #require(state.windows.values.first { $0.binding.windowID == windowID }?.key)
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

    private func memberID(of windowID: UInt32, in state: WorkspaceState) -> MemberID? {
        membership(of: windowID, in: state)?.1
    }

    // MARK: - The owner's Chromes on arrangement A

    /// The owner's desk on arrangement A, of the Chromes `chosen` names:
    /// Chrome 601's window 61 (key and member 1, "Docs") in zone 1 of
    /// workspace 1 on the AW2724HF, window 62 (key and member 2, "News")
    /// parked in hidden workspace 3, last shown on the AW2724HF, and window
    /// 63 (key and member 3, "Mail") free in workspace 5 on the MacBook.
    /// Workspace 1 seats `seats` in its zones.
    private func chromes(_ chosen: Set<Int> = [1, 2, 3], seats: [ZoneID: [BundleID]] = [:]) -> WorkspaceState {
        let configuration = DisplayConfigurationID(displays: Fixtures.arrangementA.map(\.id))
        let halves = ZoneLayout(zones: [
            Zone(id: ZoneID(rawValue: 1), rect: ZoneRect(0, 0, 0.5, 1)),
            Zone(id: ZoneID(rawValue: 2), rect: ZoneRect(0.5, 0, 0.5, 1)),
        ])
        func members(_ id: Int) -> [MemberID: Member] {
            chosen.contains(id)
                ? [member(id): Member(id: member(id), app: chrome, window: key(id), fingerprint: nil)] : [:]
        }
        func placements(_ id: Int, _ placement: Placement) -> [MemberID: Placement] {
            chosen.contains(id) ? [member(id): placement] : [:]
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
                id: workspace(1), number: 1, name: "Workspace 1", members: members(1),
                arrangements: [
                    configuration: Arrangement(
                        zoneLayout: halves,
                        placements: placements(1, .zone(id: ZoneID(rawValue: 1), display: external.id)),
                        seats: seats)
                ]),
            Workspace(
                id: workspace(2), number: 3, name: "Workspace 3", members: members(2),
                arrangements: [
                    configuration: Arrangement(
                        zoneLayout: nil, placements: placements(2, .free(frame: hiddenFrame, display: external.id)))
                ]),
            Workspace(
                id: workspace(3), number: 5, name: "Workspace 5", members: members(3),
                arrangements: [
                    configuration: Arrangement(
                        zoneLayout: nil, placements: placements(3, .free(frame: builtInFrame, display: macBook.id)))
                ]),
        ]
        state.desk = Desk(shown: [external.id: workspace(1), macBook.id: workspace(3)], view: .normal)
        let windows = [
            tracked(1, title: "Docs", display: external, visibility: .shown(frame: externalLeftHalf)),
            tracked(2, title: "News", display: external, visibility: .parked(lastShown: hiddenFrame)),
            tracked(3, title: "Mail", display: macBook, visibility: .shown(frame: builtInFrame)),
        ]
        state.windows = Dictionary(
            uniqueKeysWithValues: windows.filter { chosen.contains($0.key.rawValue) }.map { ($0.key, $0) })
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

    /// `chromes(chosen)` after Chrome 601 quit, seen at `quitTime`: one
    /// waiting place per window.
    private func quitChromes(_ chosen: Set<Int> = [1, 2, 3], seats: [ZoneID: [BundleID]] = [:]) throws
        -> WorkspaceState
    {
        var state = chromes(chosen, seats: seats)
        #expect(observe(&state, [], at: quitTime) == [])
        try #require(state.waitingPlaces.map(\.member.rawValue).sorted() == chosen.sorted())
        return state
    }

    @Test
    func
        `Chrome quits and reopens: its two windows fill their places, one restored to its zone and one parked, under one HUD line`()
        throws
    {
        var state = try quitChromes([1, 2])
        let desk = state.desk
        let focusedWindow = state.focusedWindow
        let focusedDisplay = state.focusedDisplay

        let effects = observe(
            &state,
            [
                chromeApp([
                    Fixtures.window(91, Frame(x: -238, y: -1046, width: 960, height: 1050), title: "Docs"),
                    Fixtures.window(92, hiddenFrame, title: "News"),
                ])
            ],
            at: quitTime + .seconds(3))

        let docs = LiveBinding(pid: 701, processStart: 7_010, windowID: 91)
        let news = LiveBinding(pid: 701, processStart: 7_010, windowID: 92)
        #expect(
            effects == [
                .restore(window: key(4), binding: docs, frame: externalLeftHalf),
                .park(
                    window: key(5), binding: news,
                    position: TwoDisplayDesk.parkPoint(on: external, app: chromeID, width: hiddenFrame.width)),
                .announce("Chrome → Workspace 1, Chrome → Workspace 3 (hidden)"),
            ])
        #expect(state.workspaces[0].members[member(1)]?.window == key(4))
        #expect(state.workspaces[1].members[member(2)]?.window == key(5))
        #expect(state.windows[key(4)]?.binding == docs)
        #expect(state.windows[key(4)]?.visibility == .shown(frame: externalLeftHalf))
        #expect(state.windows[key(5)]?.visibility == .parked(lastShown: hiddenFrame))
        #expect(
            state.workspaces[0].arrangements[state.currentConfiguration]?.placements[member(1)]
                == .zone(id: ZoneID(rawValue: 1), display: external.id))
        #expect(state.waitingPlaces.isEmpty)
        #expect(state.placeClock.validUntil.isEmpty)
        #expect(state.desk == desk)
        #expect(state.focusedWindow == focusedWindow)
        #expect(state.focusedDisplay == focusedDisplay)
    }

    @Test(arguments: [false, true])
    func `a window that opens on the AW2724HF for a place whose workspace the MacBook shows is restored on the MacBook`(
        isHidden: Bool
    ) throws {
        var state = chromes([3])
        // Workspace 3 on the MacBook hides workspace 5 and parks Mail with it.
        if isHidden { run(&state, .switchTo(workspace(2), display: macBook.id)) }
        _ = observe(&state, [], at: quitTime)
        let opened = Frame(x: 100, y: -800, width: 900, height: 600)

        let effects = observe(
            &state, [chromeApp([Fixtures.window(93, opened, title: "Mail")])], at: quitTime + .seconds(3))

        let mail = LiveBinding(pid: 701, processStart: 7_010, windowID: 93)
        #expect(state.workspaces[2].members[member(3)]?.window == key(4))
        if isHidden {
            #expect(
                effects == [
                    .park(
                        window: key(4), binding: mail,
                        position: TwoDisplayDesk.parkPoint(on: external, app: chromeID, width: opened.width)),
                    .announce("Chrome → Workspace 5 (hidden)"),
                ])
            #expect(state.windows[key(4)]?.visibility == .parked(lastShown: opened))
            #expect(state.windows[key(4)]?.display == external.id)
        } else {
            #expect(
                effects == [
                    .restore(window: key(4), binding: mail, frame: builtInFrame), .announce("Chrome → Workspace 5"),
                ])
            #expect(state.windows[key(4)]?.visibility == .shown(frame: builtInFrame))
            #expect(state.windows[key(4)]?.display == macBook.id)
        }
    }

    // MARK: - The burst

    /// A frame on the main display for the `index`th window.
    private func frame(_ index: Int) -> Frame {
        Frame(x: 40 + 20 * Double(index), y: 60 + 20 * Double(index), width: 600, height: 400)
    }

    /// Chrome 601's windows 61, 62, … (members 1, 2, …) free in workspace 1
    /// on the main display, after Chrome quit at time 0: one waiting place each.
    private func quitOnMain(_ count: Int) throws -> WorkspaceState {
        let windows = (0..<count).map { Fixtures.window(UInt32(61 + $0), frame($0)) }
        var state = Fixtures.launchedState(apps: [chromeApp(windows, pid: 601)])
        _ = observe(&state, [], at: .zero, displays: [Fixtures.mainDisplay])
        try #require(state.waitingPlaces.count == count)
        return state
    }

    /// Chrome 701's windows `ids`, window 9n at `frame(n - 1)`.
    private func newChrome(_ ids: [UInt32]) -> ObservedApp {
        chromeApp(ids.map { Fixtures.window($0, frame(Int($0) - 91)) })
    }

    /// Chrome 701's full-screen window 9n at `frame(n - 1)`: it arrives and
    /// extends the burst, but is left alone, so it fills no place and, unlike
    /// a filled window, holds no burst open.
    private func fullScreen(_ id: UInt32) -> WindowCandidate {
        Fixtures.window(id, frame(Int(id) - 91), isFullscreen: true)
    }

    private func observeOnMain(
        _ state: inout WorkspaceState, _ apps: [ObservedApp], at seconds: Int, isLeftMouseDown: Bool = false
    ) -> [Effect] {
        observe(
            &state, apps, at: .seconds(seconds), displays: [Fixtures.mainDisplay], isLeftMouseDown: isLeftMouseDown)
    }

    /// Whether the window `windowID` filled one of the first `places` members.
    private func isFilled(_ windowID: UInt32, _ state: WorkspaceState, places: Int) -> Bool {
        memberID(of: windowID, in: state).map { $0.rawValue <= places } ?? false
    }

    @Test func `a process listed but not answering at first fills once it answers with a window`() throws {
        var state = try quitOnMain(1)
        var silent = chromeApp([])
        silent.answer = .notAnswering
        _ = observeOnMain(&state, [silent], at: 10)

        _ = observeOnMain(&state, [newChrome([91])], at: 100)

        #expect(memberID(of: 91, in: state) == member(1))
    }

    @Test func `a process with no window for 90 s starts its burst at its first window, which fills`() throws {
        var state = try quitOnMain(1)
        _ = observeOnMain(&state, [chromeApp([])], at: 10)

        _ = observeOnMain(&state, [newChrome([91])], at: 100)

        #expect(memberID(of: 91, in: state) == member(1))
    }

    @Test(arguments: [(189, true), (190, false)])
    func `a first window fills only less than 180 s after its process first answered`(arrival: Int, fills: Bool)
        throws
    {
        var state = try quitOnMain(1)
        _ = observeOnMain(&state, [chromeApp([])], at: 10)

        _ = observeOnMain(&state, [newChrome([91])], at: arrival)

        #expect((memberID(of: 91, in: state) == member(1)) == fills)
    }

    @Test func `with a 30 s start limit a first window 30 s after its process answered does not fill`() throws {
        var state = try quitOnMain(1)
        run(&state, .setWaitingPlaceSettings(WaitingPlaceSettings(restoreBurstStartSeconds: 30)))
        _ = observeOnMain(&state, [chromeApp([])], at: 10)
        var early = state

        _ = observeOnMain(&early, [newChrome([91])], at: 39)
        _ = observeOnMain(&state, [newChrome([91])], at: 40)

        #expect(memberID(of: 91, in: early) == member(1))
        #expect(memberID(of: 91, in: state) != member(1))
        #expect(state.waitingPlaces.count == 1)
    }

    @Test func `the start limit counts from the process's first answer, not from a scan where it did not answer`()
        throws
    {
        var state = try quitOnMain(1)
        var silent = chromeApp([])
        silent.answer = .notAnswering
        _ = observeOnMain(&state, [silent], at: 10)
        _ = observeOnMain(&state, [chromeApp([])], at: 200)

        _ = observeOnMain(&state, [newChrome([91])], at: 300)

        #expect(memberID(of: 91, in: state) == member(1))
    }

    @Test func `a stopped process's first answer and its windows' arrival times are forgotten`() throws {
        var state = try quitOnMain(1)
        _ = observeOnMain(&state, [newChrome([91])], at: 10)
        #expect(state.restoreBursts.firstSeenAt[RestoreBursts.Key(pid: 701, processStart: 7_010)] == .seconds(10))
        #expect(state.restoreBursts.arrivedAt[RestoreBursts.Sighting(pid: 701, windowID: 91)] == .seconds(10))

        _ = observeOnMain(&state, [], at: 20)

        #expect(state.restoreBursts.firstSeenAt.isEmpty)
        #expect(state.restoreBursts.arrivedAt.isEmpty)
    }

    /// Two Chrome processes (two profiles, `open -n`) adopted at the first
    /// launch: hours later one quits and the other's ⌘N is no restore.
    @Test func `a ⌘N of a process tracked since the first launch does not fill a place another process left`() throws {
        let first = chromeApp([Fixtures.window(61, frame(0))], pid: 601)
        let second = chromeApp([Fixtures.window(71, frame(1))])
        var state = Fixtures.launchedState(apps: [first, second])
        _ = observeOnMain(&state, [first, second], at: 10)
        _ = observeOnMain(&state, [second], at: 4_000)
        let place = try #require(state.waitingPlaces.first { $0.pid == 601 })

        _ = observeOnMain(
            &state, [chromeApp([Fixtures.window(71, frame(1)), Fixtures.window(72, frame(0))])], at: 4_005)

        #expect(state.waitingPlaces.map(\.member) == [place.member])
        #expect(memberID(of: 72, in: state) != place.member)
    }

    @Test func `windows arriving 9 s apart keep the burst open past 60 s`() throws {
        var state = try quitOnMain(8)
        var windows: [WindowCandidate] = []
        for (index, id) in (91...97).map(UInt32.init).enumerated() {
            windows.append(fullScreen(id))
            _ = observeOnMain(&state, [chromeApp(windows)], at: 10 + 9 * index)
        }

        _ = observeOnMain(&state, [chromeApp(windows + [Fixtures.window(98, frame(7))])], at: 73)

        #expect(isFilled(98, state, places: 8))
        #expect(state.waitingPlaces.count == 7)
    }

    @Test func `a window 11 s after the last arrival and past 60 s does not fill`() throws {
        var state = try quitOnMain(3)
        _ = observeOnMain(&state, [chromeApp([fullScreen(91)])], at: 10)
        _ = observeOnMain(&state, [chromeApp([fullScreen(91), fullScreen(92)])], at: 64)
        let third = chromeApp([fullScreen(91), fullScreen(92), Fixtures.window(93, frame(2))])
        var early = state
        _ = observeOnMain(&early, [third], at: 73)

        _ = observeOnMain(&state, [third], at: 75)

        #expect(isFilled(93, early, places: 3))
        #expect(!isFilled(93, state, places: 3))
        #expect(state.waitingPlaces.count == 3)
    }

    @Test func `a burst never reopens: a window after its end extends nothing`() throws {
        var state = try quitOnMain(3)
        _ = observeOnMain(&state, [chromeApp([fullScreen(91)])], at: 10)
        _ = observeOnMain(&state, [chromeApp([fullScreen(91), Fixtures.window(92, frame(1))])], at: 100)

        _ = observeOnMain(
            &state,
            [chromeApp([fullScreen(91), Fixtures.window(92, frame(1)), Fixtures.window(93, frame(2))])], at: 105)

        #expect(!isFilled(92, state, places: 3))
        #expect(!isFilled(93, state, places: 3))
        #expect(state.waitingPlaces.count == 3)
    }

    @Test func `a tab swap does not extend the burst`() throws {
        var state = try quitOnMain(2)
        _ = observeOnMain(&state, [chromeApp([fullScreen(91)])], at: 10)
        let swapped = try windowKey(of: 91, in: state)
        // Window 91's tab group shows another tab: the same window under id 95.
        let tab = Fixtures.window(95, frame(0), isFullscreen: true)
        _ = observeOnMain(&state, [chromeApp([tab])], at: 65)
        try #require(state.windows[swapped]?.binding.windowID == 95)

        _ = observeOnMain(&state, [chromeApp([tab, Fixtures.window(96, frame(1))])], at: 72)

        #expect(!isFilled(96, state, places: 2))
        #expect(state.waitingPlaces.count == 2)
    }

    @Test func `a window that stays untracked over several observations extends the burst once`() throws {
        var state = try quitOnMain(2)
        _ = observeOnMain(&state, [chromeApp([fullScreen(91)])], at: 10)
        // Seen with the button down at 65 and 74: open until 75, not 84.
        let second = chromeApp([fullScreen(91), Fixtures.window(92, frame(1))])
        _ = observeOnMain(&state, [second], at: 65, isLeftMouseDown: true)
        _ = observeOnMain(&state, [second], at: 74, isLeftMouseDown: true)
        try #require(memberID(of: 92, in: state) == nil)

        _ = observeOnMain(&state, [second], at: 80)

        #expect(memberID(of: 92, in: state) != nil)
        #expect(!isFilled(92, state, places: 2))
        #expect(state.waitingPlaces.count == 2)
    }

    @Test func `a stray first seen with the button down extends the burst, fills nothing, and is still rescued`()
        throws
    {
        var state = try quitOnMain(2)
        _ = observeOnMain(&state, [chromeApp([fullScreen(91)])], at: 10)
        let offScreen = Frame(x: 5_000, y: 5_000, width: 600, height: 400)
        let stray = chromeApp([fullScreen(91), Fixtures.window(92, offScreen)])
        // A stray first seen with the button down is a torn-off tab: it
        // arrives, but never fills.
        _ = observeOnMain(&state, [stray], at: 65, isLeftMouseDown: true)

        let effects = observeOnMain(&state, [stray], at: 66)

        let rescued = try windowKey(of: 92, in: state)
        #expect(!isFilled(92, state, places: 2))
        #expect(state.waitingPlaces.count == 2)
        #expect(restoreCount(effects, of: rescued) == 1)

        // 72 s: inside the burst only because the stray at 65 s extended it.
        _ = observeOnMain(
            &state,
            [
                chromeApp([
                    fullScreen(91), Fixtures.window(92, offScreen), Fixtures.window(93, frame(2)),
                ])
            ],
            at: 72)

        #expect(memberID(of: 93, in: state) == member(1))
        #expect(state.waitingPlaces.map(\.member) == [member(2)])
    }

    @Test func `a fill still happens in an observation with a display change, restored once`() throws {
        var state = try quitOnMain(1)

        let effects = observe(
            &state, [newChrome([91])], at: .seconds(10), displays: [Fixtures.mainDisplay, Fixtures.sideDisplay])

        let filled = try windowKey(of: 91, in: state)
        #expect(memberID(of: 91, in: state) == member(1))
        #expect(restoreCount(effects, of: filled) == 1)
        #expect(announces(effects) == ["Chrome → Workspace 1"])
    }

    @Test func `with a 20 s burst and a 3 s gap the gap keeps the burst open past its 20 s`() throws {
        let settings = WaitingPlaceSettings(restoreBurstSeconds: 20, restoreBurstGapSeconds: 3)
        var late = try quitOnMain(2)
        run(&late, .setWaitingPlaceSettings(settings))
        _ = observeOnMain(&late, [chromeApp([fullScreen(91)])], at: 10)
        var extended = late

        _ = observeOnMain(&late, [chromeApp([fullScreen(91), Fixtures.window(93, frame(2))])], at: 31)
        _ = observeOnMain(&extended, [chromeApp([fullScreen(91), fullScreen(92)])], at: 29)
        _ = observeOnMain(
            &extended, [chromeApp([fullScreen(91), fullScreen(92), Fixtures.window(93, frame(2))])], at: 31)

        #expect(!isFilled(93, late, places: 2))
        #expect(isFilled(93, extended, places: 2))
    }

    // MARK: - The gate

    @Test func `a new window of the same process that left the place does not fill it`() throws {
        var state = Fixtures.launchedState(apps: [
            chromeApp([Fixtures.window(61, frame(0)), Fixtures.window(62, frame(1))], pid: 601)
        ])
        _ = observeOnMain(
            &state, [chromeApp([Fixtures.window(61, frame(0)), Fixtures.window(62, frame(1))], pid: 601)], at: 0)
        _ = observeOnMain(&state, [chromeApp([Fixtures.window(62, frame(1))], pid: 601)], at: 5)
        // The closed window's place, made waiting by hand: no real path
        // makes a place of a running process waiting.
        try #require(state.waitingPlaces.map(\.member) == [member(1)])
        state.waitingPlaces[0].isProvisional = false
        state.placeClock.closedAt = [:]
        state.placeClock.validUntil[member(1)] = .seconds(600)
        expectInvariantsHold(state)

        _ = observeOnMain(
            &state, [chromeApp([Fixtures.window(62, frame(1)), Fixtures.window(63, frame(0))], pid: 601)], at: 10)

        #expect(memberID(of: 63, in: state) != member(1))
        #expect(state.waitingPlaces.map(\.member) == [member(1)])
    }

    @Test func `nothing fills from a provisional place`() throws {
        var state = Fixtures.launchedState(apps: [
            chromeApp([Fixtures.window(61, frame(0)), Fixtures.window(62, frame(1))], pid: 601)
        ])
        _ = observeOnMain(&state, [chromeApp([Fixtures.window(62, frame(1))], pid: 601)], at: 5)
        try #require(state.waitingPlaces.map(\.isProvisional) == [true])

        _ = observeOnMain(
            &state,
            [chromeApp([Fixtures.window(62, frame(1))], pid: 601), chromeApp([Fixtures.window(91, frame(0))])],
            at: 6)

        #expect(memberID(of: 91, in: state) != member(1))
        #expect(state.waitingPlaces.map(\.member) == [member(1)])
    }

    @Test func `nothing fills from an expired place`() throws {
        var state = try quitOnMain(1)

        _ = observeOnMain(&state, [newChrome([91])], at: 601)

        #expect(memberID(of: 91, in: state) != nil)
        #expect(memberID(of: 91, in: state) != member(1))
        #expect(state.waitingPlaces.isEmpty)
    }

    enum Mode: CaseIterable {
        case showAll, buildMode, namePrompt
    }

    @Test(arguments: Mode.allCases)
    func `a window seen during show all, in build mode or with a name prompt open joins as today and never fills later`(
        mode: Mode
    ) throws {
        var state = try quitOnMain(1)
        switch mode {
        case .showAll: run(&state, .showAll)
        case .buildMode: run(&state, .setBuildMode(true))
        case .namePrompt:
            run(&state, .newWorkspace)
            try #require(state.namePrompt != nil)
        }

        _ = observeOnMain(&state, [newChrome([91])], at: 10)
        let joined = try #require(memberID(of: 91, in: state))
        switch mode {
        case .showAll: run(&state, .showAll)
        case .buildMode: run(&state, .setBuildMode(false))
        case .namePrompt:
            if let prompt = state.namePrompt { run(&state, .rename(prompt, to: "")) }
            run(&state, .setBuildMode(false))
        }
        _ = observeOnMain(&state, [newChrome([91])], at: 12)

        #expect(joined != member(1))
        #expect(memberID(of: 91, in: state) == joined)
        #expect(state.waitingPlaces.map(\.member) == [member(1)])
    }

    // MARK: - A place, then a rule, then a seat

    @Test func `a quiet rule's app fills its place in a hidden workspace, and its extra window follows the rule`()
        throws
    {
        var state = try quitChromes([2])
        run(&state, .appRulesChanged(rules: [AppRule(app: chrome, workspace: 1, switch: false)]))
        let desk = state.desk

        let effects = observe(
            &state,
            [
                chromeApp([
                    Fixtures.window(92, hiddenFrame, title: "News"),
                    Fixtures.window(94, Frame(x: 200, y: 100, width: 700, height: 500)),
                ])
            ],
            at: quitTime + .seconds(3))

        let news = try windowKey(of: 92, in: state)
        #expect(membership(of: 92, in: state)?.0 == workspace(2))
        #expect(membership(of: 92, in: state)?.1 == member(2))
        #expect(membership(of: 94, in: state)?.0 == workspace(1))
        #expect(state.windows[news]?.visibility == .parked(lastShown: hiddenFrame))
        #expect(parkCount(effects, of: news) == 1)
        #expect(restoreCount(effects, of: news) == 0)
        #expect(state.desk == desk)
        #expect(announces(effects) == ["Chrome → Workspace 3 (hidden)\nChrome opened in Workspace 1"])
    }

    @Test func `a switch rule switches no display for a filled window`() throws {
        var state = try quitChromes([2])
        run(&state, .appRulesChanged(rules: [AppRule(app: chrome, workspace: 3, switch: true)]))
        let desk = state.desk
        let focusedDisplay = state.focusedDisplay

        let effects = observe(
            &state, [chromeApp([Fixtures.window(92, hiddenFrame, title: "News")])], at: quitTime + .seconds(3))

        let news = try windowKey(of: 92, in: state)
        #expect(memberID(of: 92, in: state) == member(2))
        #expect(state.windows[news]?.visibility == .parked(lastShown: hiddenFrame))
        #expect(state.desk == desk)
        #expect(state.focusedDisplay == focusedDisplay)
        #expect(effects.allSatisfy { if case .focus = $0 { false } else { true } })
    }

    @Test func `a seated app's filled window keeps its recalled zone, not the seat's`() throws {
        var state = try quitChromes([1], seats: [ZoneID(rawValue: 2): [chrome]])

        let effects = observe(
            &state,
            [chromeApp([Fixtures.window(91, Frame(x: 600, y: -1000, width: 900, height: 700), title: "Docs")])],
            at: quitTime + .seconds(3))

        let docs = try windowKey(of: 91, in: state)
        #expect(memberID(of: 91, in: state) == member(1))
        #expect(
            state.workspaces[0].arrangements[state.currentConfiguration]?.placements[member(1)]
                == .zone(id: ZoneID(rawValue: 1), display: external.id))
        #expect(state.windows[docs]?.visibility == .shown(frame: externalLeftHalf))
        #expect(restoreCount(effects, of: docs) == 1)
    }

    @Test func `a window filled into an accordion zone takes the last edge, restored once`() throws {
        // Zone 1 of workspace 1, marked vertical, holds Chrome's window 61
        // (member and key 1) and Notes' window 21 (member and key 4).
        var state = chromes([1])
        let configuration = state.currentConfiguration
        state.workspaces[0].arrangements[configuration]?.zoneLayout?.zones[0].accordion = .vertical
        let notesApp = BundleID(rawValue: "com.apple.Notes")
        let notes = state.nextIDs.mintWindowKey()
        let notesMember = state.nextIDs.mintMemberID()
        state.workspaces[0].members[notesMember] = Member(
            id: notesMember, app: notesApp, window: notes, fingerprint: nil)
        state.workspaces[0].arrangements[configuration]?.placements[notesMember] = .zone(
            id: ZoneID(rawValue: 1), display: external.id)
        state.windows[notes] = TrackedWindow(
            key: notes, binding: LiveBinding(pid: 502, processStart: 5_020, windowID: 21),
            fingerprint: Fingerprint(app: notesApp, title: "Note"), display: external.id,
            visibility: .shown(frame: externalLeftHalf), isLeftAlone: false)
        let notesWindow = Fixtures.window(21, externalLeftHalf, title: "Note")
        _ = observe(&state, [self.notesApp([notesWindow])], at: quitTime)
        try #require(state.waitingPlaces.map(\.member) == [member(1)])

        let effects = observe(
            &state,
            [chromeApp([Fixtures.window(91, externalLeftHalf, title: "Docs")]), self.notesApp([notesWindow])],
            at: quitTime + .seconds(3))

        let docs = try windowKey(of: 91, in: state)
        #expect(memberID(of: 91, in: state) == member(1))
        #expect(state.windows[notes]?.visibility == .shown(frame: Frame(x: -242, y: -1050, width: 960, height: 1020)))
        #expect(state.windows[docs]?.visibility == .shown(frame: Frame(x: -242, y: -1020, width: 960, height: 1020)))
        #expect(restoreCount(effects, of: docs) == 1)
    }

    // MARK: - One observation

    @Test func `a quit and the new process's window seen in one observation are captured, then filled`() throws {
        var state = chromes([1])

        let effects = observe(
            &state, [chromeApp([Fixtures.window(91, externalLeftHalf, title: "Docs")])], at: quitTime)

        #expect(memberID(of: 91, in: state) == member(1))
        #expect(state.waitingPlaces.isEmpty)
        #expect(announces(effects) == ["Chrome → Workspace 1"])
    }

    @Test func `with a fill and a quiet rule's newcomer, one announcement: the fill line, then the rule's`() throws {
        var state = try quitChromes([1])
        run(
            &state,
            .appRulesChanged(rules: [AppRule(app: BundleID(rawValue: "com.apple.Notes"), workspace: 3, switch: false)]))

        let effects = observe(
            &state,
            [
                chromeApp([Fixtures.window(91, externalLeftHalf, title: "Docs")]),
                notesApp([Fixtures.window(21, Frame(x: -142, y: -950, width: 960, height: 630))]),
            ],
            at: quitTime + .seconds(3))

        let docs = try windowKey(of: 91, in: state)
        let notes = try windowKey(of: 21, in: state)
        #expect(announces(effects) == ["Chrome → Workspace 1\nNotes opened in Workspace 3 (hidden)"])
        #expect(effects.last == .announce("Chrome → Workspace 1\nNotes opened in Workspace 3 (hidden)"))
        #expect(restoreCount(effects, of: docs) == 1)
        #expect(parkCount(effects, of: docs) == 0)
        #expect(parkCount(effects, of: notes) == 1)
    }

    // MARK: - Both start orders

    private let otherBoot = BootSessionID(rawValue: 1_763_424_000_000_000)
    private let launchTime = Duration.seconds(1_000)

    private func relaunch(_ persisted: WorkspaceState, apps: [ObservedApp]) -> WorkspaceState {
        var state = WorkspaceState()
        _ = state.handle(
            .launched(
                persisted: persisted,
                observation: Fixtures.observation(displays: Fixtures.arrangementA, apps: apps, time: launchTime),
                bootSession: otherBoot))
        expectInvariantsHold(state)
        return state
    }

    @Test func `after a reboot both start orders give the same desk`() {
        let restored = chromeApp([
            Fixtures.window(91, externalLeftHalf, title: "Docs"),
            Fixtures.window(92, hiddenFrame, title: "News"),
            Fixtures.window(93, builtInFrame, title: "Mail"),
        ])
        let appsFirst = relaunch(chromes(), apps: [restored])
        var kokoFirst = relaunch(chromes(), apps: [])
        #expect(kokoFirst.waitingPlaces.count == 3)

        _ = observe(&kokoFirst, [restored], at: launchTime + .seconds(5))

        #expect(kokoFirst.waitingPlaces.isEmpty)
        #expect(kokoFirst.desk == appsFirst.desk)
        #expect(kokoFirst.workspaces == appsFirst.workspaces)
        #expect(kokoFirst.windows.mapValues(\.binding) == appsFirst.windows.mapValues(\.binding))
        #expect(kokoFirst.windows.mapValues(\.visibility) == appsFirst.windows.mapValues(\.visibility))
        #expect(kokoFirst.windows.mapValues(\.display) == appsFirst.windows.mapValues(\.display))
    }
}
