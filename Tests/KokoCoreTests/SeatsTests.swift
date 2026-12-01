import CoreGraphics
import KokoCore
import Testing

/// Seats: the apps a workspace's variant names for each of its zones,
/// recorded by a snap and given to the app's windows that open in or join
/// the workspace.
struct SeatsTests {
    private let chromeFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let otherFrame = Frame(x: 600, y: 200, width: 800, height: 500)
    private let notesFrame = Frame(x: 100, y: 100, width: 600, height: 400)
    /// Chrome's title bar at `chromeFrame`.
    private let chromeTitleBar = CGPoint(x: 400, y: 70)
    /// The halves of the main display's visible frame.
    private let leftHalf = Frame(x: 0, y: 33, width: 756, height: 949)
    private let rightHalf = Frame(x: 756, y: 33, width: 756, height: 949)
    /// One point inside the bottom-right corner of the main display's visible frame.
    private let parkPoint = CGPoint(x: 1511, y: 981)
    private let main = Fixtures.mainDisplay.id
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)

    private let chrome = BundleID(rawValue: "com.google.Chrome")
    private let notes = BundleID(rawValue: "com.apple.Notes")
    private let vsCode = BundleID(rawValue: "com.microsoft.VSCode")
    private let gitHub = BundleID(rawValue: "com.github.GitHubClient")

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }
    private func member(_ rawValue: Int) -> MemberID { MemberID(rawValue: rawValue) }
    private func chrome(_ windowID: UInt32, pid: Int32 = 601) -> LiveBinding {
        LiveBinding(pid: pid, processStart: Double(pid) * 10, windowID: windowID)
    }

    private func chromeApp(_ windows: [WindowCandidate], pid: Int32 = 601) -> ObservedApp {
        Fixtures.app(pid: pid, bundleID: chrome.rawValue, windows: windows)
    }

    private func notesApp(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 502, bundleID: notes.rawValue, windows: windows)
    }

    /// Workspace 1 in Halves on the main display with Chrome's window 61
    /// (key and member 1) and the windows of `others`, all free, nothing
    /// focused yet.
    private func desk(others: [ObservedApp] = []) -> WorkspaceState {
        let state = Fixtures.launchedState(apps: [chromeApp([Fixtures.window(61, chromeFrame)])] + others)
        expectInvariantsHold(state)
        return state
    }

    private func arrangement(_ state: WorkspaceState, of workspace: WorkspaceID? = nil) -> Arrangement? {
        state.workspaces.first { $0.id == (workspace ?? state.desk.shown[main]) }?
            .arrangements[state.currentConfiguration]
    }

    private func zones(_ state: WorkspaceState, of workspace: WorkspaceID? = nil) throws -> [ZoneID] {
        try #require(arrangement(state, of: workspace)?.zoneLayout).zones.map(\.id)
    }

    private func placement(_ state: WorkspaceState, _ rawValue: Int, in workspace: WorkspaceID? = nil) -> Placement? {
        arrangement(state, of: workspace)?.placements[member(rawValue)]
    }

    /// Focuses window `windowID` of `pid`, then puts it in zone `number` with
    /// ⌃⌥⌘F-n, or with `koko zone n --window front --seat` when `seats` is
    /// set, which also seats its app there.
    private func put(
        _ state: inout WorkspaceState, pid: Int32 = 601, window windowID: UInt32, inZone number: Int,
        seats: Bool = false
    ) {
        _ = state.handle(.activated(pid: pid, focusedWindow: windowID))
        _ = state.handle(.putFrontWindowInZone(number, seats: seats))
        expectInvariantsHold(state)
    }

    /// Grabs Chrome's window `windowID` at `frame` by its title bar and drops
    /// it with the cursor at `cursor`, with ⇧ held when `shift` is set.
    private func drag(
        _ state: inout WorkspaceState, window windowID: UInt32, at frame: Frame, to cursor: CGPoint,
        shift: Bool = false
    ) -> [Effect] {
        let titleBar = CGPoint(x: frame.x + 360, y: frame.y + 10)
        _ = state.handle(
            .pointer(.down(location: titleBar, window: Fixtures.listed(windowID, pid: 601, bounds: frame))))
        let dropped = Frame(
            x: frame.x + cursor.x - titleBar.x, y: frame.y + cursor.y - titleBar.y, width: frame.width,
            height: frame.height)
        _ = state.handle(.pointer(.dragged(location: cursor, frame: dropped)))
        if shift { _ = state.handle(.pointer(.shiftChanged(isShiftDown: true))) }
        let effects = state.handle(.pointer(.up(location: cursor, frame: dropped)))
        expectInvariantsHold(state)
        return effects
    }

    /// Resizes Chrome's window `windowID` from `frame` to `resized`, grabbed
    /// at an edge and dropped there.
    private func resize(_ state: inout WorkspaceState, window windowID: UInt32, from frame: Frame, to resized: Frame)
        -> [Effect]
    {
        let edge = CGPoint(x: frame.x + 1, y: frame.y + frame.height / 2)
        _ = state.handle(.pointer(.down(location: edge, window: Fixtures.listed(windowID, pid: 601, bounds: frame))))
        let cursor = CGPoint(x: resized.x + 1, y: resized.y + resized.height / 2)
        _ = state.handle(.pointer(.dragged(location: cursor, frame: resized)))
        let effects = state.handle(.pointer(.up(location: cursor, frame: resized)))
        expectInvariantsHold(state)
        return effects
    }

    private func observe(
        _ state: inout WorkspaceState, _ apps: [ObservedApp], displays: [Display]? = nil,
        isLeftMouseDown: Bool = false, time: Duration = .zero
    ) -> [Effect] {
        var observation = Fixtures.observation(displays: displays ?? [Fixtures.mainDisplay], apps: apps, time: time)
        observation.isLeftMouseDown = isLeftMouseDown
        let effects = state.handle(.observed(observation))
        expectInvariantsHold(state)
        return effects
    }

    /// Adds workspace 2, empty and hidden, with workspace 1 shown again.
    private func addWorkspace2(_ state: inout WorkspaceState) {
        _ = state.handle(.newWorkspace)
        if let prompt = state.namePrompt { _ = state.handle(.rename(prompt, to: "")) }
        _ = state.handle(.setBuildMode(false))
        _ = state.handle(.switchTo(workspace1))
        expectInvariantsHold(state)
    }

    // MARK: Recording

    @Test
    func
        `outside build mode a drop on a zone, ⌃⌥⌘F1 and koko zone only place the window: the seats stay as they were`()
        throws
    {
        var state = desk()
        _ = state.handle(.seatApp(notes, zone: 2, variant: 0, in: state.shownID(on: main)))
        let right = try zones(state)[1]
        var pressed = state
        var byKey = state

        _ = drag(&state, window: 61, at: chromeFrame, to: CGPoint(x: 300, y: 300))
        put(&pressed, window: 61, inZone: 1)
        _ = byKey.handle(.putWindowInZone(key(1), zone: 1))

        let left = try zones(state)[0]
        for snapped in [state, pressed, byKey] {
            expectInvariantsHold(snapped)
            #expect(placement(snapped, 1) == .zone(id: left, display: main))
            #expect(arrangement(snapped)?.seats == [right: [notes]])
        }
        let effects = observe(
            &state, [chromeApp([Fixtures.window(61, leftHalf), Fixtures.window(62, otherFrame)])])
        #expect(placement(state, 2) == .free(frame: otherFrame, display: main))
        #expect(effects == [])
    }

    @Test
    func
        `in build mode a drop on a zone of the build display seats its app there, and the app's next window opening on that display is restored to the zone`()
        throws
    {
        var state = desk()
        _ = state.handle(.setBuildMode(true))

        _ = drag(&state, window: 61, at: chromeFrame, to: CGPoint(x: 300, y: 300))

        let left = try zones(state)[0]
        #expect(arrangement(state)?.seats == [left: [chrome]])
        _ = state.handle(.setBuildMode(false))
        let effects = observe(
            &state, [chromeApp([Fixtures.window(61, leftHalf), Fixtures.window(62, otherFrame)])])
        #expect(placement(state, 2) == .zone(id: left, display: main))
        #expect(effects == [.restore(window: key(2), binding: chrome(62), frame: leftHalf)])
        #expect(state.windows[key(2)]?.visibility == .shown(frame: leftHalf))
    }

    @Test func `in build mode ⌃⌥⌘F1 seats the front window's app in zone 1, as a drop does`() throws {
        var pressed = desk()
        _ = pressed.handle(.setBuildMode(true))
        var dropped = pressed

        put(&pressed, window: 61, inZone: 1)
        _ = drag(&dropped, window: 61, at: chromeFrame, to: CGPoint(x: 300, y: 300))

        #expect(arrangement(pressed)?.seats == [try zones(pressed)[0]: [chrome]])
        #expect(pressed.workspaces.map(\.arrangements) == dropped.workspaces.map(\.arrangements))
    }

    @Test
    func
        `on fixture A a snap in build mode on the display that is not the build display seats nothing, and one on the build display seats`()
        throws
    {
        var state = TwoDisplayDesk.launched()
        TwoDisplayDesk.focus(TwoDisplayDesk.external.id, in: &state)
        _ = state.handle(.setBuildMode(true))
        let macBook = try #require(state.desk.shown[TwoDisplayDesk.macBook.id])
        let aw = try #require(state.desk.shown[TwoDisplayDesk.external.id])

        _ = state.handle(.putWindowInZone(key(1), zone: 1))
        _ = state.handle(.putWindowInZone(key(2), zone: 2))

        expectInvariantsHold(state)
        let macBookLeft = try zones(state, of: macBook)[0]
        #expect(placement(state, 1, in: macBook) == .zone(id: macBookLeft, display: TwoDisplayDesk.macBook.id))
        #expect(arrangement(state, of: macBook)?.seats == [:])
        #expect(arrangement(state, of: aw)?.seats == [try zones(state, of: aw)[1]: [notes]])
    }

    @Test
    func
        `koko zone --seat places and seats outside build mode, by key and in front, and the app's next window opens in that seat`()
        throws
    {
        var state = desk()
        var pressed = state
        _ = state.handle(.putWindowInZone(key(1), zone: 1, seats: true))
        put(&pressed, window: 61, inZone: 1, seats: true)
        expectInvariantsHold(state)
        let left = try zones(state)[0]
        #expect(arrangement(state)?.seats == [left: [chrome]])
        #expect(pressed.workspaces.map(\.arrangements) == state.workspaces.map(\.arrangements))

        let effects = observe(&state, [chromeApp([Fixtures.window(61, leftHalf), Fixtures.window(62, otherFrame)])])

        #expect(placement(state, 2) == .zone(id: left, display: main))
        #expect(effects == [.restore(window: key(2), binding: chrome(62), frame: leftHalf)])
    }

    @Test func `outside build mode a shift-drop and an outer-edge resize keep a koko seat seat`() throws {
        var state = Fixtures.launchedState(apps: [
            chromeApp([Fixtures.window(61, chromeFrame), Fixtures.window(62, otherFrame)])
        ])
        _ = state.handle(.seatApp(chrome, zone: 2, variant: 0, in: state.shownID(on: main)))
        let right = try zones(state)[1]
        put(&state, window: 61, inZone: 1)

        _ = drag(&state, window: 61, at: leftHalf, to: CGPoint(x: 500, y: 400), shift: true)
        #expect(arrangement(state)?.seats == [right: [chrome]])
        put(&state, window: 61, inZone: 1)
        _ = resize(&state, window: 61, from: leftHalf, to: Frame(x: 100, y: 33, width: 656, height: 949))
        #expect(placement(state, 1).map { if case .free = $0 { true } else { false } } == true)
        #expect(arrangement(state)?.seats == [right: [chrome]])
    }

    /// More than 10 min after a quit seen at time 0: its waiting places have expired.
    private let afterPlaceExpired = Duration.seconds(601)

    @Test func `a seat outlives its window: after the app quits, its next window opens in the zone`() throws {
        var state = desk()
        put(&state, window: 61, inZone: 1, seats: true)
        let left = try zones(state)[0]

        _ = observe(&state, [])
        #expect(state.windows.isEmpty)
        #expect(arrangement(state)?.seats == [left: [chrome]])

        // After the quit's waiting place expired, so the window does not fill it.
        let effects = observe(&state, [chromeApp([Fixtures.window(63, otherFrame)], pid: 602)], time: afterPlaceExpired)

        #expect(placement(state, 2) == .zone(id: left, display: main))
        #expect(effects == [.restore(window: key(2), binding: chrome(63, pid: 602), frame: leftHalf)])
    }

    /// TextEdit opened from the Dock first shows its Open panel, which koko
    /// manages, and ⌘N closes the panel as the document window opens at its
    /// own frame: in one scan, or with a scan between them.
    @Test(arguments: [true, false])
    func
        `a seated app's launch panel that closes as its next window opens leaves that window in the zone, restored to the zone's frame`(
            inOneScan: Bool
        ) throws
    {
        let documentFrame = Frame(x: 146, y: 71, width: 586, height: 488)
        var state = desk()
        put(&state, window: 61, inZone: 1, seats: true)
        let left = try zones(state)[0]
        _ = observe(&state, [])
        // After the quit's waiting place expired, so the panel does not fill it.
        let panel = observe(&state, [chromeApp([Fixtures.window(71, otherFrame)], pid: 602)], time: afterPlaceExpired)
        #expect(panel == [.restore(window: key(2), binding: chrome(71, pid: 602), frame: leftHalf)])
        if !inOneScan { _ = observe(&state, [chromeApp([], pid: 602)], time: afterPlaceExpired) }

        let effects = observe(
            &state, [chromeApp([Fixtures.window(72, documentFrame)], pid: 602)], time: afterPlaceExpired)

        #expect(state.windows.mapValues(\.binding) == [key(3): chrome(72, pid: 602)])
        #expect(placement(state, 3) == .zone(id: left, display: main))
        #expect(effects == [.restore(window: key(3), binding: chrome(72, pid: 602), frame: leftHalf)])
        #expect(state.windows[key(3)]?.visibility == .shown(frame: leftHalf))
    }

    @Test
    func
        `two apps snapped to one zone in build mode are both seated there in the order they were snapped, and a new window of either stacks there`()
        throws
    {
        let vsCodeApp = { (windows: [WindowCandidate]) in
            Fixtures.app(pid: 701, bundleID: "com.microsoft.VSCode", windows: windows)
        }
        let gitHubApp = { (windows: [WindowCandidate]) in
            Fixtures.app(pid: 702, bundleID: "com.github.GitHubClient", windows: windows)
        }
        var state = Fixtures.launchedState(apps: [
            vsCodeApp([Fixtures.window(71, chromeFrame)]), gitHubApp([Fixtures.window(72, otherFrame)]),
        ])
        _ = state.handle(.setBuildMode(true))
        put(&state, pid: 701, window: 71, inZone: 2)
        put(&state, pid: 702, window: 72, inZone: 2)
        _ = state.handle(.setBuildMode(false))
        let right = try zones(state)[1]
        #expect(arrangement(state)?.seats == [right: [vsCode, gitHub]])

        let effects = observe(
            &state,
            [
                vsCodeApp([Fixtures.window(71, rightHalf), Fixtures.window(74, chromeFrame)]),
                gitHubApp([Fixtures.window(72, rightHalf), Fixtures.window(73, otherFrame)]),
            ])

        #expect(placement(state, 3) == .zone(id: right, display: main))
        #expect(placement(state, 4) == .zone(id: right, display: main))
        #expect(
            effects == [
                .restore(
                    window: key(3), binding: LiveBinding(pid: 701, processStart: 7_010, windowID: 74), frame: rightHalf),
                .restore(
                    window: key(4), binding: LiveBinding(pid: 702, processStart: 7_020, windowID: 73), frame: rightHalf),
            ])
        #expect(arrangement(state)?.seats == [right: [vsCode, gitHub]])
    }

    @Test
    func
        `in build mode, snapping the app's window to another zone moves its seat; a shift-drop or an outer-edge resize removes it unless another window of the app is in a zone`()
        throws
    {
        var state = Fixtures.launchedState(apps: [
            chromeApp([Fixtures.window(61, chromeFrame), Fixtures.window(62, otherFrame)])
        ])
        _ = state.handle(.setBuildMode(true))
        let (left, right) = (try zones(state)[0], try zones(state)[1])
        put(&state, window: 61, inZone: 1)
        #expect(arrangement(state)?.seats == [left: [chrome]])

        put(&state, window: 62, inZone: 2)
        #expect(arrangement(state)?.seats == [right: [chrome]])

        _ = drag(&state, window: 62, at: rightHalf, to: CGPoint(x: 1_200, y: 400), shift: true)
        #expect(placement(state, 2).map { if case .free = $0 { true } else { false } } == true)
        #expect(arrangement(state)?.seats == [left: [chrome]])

        _ = drag(&state, window: 61, at: leftHalf, to: CGPoint(x: 500, y: 400), shift: true)
        #expect(arrangement(state)?.seats == [:])

        put(&state, window: 61, inZone: 1)
        #expect(arrangement(state)?.seats == [left: [chrome]])
        _ = resize(&state, window: 61, from: leftHalf, to: Frame(x: 100, y: 33, width: 656, height: 949))
        #expect(placement(state, 1).map { if case .free = $0 { true } else { false } } == true)
        #expect(arrangement(state)?.seats == [:])
    }

    @Test
    func `in build mode a shift-drop of an app with no seat seats nothing, even with another of its windows in a zone`()
        throws
    {
        var state = Fixtures.launchedState(apps: [
            chromeApp([Fixtures.window(61, chromeFrame), Fixtures.window(62, otherFrame)])
        ])
        _ = state.handle(.setBuildMode(true))
        put(&state, window: 61, inZone: 1)
        put(&state, window: 62, inZone: 2)
        // A hand edit of settings.json that removed Chrome's seat.
        state.workspaces[0].arrangements[state.currentConfiguration]?.seats = [:]
        expectInvariantsHold(state)

        _ = drag(&state, window: 62, at: rightHalf, to: CGPoint(x: 1_200, y: 400), shift: true)

        #expect(placement(state, 2).map { if case .free = $0 { true } else { false } } == true)
        #expect(arrangement(state)?.seats == [:])
    }

    // MARK: Sending

    @Test(arguments: ["⌃⌥⌘⇧2", "koko send --window"])
    func `sending a seated app's last zoned window away keeps the seats of both workspaces`(by row: String) throws {
        var state = desk()
        addWorkspace2(&state)
        put(&state, window: 61, inZone: 1, seats: true)
        let left = try zones(state)[0]
        let right2 = try zones(state, of: workspace2)[1]
        state.workspaces[1].arrangements[state.currentConfiguration]?.seats = [right2: [notes]]
        expectInvariantsHold(state)

        if row == "⌃⌥⌘⇧2" {
            _ = state.handle(.sendFrontWindow(toNumber: 2))
        } else {
            _ = state.handle(.sendWindow(key(1), to: workspace2))
        }

        expectInvariantsHold(state)
        #expect(state.workspaces[1].members[member(1)] != nil)
        #expect(arrangement(state, of: workspace1)?.seats == [left: [chrome]])
        #expect(arrangement(state, of: workspace2)?.seats == [right2: [notes]])
    }

    @Test(arguments: ["an observation", "a ⇧-drop"])
    func `on fixture A a seated app's window crossing to the other display keeps the seats of both workspaces`(
        by row: String
    ) throws {
        var state = TwoDisplayDesk.launched()
        let macBook = try #require(state.desk.shown[TwoDisplayDesk.macBook.id])
        let aw = try #require(state.desk.shown[TwoDisplayDesk.external.id])
        _ = state.handle(.putWindowInZone(key(1), zone: 1, seats: true))
        _ = state.handle(.seatApp(notes, zone: 2, variant: 0, in: state.shownID(on: TwoDisplayDesk.external.id)))
        let terminalSeat = try #require(arrangement(state, of: macBook)?.seats)
        let notesSeat = try #require(arrangement(state, of: aw)?.seats)
        #expect(!terminalSeat.isEmpty && !notesSeat.isEmpty)
        expectInvariantsHold(state)

        if row == "an observation" {
            _ = observeOnA(
                &state,
                [
                    terminalApp([Fixtures.window(11, onTheExternal)]),
                    notesApp([Fixtures.window(21, TwoDisplayDesk.notesFrame)]),
                ])
        } else {
            let titleBar = CGPoint(x: macBookLeft.x + 100, y: macBookLeft.y + 10)
            let dropped = Frame(
                x: onTheExternal.x, y: onTheExternal.y, width: macBookLeft.width, height: macBookLeft.height)
            let cursor = CGPoint(x: dropped.x + 100, y: dropped.y + 10)
            let listed = Fixtures.listed(11, pid: 501, bounds: macBookLeft)
            _ = state.handle(.pointer(.down(location: titleBar, window: listed)))
            _ = state.handle(.pointer(.dragged(location: cursor, frame: dropped)))
            _ = state.handle(.pointer(.shiftChanged(isShiftDown: true)))
            _ = state.handle(.pointer(.up(location: cursor, frame: dropped)))
        }

        expectInvariantsHold(state)
        // Another app's move is put back; only the drop changes the window's workspace.
        let owner = row == "an observation" ? macBook : aw
        #expect(state.workspaces.first { $0.id == owner }?.members[member(1)] != nil)
        #expect(arrangement(state, of: macBook)?.seats == terminalSeat)
        #expect(arrangement(state, of: aw)?.seats == notesSeat)
    }

    @Test
    func
        `a send to a hidden workspace that seats the app gives the zone, parks the window, and the next switch restores it to the zone`()
        throws
    {
        var state = desk()
        addWorkspace2(&state)
        let target = try zones(state, of: workspace2)[1]
        state.workspaces[1].arrangements[state.currentConfiguration]?.seats = [target: [chrome]]
        _ = state.handle(.activated(pid: 601, focusedWindow: 61))
        expectInvariantsHold(state)

        let sent = state.handle(.sendFrontWindow(toNumber: 2))

        expectInvariantsHold(state)
        #expect(placement(state, 1, in: workspace2) == .zone(id: target, display: main))
        #expect(
            sent == [
                .park(window: key(1), binding: chrome(61), position: parkPoint),
                .announce("com.google.Chrome went to zone 2 (seat) of Workspace 2"), .activateKoko,
            ])

        let switched = state.handle(.switchTo(workspace2))

        expectInvariantsHold(state)
        #expect(switched.first == .restore(window: key(1), binding: chrome(61), frame: rightHalf))
    }

    // MARK: Seating windows

    @Test func `a window of an app no zone seats joins as today, free where it opened, and nothing moves`() {
        var state = desk()
        put(&state, window: 61, inZone: 1, seats: true)

        let effects = observe(
            &state, [chromeApp([Fixtures.window(61, leftHalf)]), notesApp([Fixtures.window(21, notesFrame)])])

        #expect(effects == [])
        #expect(placement(state, 2) == .free(frame: notesFrame, display: main))
    }

    /// A new window that is minimized is not managed until it is restored
    /// (eligibility), so the left-alone newcomer here is one of a hidden app,
    /// which a minimized window would be like.
    @Test func `a new window of a seated app that opens minimized gets the zone and no effect`() throws {
        var state = desk()
        put(&state, window: 61, inZone: 1, seats: true)
        let minimized = observe(
            &state,
            [chromeApp([Fixtures.window(61, leftHalf), Fixtures.window(62, otherFrame, isMinimized: true)])])
        #expect(minimized == [])
        #expect(state.windows.count == 1)

        let effects = observe(
            &state,
            [
                chromeApp([
                    Fixtures.window(61, leftHalf, isAppHidden: true),
                    Fixtures.window(62, otherFrame, isAppHidden: true),
                ])
            ])

        #expect(effects == [])
        #expect(placement(state, 2) == .zone(id: try zones(state)[0], display: main))
        #expect(state.windows[key(2)]?.visibility == .shown(frame: otherFrame))
    }

    @Test
    func
        `a relaunch and a first launch seat nothing: windows that join there keep free placements and get no effect`()
        throws
    {
        var persisted = desk()
        put(&persisted, window: 61, inZone: 1, seats: true)
        let left = try zones(persisted)[0]
        var relaunched = WorkspaceState()

        let relaunch = relaunched.handle(
            .launched(
                persisted: persisted,
                observation: Fixtures.observation(apps: [chromeApp([Fixtures.window(61, chromeFrame)])]),
                bootSession: BootSessionID(rawValue: 1_763_424_000_000_000)))

        expectInvariantsHold(relaunched)
        #expect(relaunch == [])
        #expect(arrangement(relaunched)?.seats == [left: [chrome]])
        #expect(placement(relaunched, 2) == .free(frame: chromeFrame, display: main))

        var launched = WorkspaceState()
        let halves = [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)]
        let firstLaunch = launched.handle(
            .launched(
                persisted: nil,
                observation: Fixtures.observation(apps: [chromeApp([Fixtures.window(61, chromeFrame)])]),
                bootSession: Fixtures.bootSession,
                variants: [
                    1: [
                        VariantDefinition(
                            name: "Variant 1", zones: halves, seats: [VariantSeat(zone: 1, apps: [chrome])])
                    ]
                ]))

        expectInvariantsHold(launched)
        #expect(firstLaunch == [])
        #expect(arrangement(launched)?.seats == [try zones(launched)[0]: [chrome]])
        #expect(placement(launched, 1) == .free(frame: chromeFrame, display: main))
    }

    @Test func `a window rescued while koko runs is restored to its app's seat, not centred`() throws {
        var state = desk()
        put(&state, window: 61, inZone: 1, seats: true)

        let effects = observe(
            &state,
            [
                chromeApp([
                    Fixtures.window(61, leftHalf),
                    Fixtures.window(62, Frame(x: -2_000, y: 100, width: 600, height: 400)),
                ])
            ])

        #expect(placement(state, 2) == .zone(id: try zones(state)[0], display: main))
        #expect(effects == [.restore(window: key(2), binding: chrome(62), frame: leftHalf)])
    }

    @Test func `while building, a seated app's window brought in with ⌘Tab goes to its zone`() throws {
        var state = Fixtures.launchedState(apps: [
            chromeApp([Fixtures.window(61, chromeFrame), Fixtures.window(62, otherFrame)])
        ])
        addWorkspace2(&state)
        put(&state, window: 61, inZone: 1, seats: true)
        _ = state.handle(.activated(pid: 601, focusedWindow: 62))
        _ = state.handle(.sendFrontWindow(toNumber: 2))
        let parked = Frame(x: parkPoint.x, y: parkPoint.y, width: otherFrame.width, height: otherFrame.height)
        _ = observe(&state, [chromeApp([Fixtures.window(62, parked)])])
        let left = try zones(state)[0]
        #expect(arrangement(state)?.seats == [left: [chrome]])
        _ = state.handle(.setBuildMode(true))

        let effects = state.handle(.activated(pid: 601, focusedWindow: 62))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .restore(window: key(2), binding: chrome(62), frame: leftHalf),
                .announce("com.google.Chrome brought into Workspace 1"),
            ])
        #expect(placement(state, 2) == .zone(id: left, display: main))
    }

    @Test func `a ⌘Tab bring-in keeps the seats of both workspaces, the one it leaves too`() throws {
        var state = Fixtures.launchedState(apps: [
            chromeApp([Fixtures.window(61, chromeFrame)]), notesApp([Fixtures.window(21, notesFrame)]),
        ])
        addWorkspace2(&state)
        put(&state, pid: 502, window: 21, inZone: 2, seats: true)
        _ = state.handle(.activated(pid: 601, focusedWindow: 61))
        _ = state.handle(.sendFrontWindow(toNumber: 2))
        let parked = Frame(x: parkPoint.x, y: parkPoint.y, width: chromeFrame.width, height: chromeFrame.height)
        _ = observe(&state, [chromeApp([Fixtures.window(61, parked)]), notesApp([Fixtures.window(21, rightHalf)])])
        let right = try zones(state)[1]
        let left2 = try zones(state, of: workspace2)[0]
        state.workspaces[1].arrangements[state.currentConfiguration]?.seats = [left2: [chrome]]
        _ = state.handle(.setBuildMode(true))
        expectInvariantsHold(state)

        _ = state.handle(.activated(pid: 601, focusedWindow: 61))

        expectInvariantsHold(state)
        #expect(state.workspaces[0].members[member(1)] != nil)
        #expect(arrangement(state, of: workspace1)?.seats == [right: [notes]])
        #expect(arrangement(state, of: workspace2)?.seats == [left2: [chrome]])
    }

    @Test
    func
        `choosing a template moves each seat to the new zone that overlaps its old one most, and a divider move keeps the seats`()
        throws
    {
        let template = { (name: String) in try #require(BuiltInTemplates.all.first { $0.name == name }) }
        var state = desk(others: [notesApp([Fixtures.window(21, notesFrame)])])
        put(&state, window: 61, inZone: 1, seats: true)
        put(&state, pid: 502, window: 21, inZone: 2, seats: true)
        let (left, right) = (try zones(state)[0], try zones(state)[1])

        _ = resize(&state, window: 61, from: leftHalf, to: Frame(x: 0, y: 33, width: 937, height: 949))
        #expect(try zones(state) == [left, right])
        #expect(arrangement(state)?.seats == [left: [chrome], right: [notes]])

        _ = state.handle(.setBuildMode(true))
        _ = state.handle(.chooseTemplate(try template("Thirds"), on: main))
        expectInvariantsHold(state)
        let thirds = try zones(state)
        #expect(arrangement(state)?.seats == [thirds[0]: [chrome], thirds[2]: [notes]])

        _ = state.handle(.chooseTemplate(try template("Full"), on: main))
        expectInvariantsHold(state)
        #expect(arrangement(state)?.seats == [try zones(state)[0]: [chrome, notes]])
    }

    @Test func `the seat restores come after the other restores and before every park in one batch`() {
        let terminal = { (windows: [WindowCandidate]) in
            Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: windows)
        }
        let mail = { (windows: [WindowCandidate]) in
            Fixtures.app(pid: 503, bundleID: "com.apple.mail", windows: windows)
        }
        let mailFrame = notesFrame
        let parked = { (frame: Frame) in
            Frame(x: self.parkPoint.x, y: self.parkPoint.y, width: frame.width, height: frame.height)
        }
        var state = Fixtures.launchedState(apps: [
            terminal([Fixtures.window(11, chromeFrame)]), mail([Fixtures.window(31, mailFrame)]),
        ])
        put(&state, pid: 501, window: 11, inZone: 1, seats: true)
        let minimized = Fixtures.window(31, mailFrame, isMinimized: true)
        _ = observe(&state, [terminal([Fixtures.window(11, leftHalf)]), mail([minimized])])
        _ = state.handle(.newWorkspace)
        _ = observe(
            &state,
            [terminal([Fixtures.window(11, parked(leftHalf)), Fixtures.window(12, otherFrame)]), mail([minimized])])
        _ = state.handle(.setBuildMode(false))
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))
        expectInvariantsHold(state)

        let effects = observe(
            &state,
            [
                terminal([
                    Fixtures.window(11, parked(leftHalf)), Fixtures.window(12, otherFrame),
                    Fixtures.window(13, notesFrame),
                ]),
                mail([Fixtures.window(31, mailFrame)]),
            ])

        let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
        #expect(
            effects == [
                .restore(window: key(1), binding: terminal11, frame: leftHalf),
                .restore(
                    window: key(4), binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 13), frame: leftHalf),
                .park(
                    window: key(3), binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 12),
                    position: parkPoint),
                .focus(window: key(2), binding: LiveBinding(pid: 503, processStart: 5_030, windowID: 31)),
            ])
    }

    // MARK: Multiple displays

    @Test
    func
        `on fixture A a new window opening on the AW2724HF seats in the AW's workspace inside the AW's visible frame, and one opening on the MacBook seats in the MacBook's`()
    {
        var state = TwoDisplayDesk.launched()
        put(&state, pid: 501, window: 11, inZone: 1, seats: true)
        put(&state, pid: 502, window: 21, inZone: 2, seats: true)
        let macBookLeft = Frame(x: 0, y: 33, width: 735, height: 857)
        let externalRight = Frame(x: 718, y: -1_050, width: 960, height: 1_050)

        let effects = observe(
            &state,
            [
                Fixtures.app(
                    pid: 501,
                    windows: [Fixtures.window(11, macBookLeft), Fixtures.window(12, TwoDisplayDesk.terminalFrame)]),
                Fixtures.app(
                    pid: 502, bundleID: "com.apple.Notes",
                    windows: [Fixtures.window(21, externalRight), Fixtures.window(22, TwoDisplayDesk.notesFrame)]),
            ], displays: Fixtures.arrangementA)

        #expect(
            effects == [
                .restore(
                    window: key(3), binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 12),
                    frame: macBookLeft),
                .restore(
                    window: key(4), binding: LiveBinding(pid: 502, processStart: 5_020, windowID: 22),
                    frame: externalRight),
            ])
        #expect(state.windows[key(3)]?.display == TwoDisplayDesk.macBook.id)
        #expect(state.windows[key(4)]?.display == TwoDisplayDesk.external.id)
    }

    @Test
    func
        `on fixture A a send to the workspace the AW2724HF shows that seats the app restores it into that zone on the AW`()
        throws
    {
        var state = TwoDisplayDesk.launched()
        let external = TwoDisplayDesk.external.id
        let aw = try #require(state.desk.shown[external])
        let index = try #require(state.workspaces.firstIndex { $0.id == aw })
        let zone = try zones(state, of: aw)[0]
        state.workspaces[index].arrangements[state.currentConfiguration]?.seats = [
            zone: [BundleID(rawValue: "com.apple.Terminal")]
        ]
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        expectInvariantsHold(state)

        let effects = state.handle(.sendFrontWindow(toNumber: try #require(state.workspaces[index].number)))

        expectInvariantsHold(state)
        let externalLeft = Frame(x: -242, y: -1_050, width: 960, height: 1_050)
        #expect(
            Array(effects.prefix(3)) == [
                .restore(window: key(1), binding: TwoDisplayDesk.terminal11, frame: externalLeft),
                .announce("com.apple.Terminal moved to \(external.key)"),
                .announce("com.apple.Terminal went to zone 1 (seat) of Workspace 2"),
            ])
        #expect(effects.filter { if case .announce = $0 { true } else { false } }.count == 2)
        #expect(placement(state, 1, in: aw) == .zone(id: zone, display: external))
        #expect(state.windows[key(1)]?.visibility == .shown(frame: externalLeft))
    }

    @Test
    func
        `a display configuration seen for the first time starts with the outgoing configuration's seats, and the configuration it left keeps its own`()
        throws
    {
        var state = desk(others: [notesApp([Fixtures.window(21, notesFrame)])])
        let alone = state.currentConfiguration
        put(&state, window: 61, inZone: 1, seats: true)
        let (left, right) = (try zones(state)[0], try zones(state)[1])
        let displays = [Fixtures.mainDisplay, Fixtures.sideDisplay]
        let apps = [chromeApp([Fixtures.window(61, leftHalf)]), notesApp([Fixtures.window(21, notesFrame)])]

        _ = observe(&state, apps, displays: displays)
        _ = observe(&state, apps, displays: displays)
        let withSide = state.currentConfiguration
        #expect(arrangement(state)?.seats == [left: [chrome]])
        put(&state, pid: 502, window: 21, inZone: 2, seats: true)
        #expect(arrangement(state)?.seats == [left: [chrome], right: [notes]])

        _ = observe(&state, apps)

        #expect(state.currentConfiguration == alone)
        #expect(state.workspaces[0].arrangements[alone]?.seats == [left: [chrome]])
        #expect(state.workspaces[0].arrangements[withSide]?.seats == [left: [chrome], right: [notes]])
    }

    // MARK: A seat on the other display

    /// Zone 1 of the MacBook's Halves on fixture A.
    private let macBookLeft = Frame(x: 0, y: 33, width: 735, height: 857)
    /// Zone 2 of the AW2724HF's Halves on fixture A.
    private let externalRight = Frame(x: 718, y: -1_050, width: 960, height: 1_050)
    /// Centred on the AW2724HF.
    private let onTheExternal = Frame(x: 100, y: -900, width: 800, height: 500)

    private func terminalApp(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 501, windows: windows)
    }

    private func terminal(_ windowID: UInt32) -> LiveBinding {
        LiveBinding(pid: 501, processStart: 5_010, windowID: windowID)
    }

    private func notesOnA(_ windowID: UInt32) -> LiveBinding {
        LiveBinding(pid: 502, processStart: 5_020, windowID: windowID)
    }

    private func observeOnA(_ state: inout WorkspaceState, _ apps: [ObservedApp], isLeftMouseDown: Bool = false)
        -> [Effect]
    {
        observe(&state, apps, displays: Fixtures.arrangementA, isLeftMouseDown: isLeftMouseDown)
    }

    /// Arrangement A with the names macOS gives the two displays, so an
    /// announce names them. A name is not part of the configuration.
    private static let namedA = Fixtures.arrangementA.map { display in
        var display = display
        display.name = display.isMain ? "Built-in Retina Display" : "AW2724HF"
        return display
    }

    /// `app` with the name macOS gives it.
    private func named(_ app: ObservedApp, _ name: String) -> ObservedApp {
        var app = app
        app.name = name
        return app
    }

    /// `TwoDisplayDesk.launched()` with Terminal seated in zone 1 of the
    /// MacBook's workspace (`onTheMacBook`), else Notes in zone 2 of the
    /// AW2724HF's, that window then closed while its app runs on, and the
    /// other display focused by a click on its bare desktop. The other app's
    /// window stays where it was.
    private func deskSeatingAway(onTheMacBook: Bool) -> WorkspaceState {
        var state = TwoDisplayDesk.launched()
        if onTheMacBook {
            put(&state, pid: 501, window: 11, inZone: 1, seats: true)
            _ = observeOnA(&state, [terminalApp([]), notesApp([Fixtures.window(21, TwoDisplayDesk.notesFrame)])])
            TwoDisplayDesk.focus(TwoDisplayDesk.external.id, in: &state)
        } else {
            put(&state, pid: 502, window: 21, inZone: 2, seats: true)
            _ = observeOnA(&state, [terminalApp([Fixtures.window(11, TwoDisplayDesk.terminalFrame)]), notesApp([])])
            TwoDisplayDesk.focus(TwoDisplayDesk.macBook.id, in: &state)
        }
        expectInvariantsHold(state)
        return state
    }

    @Test(arguments: [true, false])
    func
        `on fixture A a new window of an app seated in the workspace the MacBook shows, opening on the AW2724HF, goes to that seat on the MacBook, leaves the keyboard alone and says where it went`(
            onTheMacBook: Bool
        ) throws
    {
        var state = deskSeatingAway(onTheMacBook: onTheMacBook)
        let (seatDisplay, openedOn) =
            onTheMacBook
            ? (TwoDisplayDesk.macBook.id, TwoDisplayDesk.external.id)
            : (TwoDisplayDesk.external.id, TwoDisplayDesk.macBook.id)
        let seatWorkspace = try #require(state.desk.shown[seatDisplay])
        let openedWorkspace = try #require(state.desk.shown[openedOn])
        let zone = try zones(state, of: seatWorkspace)[onTheMacBook ? 0 : 1]
        let before = state
        #expect(before.focusedDisplay == openedOn)
        let apps =
            onTheMacBook
            ? [
                named(terminalApp([Fixtures.window(12, onTheExternal)]), "Terminal"),
                named(notesApp([Fixtures.window(21, TwoDisplayDesk.notesFrame)]), "Notes"),
            ]
            : [
                named(terminalApp([Fixtures.window(11, TwoDisplayDesk.terminalFrame)]), "Terminal"),
                named(notesApp([Fixtures.window(22, TwoDisplayDesk.terminalFrame)]), "Notes"),
            ]
        let binding = onTheMacBook ? terminal(12) : notesOnA(22)

        let effects = observe(&state, apps, displays: Self.namedA)

        #expect(placement(state, 3, in: seatWorkspace) == .zone(id: zone, display: seatDisplay))
        #expect(state.workspaces.first { $0.id == openedWorkspace }?.members[member(3)] == nil)
        #expect(state.windows[key(3)]?.display == seatDisplay)
        #expect(
            effects == [
                .restore(window: key(3), binding: binding, frame: onTheMacBook ? macBookLeft : externalRight),
                .announce(
                    onTheMacBook
                        ? "Terminal opened in Workspace 1 on Built-in Retina Display"
                        : "Notes opened in Workspace 2 on AW2724HF"),
            ])
        #expect(state.desk.shown == before.desk.shown)
        #expect(state.desk.previous == before.desk.previous)
        #expect(state.focusedDisplay == openedOn)
        #expect(state.focusedWindow == before.focusedWindow)
        #expect(
            state.workspaces.first { $0.id == seatWorkspace }?.lastFocused
                == before.workspaces.first { $0.id == seatWorkspace }?.lastFocused)
    }

    @Test
    func
        `on fixture A a seated app's new window opening on the other display while the left button is down waits, then goes to its seat once the button is up`()
    {
        var state = deskSeatingAway(onTheMacBook: true)
        let apps = [
            terminalApp([Fixtures.window(12, onTheExternal)]),
            notesApp([Fixtures.window(21, TwoDisplayDesk.notesFrame)]),
        ]

        #expect(observeOnA(&state, apps, isLeftMouseDown: true) == [])
        #expect(state.windows[key(3)] == nil)

        #expect(
            observeOnA(&state, apps) == [
                .restore(window: key(3), binding: terminal(12), frame: macBookLeft),
                .announce("com.apple.Terminal opened in Workspace 1 on \(TwoDisplayDesk.macBook.id.key)"),
            ])
        #expect(state.focusedDisplay == TwoDisplayDesk.external.id)
    }

    @Test
    func
        `on fixture A a seated app's new window stays free where it opened when the workspace that seats it already has a window of that app`()
        throws
    {
        var state = TwoDisplayDesk.launched()
        put(&state, pid: 501, window: 11, inZone: 1, seats: true)
        TwoDisplayDesk.focus(TwoDisplayDesk.external.id, in: &state)
        let aw = state.desk.shown[TwoDisplayDesk.external.id]

        let effects = observeOnA(
            &state,
            [
                terminalApp([Fixtures.window(11, macBookLeft), Fixtures.window(12, onTheExternal)]),
                notesApp([Fixtures.window(21, TwoDisplayDesk.notesFrame)]),
            ])

        #expect(effects == [])
        let macBookWorkspace = state.desk.shown[TwoDisplayDesk.macBook.id]
        #expect(
            placement(state, 1, in: macBookWorkspace)
                == .zone(id: try zones(state, of: macBookWorkspace)[0], display: TwoDisplayDesk.macBook.id))
        #expect(placement(state, 3, in: aw) == .free(frame: onTheExternal, display: TwoDisplayDesk.external.id))
    }

    @Test
    func
        `two new windows of a seated app opening on the other display in one observation: the first goes to the seat, the second stays free where it opened`()
        throws
    {
        var state = deskSeatingAway(onTheMacBook: true)
        let macBookWorkspace = try #require(state.desk.shown[TwoDisplayDesk.macBook.id])
        let aw = try #require(state.desk.shown[TwoDisplayDesk.external.id])
        let second = Frame(x: 200, y: -800, width: 800, height: 500)

        let effects = observeOnA(
            &state,
            [
                terminalApp([Fixtures.window(12, onTheExternal), Fixtures.window(13, second)]),
                notesApp([Fixtures.window(21, TwoDisplayDesk.notesFrame)]),
            ])

        #expect(
            placement(state, 3, in: macBookWorkspace)
                == .zone(id: try zones(state, of: macBookWorkspace)[0], display: TwoDisplayDesk.macBook.id))
        #expect(placement(state, 4, in: aw) == .free(frame: second, display: TwoDisplayDesk.external.id))
        #expect(
            effects == [
                .restore(window: key(3), binding: terminal(12), frame: macBookLeft),
                .announce("com.apple.Terminal opened in Workspace 1 on \(TwoDisplayDesk.macBook.id.key)"),
            ])
    }

    @Test
    func
        `on fixture A a new window of an app seated both where it opened and in the other display's workspace takes the seat where it opened`()
        throws
    {
        var state = TwoDisplayDesk.launched()
        _ = observeOnA(&state, [terminalApp([]), notesApp([Fixtures.window(21, TwoDisplayDesk.notesFrame)])])
        let terminalID = BundleID(rawValue: "com.apple.Terminal")
        let macBookWorkspace = try #require(state.desk.shown[TwoDisplayDesk.macBook.id])
        let aw = try #require(state.desk.shown[TwoDisplayDesk.external.id])
        for (workspace, zoneIndex) in [(macBookWorkspace, 0), (aw, 1)] {
            let index = try #require(state.workspaces.firstIndex { $0.id == workspace })
            let zone = try zones(state, of: workspace)[zoneIndex]
            state.workspaces[index].arrangements[state.currentConfiguration]?.seats = [zone: [terminalID]]
        }
        expectInvariantsHold(state)
        let desk = state.desk

        let effects = observeOnA(
            &state,
            [
                terminalApp([Fixtures.window(12, onTheExternal)]),
                notesApp([Fixtures.window(21, TwoDisplayDesk.notesFrame)]),
            ])

        #expect(
            placement(state, 3, in: aw) == .zone(id: try zones(state, of: aw)[1], display: TwoDisplayDesk.external.id))
        #expect(effects == [.restore(window: key(3), binding: terminal(12), frame: externalRight)])
        #expect(state.workspaces.first { $0.id == macBookWorkspace }?.members[member(3)] == nil)
        #expect(state.desk.shown == desk.shown)
    }

    @Test
    func
        `a new window of an app seated only in a hidden workspace joins where it opened, free, and no display switches`()
        throws
    {
        var state = TwoDisplayDesk.launched()
        _ = observeOnA(&state, [terminalApp([]), notesApp([Fixtures.window(21, TwoDisplayDesk.notesFrame)])])
        TwoDisplayDesk.focus(TwoDisplayDesk.macBook.id, in: &state)
        let macBookWorkspace = try #require(state.desk.shown[TwoDisplayDesk.macBook.id])
        _ = state.handle(.newWorkspace)
        if let prompt = state.namePrompt { _ = state.handle(.rename(prompt, to: "")) }
        _ = state.handle(.setBuildMode(false))
        let hidden = try #require(state.desk.shown[TwoDisplayDesk.macBook.id])
        _ = state.handle(.switchTo(macBookWorkspace))
        let index = try #require(state.workspaces.firstIndex { $0.id == hidden })
        let zone = try zones(state, of: hidden)[0]
        state.workspaces[index].arrangements[state.currentConfiguration]?.seats = [
            zone: [BundleID(rawValue: "com.apple.Terminal")]
        ]
        expectInvariantsHold(state)
        let desk = state.desk
        let aw = try #require(desk.shown[TwoDisplayDesk.external.id])
        #expect(!desk.shown.values.contains(hidden))

        let effects = observeOnA(
            &state,
            [
                terminalApp([Fixtures.window(12, onTheExternal)]),
                notesApp([Fixtures.window(21, TwoDisplayDesk.notesFrame)]),
            ])

        #expect(effects == [])
        let joined = try #require(state.windows.values.first { $0.binding.windowID == 12 }?.key)
        let owner = state.workspaces.first { $0.members.values.contains { $0.window == joined } }?.id
        #expect(owner == aw)
        #expect(state.desk == desk)
    }

    @Test(arguments: ["build mode", "name prompt", "show all", "arrangement B", "left alone"])
    func
        `no seat moves a new window to the other display in build mode (a new workspace's name prompt open, which is also build mode), during show all, in the first scan of arrangement B (same displays, the AW2724HF made main, so the configuration and its seats stay but the scan is not settled), or when it opens left alone`(
            when: String
        ) throws
    {
        var state = deskSeatingAway(onTheMacBook: true)
        let macBookWorkspace = try #require(state.desk.shown[TwoDisplayDesk.macBook.id])
        var displays = Fixtures.arrangementA
        var window = Fixtures.window(12, onTheExternal)
        switch when {
        case "build mode": _ = state.handle(.setBuildMode(true))
        case "name prompt": _ = state.handle(.newWorkspace)
        case "show all": _ = state.handle(.showAll)
        case "arrangement B":
            displays = Fixtures.arrangementB
            window = Fixtures.window(12, Frame(x: 100, y: 100, width: 800, height: 500))
        default: window = Fixtures.window(12, onTheExternal, isAppHidden: true)
        }
        let configuration = state.currentConfiguration
        let view = state.desk.view

        _ = observe(
            &state, [terminalApp([window]), notesApp([Fixtures.window(21, TwoDisplayDesk.notesFrame)])],
            displays: displays)

        #expect(state.currentConfiguration == configuration)
        let joined = try #require(state.windows.values.first { $0.binding.windowID == 12 }?.key)
        let owner = state.workspaces.first { $0.members.values.contains { $0.window == joined } }?.id
        #expect(owner == state.desk.shown[TwoDisplayDesk.external.id])
        #expect(owner != macBookWorkspace)
        #expect(state.windows[joined]?.display == TwoDisplayDesk.external.id)
        #expect(state.desk.view == view)
    }

    @Test(arguments: [true, false])
    func `a relaunch and a first launch move no new window to its seat on the other display`(isRelaunch: Bool) throws {
        let persisted = isRelaunch ? deskSeatingAway(onTheMacBook: true) : nil
        let halves = [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)]
        let variants =
            isRelaunch
            ? [:]
            : [
                1: [
                    VariantDefinition(
                        name: "Variant 1", zones: halves,
                        seats: [VariantSeat(zone: 1, apps: [BundleID(rawValue: "com.apple.Terminal")])])
                ]
            ]
        var state = WorkspaceState()

        let effects = state.handle(
            .launched(
                persisted: persisted,
                observation: Fixtures.observation(
                    displays: Fixtures.arrangementA,
                    apps: [
                        terminalApp([Fixtures.window(12, onTheExternal)]),
                        notesApp([Fixtures.window(21, TwoDisplayDesk.notesFrame)]),
                    ]),
                bootSession: Fixtures.bootSession, variants: variants))

        expectInvariantsHold(state)
        let macBookWorkspace = try #require(state.desk.shown[TwoDisplayDesk.macBook.id])
        let aw = try #require(state.desk.shown[TwoDisplayDesk.external.id])
        #expect(
            state.workspaces.first { $0.id == macBookWorkspace }?.arrangements[state.currentConfiguration]?.seats
                .isEmpty == false)
        let joined = try #require(state.windows.values.first { $0.binding.windowID == 12 }?.key)
        let member = try #require(
            state.workspaces.first { $0.id == aw }?.members.values.first { $0.window == joined }?.id)
        #expect(
            placement(state, member.rawValue, in: aw)
                == .free(frame: onTheExternal, display: TwoDisplayDesk.external.id))
        #expect(effects.allSatisfy { if case .restore(joined, _, _) = $0 { false } else { true } })
        #expect(effects.allSatisfy { if case .focus(joined, _) = $0 { false } else { true } })
        if let persisted { #expect(state.desk.shown == persisted.desk.shown) }
    }

    @Test
    func
        `in one observation a seat-moved new window followed by a switch rule's one whose hidden workspace replaces the seat's: the ruled one decides and the seated one parks in its zone`()
        throws
    {
        var state = deskSeatingAway(onTheMacBook: true)
        let macBookWorkspace = try #require(state.desk.shown[TwoDisplayDesk.macBook.id])
        let aw = try #require(state.desk.shown[TwoDisplayDesk.external.id])
        _ = state.handle(.newWorkspace)
        if let prompt = state.namePrompt { _ = state.handle(.rename(prompt, to: "")) }
        _ = state.handle(.setBuildMode(false))
        let hidden = try #require(state.desk.shown[TwoDisplayDesk.external.id])
        _ = state.handle(.switchTo(aw))
        let hiddenIndex = try #require(state.workspaces.firstIndex { $0.id == hidden })
        let number = try #require(state.workspaces[hiddenIndex].number)
        #expect(state.handle(.appRulesChanged(rules: [AppRule(app: chrome, workspace: number, switch: true)])) == [])
        state.prefer([number: TwoDisplayDesk.macBook.id])
        expectInvariantsHold(state)
        #expect(state.desk.shown[TwoDisplayDesk.macBook.id] == macBookWorkspace)
        #expect(state.desk.shown[TwoDisplayDesk.external.id] == aw)

        let effects = observeOnA(
            &state,
            [
                terminalApp([Fixtures.window(12, onTheExternal)]),
                notesApp([Fixtures.window(21, TwoDisplayDesk.notesFrame)]),
                chromeApp([Fixtures.window(61, Frame(x: 200, y: -800, width: 800, height: 500))]),
            ])

        let seated = try #require(state.windows.values.first { $0.binding.windowID == 12 }?.key)
        let ruled = try #require(state.windows.values.first { $0.binding.windowID == 61 }?.key)
        let seatedMember = try #require(
            state.workspaces.first { $0.id == macBookWorkspace }?.members.values.first { $0.window == seated }?.id)
        let zone = try zones(state, of: macBookWorkspace)[0]
        if case .zone(zone, _)? = placement(state, seatedMember.rawValue, in: macBookWorkspace) {
        } else {
            Issue.record("the seated window is not in the seat's zone")
        }
        #expect(state.workspaces[hiddenIndex].members.values.contains { $0.window == ruled })
        #expect(state.desk.shown[TwoDisplayDesk.macBook.id] == hidden)
        #expect(state.desk.shown[TwoDisplayDesk.external.id] == aw)
        if case .parked = state.windows[seated]?.visibility {} else { Issue.record("the seated window is not parked") }
        #expect(effects.allSatisfy { if case .focus(seated, _) = $0 { false } else { true } })
        // The restore, then the ruled one's switch parks the window; the
        // announcement comes last, with every other HUD line.
        let seatedEffects = effects.compactMap { effect -> String? in
            switch effect {
            case .restore(seated, _, _): "restore"
            case .announce(let text): text
            case .park(seated, _, _): "park"
            default: nil
            }
        }
        #expect(
            seatedEffects == [
                "restore", "park", "com.apple.Terminal opened in Workspace 1 on \(TwoDisplayDesk.macBook.id.key)",
            ])
    }

    // MARK: A seat with no window (koko seat, koko unseat)

    /// `desk()` with "B", a copy of "Variant 1", added in build mode and
    /// active, then build mode left: variant 0 is inactive.
    private func deskWithB() -> WorkspaceState {
        var state = desk()
        _ = state.handle(.setBuildMode(true))
        _ = state.handle(.addVariant(named: "B", on: main))
        _ = state.handle(.setBuildMode(false))
        expectInvariantsHold(state)
        return state
    }

    @Test
    func `seating an app in an inactive variant changes only that variant's arrangement and moves no window`() throws {
        var state = deskWithB()
        let configuration = state.currentConfiguration
        let elsewhere = DisplayConfigurationID(rawValue: "elsewhere")
        var other = try #require(state.workspaces[0].variants[0].arrangements[configuration])
        let otherLeft = try #require(other.zoneLayout?.zones.first?.id)
        other.seats = [otherLeft: [vsCode]]
        state.workspaces[0].variants[0].arrangements[elsewhere] = other
        expectInvariantsHold(state)
        let before = state

        let effects = state.handle(.seatApp(notes, zone: 2, variant: 0, in: state.shownID(on: main)))

        #expect(effects == [])
        expectInvariantsHold(state)
        let right = try zones(state)[1]
        #expect(state.workspaces[0].variants[0].arrangements[configuration]?.seats == [right: [notes]])
        #expect(state.workspaces[0].variants[0].arrangements[elsewhere] == other)
        #expect(state.workspaces[0].variants[1] == before.workspaces[0].variants[1])
        #expect(
            state.workspaces[0].variants[0].arrangements[configuration]?.placements
                == before.workspaces[0].variants[0].arrangements[configuration]?.placements)
        #expect(state.windows == before.windows)
        #expect(state.workspaces[0].members == before.workspaces[0].members)
        #expect(state.workspaces[0].lastFocused == before.workspaces[0].lastFocused)
        #expect(state.focusedDisplay == before.focusedDisplay)
    }

    @Test func `seating an app moves it out of its other zone and puts it last in the zone`() throws {
        var state = desk()
        let (left, right) = (try zones(state)[0], try zones(state)[1])

        _ = state.handle(.seatApp(chrome, zone: 1, variant: 0, in: state.shownID(on: main)))
        _ = state.handle(.seatApp(chrome, zone: 2, variant: 0, in: state.shownID(on: main)))
        #expect(arrangement(state)?.seats == [right: [chrome]])
        #expect(arrangement(state)?.seats[left] == nil)

        _ = state.handle(.seatApp(notes, zone: 2, variant: 0, in: state.shownID(on: main)))
        _ = state.handle(.seatApp(chrome, zone: 2, variant: 0, in: state.shownID(on: main)))
        #expect(arrangement(state)?.seats == [right: [notes, chrome]])

        let before = state
        _ = state.handle(.seatApp(chrome, zone: 2, variant: 0, in: state.shownID(on: main)))
        #expect(state == before)
        expectInvariantsHold(state)
    }

    @Test func `the seat event on the active variant gives the same seats as koko zone --seat`() {
        var pressed = desk()
        var seated = pressed

        put(&pressed, window: 61, inZone: 1, seats: true)
        _ = seated.handle(.seatApp(chrome, zone: 1, variant: 0, in: seated.shownID(on: main)))

        #expect(arrangement(seated)?.seats == arrangement(pressed)?.seats)
        #expect(arrangement(seated)?.seats.isEmpty == false)
        expectInvariantsHold(seated)
    }

    @Test func `unseating an app removes its seat in that variant only`() throws {
        var state = deskWithB()
        let left = try zones(state)[0]
        _ = state.handle(.seatApp(chrome, zone: 1, variant: 0, in: state.shownID(on: main)))
        _ = state.handle(.seatApp(chrome, zone: 1, variant: 1, in: state.shownID(on: main)))
        let configuration = state.currentConfiguration

        #expect(state.handle(.unseatApp(chrome, variant: 0, in: state.shownID(on: main))) == [])

        #expect(state.workspaces[0].variants[0].arrangements[configuration]?.seats == [:])
        #expect(state.workspaces[0].variants[1].arrangements[configuration]?.seats == [left: [chrome]])
        let before = state
        #expect(state.handle(.unseatApp(chrome, variant: 0, in: state.shownID(on: main))) == [])
        #expect(state.handle(.unseatApp(notes, variant: 1, in: state.shownID(on: main))) == [])
        #expect(state == before)
        expectInvariantsHold(state)
    }

    @Test(arguments: [
        "a workspace that does not exist", "a variant index with no variant",
        "a variant with no arrangement in the current configuration", "a variant with an arrangement and no layout",
        "zone 3 on Halves",
    ])
    func `a seat event that names nothing changes nothing`(row: String) {
        var state = desk()
        var workspace = state.shownID(on: main)
        var variant = 0
        var zone = 1
        switch row {
        case "a workspace that does not exist": workspace = WorkspaceID(rawValue: 99)
        case "a variant index with no variant": variant = 1
        case "a variant with no arrangement in the current configuration":
            state.workspaces[0].variants[0].arrangements[state.currentConfiguration] = nil
        case "a variant with an arrangement and no layout":
            state.workspaces[0].variants[0].arrangements[state.currentConfiguration]?.zoneLayout = nil
        default: zone = 3
        }
        let before = state

        let effects = state.handle(.seatApp(notes, zone: zone, variant: variant, in: workspace))

        #expect(effects == [])
        #expect(state == before)
    }

    @Test(arguments: ["show all", "build mode on the MacBook", "build mode on the AW2724HF"])
    func `a seat event during show all or in build mode on either display records the seat and moves no window`(
        row: String
    ) throws {
        var state = TwoDisplayDesk.launched()
        let external = TwoDisplayDesk.external.id
        switch row {
        case "show all": _ = state.handle(.showAll)
        case "build mode on the MacBook":
            TwoDisplayDesk.focus(TwoDisplayDesk.macBook.id, in: &state)
            _ = state.handle(.setBuildMode(true))
        default:
            TwoDisplayDesk.focus(external, in: &state)
            _ = state.handle(.setBuildMode(true))
        }
        expectInvariantsHold(state)
        let before = state
        let aw = try #require(state.desk.shown[external])

        let effects = state.handle(.seatApp(notes, zone: 1, variant: 0, in: state.shownID(on: external)))

        #expect(effects == [])
        let zone = try zones(state, of: aw)[0]
        #expect(arrangement(state, of: aw)?.seats == [zone: [notes]])
        #expect(state.windows == before.windows)
        #expect(state.desk.view == before.desk.view)
        #expect(state.desk.buildDisplay == before.desk.buildDisplay)
        expectInvariantsHold(state)
    }

    @Test
    func `on fixture A a seat event for the AW2724HF's workspace seats it and leaves the MacBook's alone`()
        throws
    {
        var state = TwoDisplayDesk.launched()
        TwoDisplayDesk.focus(TwoDisplayDesk.macBook.id, in: &state)
        let before = state
        let aw = try #require(state.desk.shown[TwoDisplayDesk.external.id])
        let macBook = try #require(state.desk.shown[TwoDisplayDesk.macBook.id])

        let effects = state.handle(
            .seatApp(chrome, zone: 2, variant: 0, in: state.shownID(on: TwoDisplayDesk.external.id)))

        #expect(effects == [])
        let right = try zones(state, of: aw)[1]
        #expect(arrangement(state, of: aw)?.seats == [right: [chrome]])
        #expect(state.workspaces.first { $0.id == macBook } == before.workspaces.first { $0.id == macBook })
        var expected = before
        expected.workspaces = state.workspaces
        #expect(state == expected)
        expectInvariantsHold(state)
    }

    @Test func `an app seated by the seat event while closed opens its next window in that seat`() throws {
        var state = desk()
        #expect(state.handle(.seatApp(notes, zone: 2, variant: 0, in: state.shownID(on: main))) == [])
        let right = try zones(state)[1]

        let effects = observe(
            &state, [chromeApp([Fixtures.window(61, chromeFrame)]), notesApp([Fixtures.window(21, notesFrame)])])

        #expect(placement(state, 2) == .zone(id: right, display: main))
        #expect(
            effects == [
                .restore(
                    window: key(2), binding: LiveBinding(pid: 502, processStart: 5_020, windowID: 21),
                    frame: rightHalf)
            ])
    }
}
