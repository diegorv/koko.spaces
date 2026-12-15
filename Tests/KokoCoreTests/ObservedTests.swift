import CoreGraphics
import KokoCore
import Testing

struct ObservedTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let notesFrame = Frame(x: 700, y: 300, width: 600, height: 400)
    private let main = Fixtures.mainDisplay.id

    private func terminal(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: windows)
    }

    private func notes(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: windows)
    }

    /// Workspace 1 holding Terminal's windows 11 and 12 (keys 1 and 2, members 1 and 2).
    private func twoTerminalWindows(displays: [Display] = [Fixtures.mainDisplay]) -> WorkspaceState {
        Fixtures.launchedState(
            displays: displays,
            apps: [
                terminal([
                    Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(12, notesFrame, title: "vim"),
                ])
            ])
    }

    private func placements(_ state: WorkspaceState) -> [MemberID: Placement]? {
        state.workspaces.first?.arrangements[state.currentConfiguration]?.placements
    }

    private func memberWindows(_ state: WorkspaceState) -> [MemberID: WindowKey?]? {
        state.workspaces.first?.members.mapValues(\.window)
    }

    // MARK: Opening and closing

    @Test
    func
        `a new managed main-display window joins the active workspace with a free placement at its frame and no effects`()
        throws
    {
        var state = Fixtures.launchedState(apps: [terminal([Fixtures.window(11, terminalFrame, title: "~")])])

        let effects = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([Fixtures.window(11, terminalFrame, title: "~")]),
                    notes([Fixtures.window(21, notesFrame, title: "Groceries")]),
                ])))

        expectInvariantsHold(state)
        #expect(effects == [])
        let key = WindowKey(rawValue: 2)
        #expect(
            state.windows[key]
                == TrackedWindow(
                    key: key, binding: LiveBinding(pid: 502, processStart: 5_020, windowID: 21),
                    fingerprint: Fingerprint(app: BundleID(rawValue: "com.apple.Notes"), title: "Groceries"),
                    display: main, visibility: .shown(frame: notesFrame), isLeftAlone: false))
        let member = MemberID(rawValue: 2)
        #expect(
            state.workspaces.first?.members[member]
                == Member(id: member, app: BundleID(rawValue: "com.apple.Notes"), window: key))
        #expect(placements(state)?[member] == .free(frame: notesFrame, display: main))
        #expect(state.workspaces.first?.members.count == 2)
    }

    @Test func `a new window on another display joins the workspace shown there, and an unmanaged one does not join`()
        throws
    {
        let side = Frame(x: 1800, y: 100, width: 900, height: 700)
        let dialog = WindowCandidate(
            role: "AXWindow", subrole: "AXDialog", windowID: 22, frame: Frame(x: 500, y: 400, width: 300, height: 200))
        var state = Fixtures.launchedState(displays: [Fixtures.mainDisplay, Fixtures.sideDisplay])
        let sideWorkspace = try #require(state.desk.shown[Fixtures.sideDisplay.id])

        let effects = state.handle(
            .observed(
                Fixtures.observation(
                    displays: [Fixtures.mainDisplay, Fixtures.sideDisplay],
                    apps: [notes([Fixtures.window(21, side), dialog])])))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.windows.count == 1)
        let key = WindowKey(rawValue: 1)
        #expect(state.windows[key]?.display == Fixtures.sideDisplay.id)
        #expect(state.workspaces.first?.members.isEmpty == true)
        let workspace = try #require(state.workspaces.first { $0.id == sideWorkspace })
        #expect(workspace.members.values.map(\.window) == [key])
        #expect(
            workspace.arrangements[state.currentConfiguration]?.placements.values.first
                == .free(frame: side, display: Fixtures.sideDisplay.id))
    }

    @Test
    func `a new window observed while the left button is down joins only once an observation shows the button up`() {
        var state = Fixtures.launchedState(apps: [terminal([Fixtures.window(11, terminalFrame)])])
        let apps = [
            terminal([Fixtures.window(11, terminalFrame)]),
            notes([Fixtures.window(21, notesFrame, title: "Groceries")]),
        ]
        var buttonDown = Fixtures.observation(apps: apps)
        buttonDown.isLeftMouseDown = true

        _ = state.handle(.observed(buttonDown))
        expectInvariantsHold(state)
        _ = state.handle(.observed(buttonDown))
        expectInvariantsHold(state)
        #expect(Array(state.windows.keys) == [WindowKey(rawValue: 1)])

        _ = state.handle(.observed(Fixtures.observation(apps: apps)))

        expectInvariantsHold(state)
        #expect(state.windows[WindowKey(rawValue: 2)]?.binding.windowID == 21)
        #expect(placements(state)?[MemberID(rawValue: 2)] == .free(frame: notesFrame, display: main))
    }

    @Test
    func `a native-tab swap observed while the left button is down still re-binds the window`() {
        var state = twoTerminalWindows()
        var swapped = Fixtures.observation(apps: [
            terminal([Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(13, notesFrame, title: "vim")])
        ])
        swapped.isLeftMouseDown = true

        _ = state.handle(.observed(swapped))

        expectInvariantsHold(state)
        #expect(state.windows.count == 2)
        #expect(state.windows[WindowKey(rawValue: 2)]?.binding.windowID == 13)
    }

    @Test
    func `a window whose id is gone from the CoreGraphics window list leaves its workspace and is no longer tracked`() {
        var state = twoTerminalWindows()

        _ = state.handle(.observed(Fixtures.observation(apps: [terminal([Fixtures.window(11, terminalFrame)])])))

        expectInvariantsHold(state)
        #expect(Array(state.windows.keys) == [WindowKey(rawValue: 1)])
        #expect(memberWindows(state) == [MemberID(rawValue: 1): WindowKey(rawValue: 1)])
        #expect(placements(state) == [MemberID(rawValue: 1): .free(frame: terminalFrame, display: main)])
    }

    @Test func `a window whose app terminated leaves its workspace even while CoreGraphics still lists it`() {
        var state = Fixtures.launchedState(apps: [
            terminal([Fixtures.window(11, terminalFrame)]), notes([Fixtures.window(21, notesFrame)]),
        ])

        _ = state.handle(
            .observed(
                Fixtures.observation(
                    apps: [terminal([Fixtures.window(11, terminalFrame)])],
                    alsoListed: [Fixtures.listed(21, pid: 502, bounds: notesFrame)])))

        expectInvariantsHold(state)
        #expect(state.windows.values.map(\.binding.windowID) == [11])
        #expect(memberWindows(state) == [MemberID(rawValue: 1): WindowKey(rawValue: 1)])
        #expect(placements(state)?.keys.map(\.self) == [MemberID(rawValue: 1)])
    }

    @Test func `a window gone from the window list stops being an eligibility sighting`() {
        var state = Fixtures.launchedState(apps: [terminal([Fixtures.window(11, terminalFrame)])])

        _ = state.handle(.observed(Fixtures.observation(apps: [terminal([])])))

        expectInvariantsHold(state)
        #expect(state.windows.isEmpty)
        #expect(state.eligibility == Eligibility())
    }

    @Test func `a gone window that was the most recently focused member is no longer remembered as focused`() {
        var state = twoTerminalWindows()
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))

        _ = state.handle(.observed(Fixtures.observation(apps: [terminal([Fixtures.window(11, terminalFrame)])])))

        expectInvariantsHold(state)
        #expect(state.workspaces.first?.lastFocused == nil)
    }

    private func chrome(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 503, bundleID: "com.google.Chrome", windows: windows)
    }

    /// Chrome's window 31 parked in workspace 1 by a new workspace, and its
    /// window 32 shown and focused in workspace 2 (keys 1 and 2).
    private func parkedAndShownChromeWindows() throws -> WorkspaceState {
        var state = Fixtures.launchedState(apps: [chrome([Fixtures.window(31, terminalFrame, title: "Docs")])])
        _ = state.handle(.newWorkspace)
        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    chrome([parkedChromeWindow, Fixtures.window(32, notesFrame, title: "about:blank")])
                ])))
        _ = state.handle(.activated(pid: 503, focusedWindow: 32))
        try #require(state.workspaces[1].members.values.map(\.window) == [WindowKey(rawValue: 2)])
        try #require(state.workspaces[1].lastFocused != nil)
        return state
    }

    private var parkedChromeWindow: WindowCandidate {
        Fixtures.window(
            31, Frame(x: parkPoint.x, y: parkPoint.y, width: terminalFrame.width, height: terminalFrame.height),
            title: "Docs")
    }

    // On the owner's Mac, Chrome's last window, once closed, stays in the
    // CoreGraphics list at its frame while Chrome lists no window; Chrome
    // posts the window's destroyed notification (daily-workflow-gaps Issue 10).
    @Test
    func
        `a window its app said was destroyed and no longer lists leaves its workspace while CoreGraphics still lists it, and a parked one of the app stays`()
        throws
    {
        var state = try parkedAndShownChromeWindows()
        let kept = WindowKey(rawValue: 1)
        let before = state
        var closed = Fixtures.observation(
            apps: [chrome([parkedChromeWindow])], alsoListed: [Fixtures.listed(32, pid: 503, bounds: notesFrame)])
        closed.destroyedWindows = [32]

        _ = state.handle(.observed(closed))

        expectInvariantsHold(state)
        #expect(Array(state.windows.keys) == [kept])
        #expect(state.windows[kept] == before.windows[kept])
        #expect(state.workspaces[0] == before.workspaces[0])
        #expect(state.workspaces[1].members.isEmpty)
        #expect(state.workspaces[1].arrangements[state.currentConfiguration]?.placements.isEmpty == true)
        #expect(state.workspaces[1].lastFocused == nil)
    }

    // On the owner's Mac, a window on a macOS Space that is not the active
    // one is off screen for CoreGraphics and missing from its app's answer,
    // and no destroyed notification comes (daily-workflow-gaps Issue 10 review).
    @Test
    func
        `a shown window and a parked one that CoreGraphics lists and their app leaves out, with no destroyed notification, as on an inactive Space, keep their membership and placement`()
        throws
    {
        var state = try parkedAndShownChromeWindows()
        let before = state

        _ = state.handle(
            .observed(
                Fixtures.observation(
                    apps: [chrome([])],
                    alsoListed: [
                        Fixtures.listed(31, pid: 503, bounds: parkedChromeWindow.frame),
                        Fixtures.listed(32, pid: 503, bounds: notesFrame),
                    ])))

        expectInvariantsHold(state)
        #expect(state == before)
    }

    // On the owner's Mac, Tailscale shows its Settings window as a regular
    // app; closing the window turns it back into a menu-bar (accessory) app,
    // which koko does not read, while CoreGraphics still lists the window
    // off screen and posts no destroyed notification koko could act on.
    @Test
    func
        `the windows of an app that stops being a regular app leave their workspace while CoreGraphics still lists them`()
        throws
    {
        var state = twoTerminalWindows()
        try #require(state.windows.count == 2)
        var settingsClosed = Fixtures.observation(
            apps: [],
            alsoListed: [
                Fixtures.listed(11, pid: 501, bounds: terminalFrame), Fixtures.listed(12, pid: 501, bounds: notesFrame),
            ])
        settingsClosed.runningPIDs = [501]

        _ = state.handle(.observed(settingsClosed))

        expectInvariantsHold(state)
        #expect(state.windows.isEmpty)
        #expect(state.workspaces[0].members.isEmpty)
        #expect(placements(state)?.isEmpty == true)
    }

    @Test func `a destroyed window its app still lists keeps its membership and placement`() throws {
        var state = try parkedAndShownChromeWindows()
        let before = state
        var observation = Fixtures.observation(apps: [
            chrome([parkedChromeWindow, Fixtures.window(32, notesFrame, title: "about:blank")])
        ])
        observation.destroyedWindows = [31, 32]

        _ = state.handle(.observed(observation))

        expectInvariantsHold(state)
        #expect(state == before)
    }

    // MARK: Displays

    /// Expects window 12 (key and member 2) to be a member of the workspace
    /// the side display shows, placed freely at `frame` there and shown
    /// there, and workspace 1 to hold window 11 (key and member 1) alone.
    private func expectCrossedToTheSideDisplay(
        _ state: WorkspaceState, at frame: Frame, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let side = Fixtures.sideDisplay.id
        let key = WindowKey(rawValue: 2)
        let member = MemberID(rawValue: 2)
        let shownThere = state.workspaces.first { $0.id == state.desk.shown[side] }
        #expect(shownThere?.id != state.workspaces.first?.id, sourceLocation: sourceLocation)
        #expect(shownThere?.members[member]?.window == key, sourceLocation: sourceLocation)
        #expect(
            shownThere?.arrangements[state.currentConfiguration]?.placements[member]
                == .free(frame: frame, display: side), sourceLocation: sourceLocation)
        #expect(state.windows[key]?.display == side, sourceLocation: sourceLocation)
        #expect(state.windows[key]?.visibility == .shown(frame: frame), sourceLocation: sourceLocation)
        #expect(
            memberWindows(state) == [MemberID(rawValue: 1): WindowKey(rawValue: 1)], sourceLocation: sourceLocation)
        #expect(placements(state)?.keys.map(\.self) == [MemberID(rawValue: 1)], sourceLocation: sourceLocation)
    }

    /// Expects window 12 (key and member 2) to be put back: still a member of
    /// workspace 1 with its free placement at `notesFrame` on the main
    /// display, shown there again by the only restore of `effects`, which
    /// end with the HUD line naming `bundleID` (the fixture apps have no
    /// name) and the main display (no name either).
    private func expectPutBackOnTheMainDisplay(
        _ state: WorkspaceState, effects: [Effect], bundleID: String = "com.apple.Terminal",
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let key = WindowKey(rawValue: 2)
        guard let binding = state.windows[key]?.binding else {
            Issue.record("window 12 is not tracked", sourceLocation: sourceLocation)
            return
        }
        #expect(
            effects == [
                .restore(window: key, binding: binding, frame: notesFrame),
                .announce("\(bundleID) moved back to \(main.key)"),
            ], sourceLocation: sourceLocation)
        #expect(state.workspaces.first?.members[MemberID(rawValue: 2)]?.window == key, sourceLocation: sourceLocation)
        #expect(
            placements(state)?[MemberID(rawValue: 2)] == .free(frame: notesFrame, display: main),
            sourceLocation: sourceLocation)
        #expect(state.windows[key]?.display == main, sourceLocation: sourceLocation)
        #expect(state.windows[key]?.visibility == .shown(frame: notesFrame), sourceLocation: sourceLocation)
    }

    @Test
    func
        `a window another app moved onto another display, with the display configuration unchanged, is put back`()
    {
        let displays = [Fixtures.mainDisplay, Fixtures.sideDisplay]
        var state = twoTerminalWindows(displays: displays)
        let onSide = Frame(x: 2000, y: 200, width: 800, height: 500)

        let effects = state.handle(
            .observed(
                Fixtures.observation(
                    displays: displays,
                    apps: [terminal([Fixtures.window(11, terminalFrame), Fixtures.window(12, onSide)])])))

        expectInvariantsHold(state)
        expectPutBackOnTheMainDisplay(state, effects: effects)
    }

    @Test
    func `two windows of one app moved onto another display in one observation are put back under one HUD line`() {
        let displays = [Fixtures.mainDisplay, Fixtures.sideDisplay]
        var state = twoTerminalWindows(displays: displays)
        let bindings = [1, 2].compactMap { state.windows[WindowKey(rawValue: $0)]?.binding }

        let effects = state.handle(
            .observed(
                Fixtures.observation(
                    displays: displays,
                    apps: [
                        terminal([
                            Fixtures.window(11, Frame(x: 1_600, y: 100, width: 800, height: 500)),
                            Fixtures.window(12, Frame(x: 2_000, y: 200, width: 600, height: 400)),
                        ])
                    ])))

        expectInvariantsHold(state)
        #expect(bindings.count == 2)
        #expect(
            effects == [
                .restore(window: WindowKey(rawValue: 1), binding: bindings[0], frame: terminalFrame),
                .restore(window: WindowKey(rawValue: 2), binding: bindings[1], frame: notesFrame),
                .announce("com.apple.Terminal moved back to \(main.key)"),
            ])
    }

    /// The main display with a display beside each side edge: no parking
    /// corner is clear, so the corner stays bottom-right and a window at its
    /// park point has its centre on `Fixtures.sideDisplay`.
    private let besideBothSides = [
        Fixtures.mainDisplay, Fixtures.sideDisplay,
        Display(
            id: DisplayID(uuid: "5E0B7C2D-1A3F-4E6B-9C8D-2F4A6B8C0D1E", index: 0),
            frame: Frame(x: -2560, y: 0, width: 2560, height: 1440),
            visibleFrame: Frame(x: -2560, y: 0, width: 2560, height: 1415), isMain: false),
    ]

    /// A settled observation of window 12 (600 × 400), shown, with its
    /// top-left at `x`, `y`, with `besideBothSides`. The main display's park
    /// point is (1511, 981), and (1512, 982) for Zoom; a top-left there puts
    /// the centre on `Fixtures.sideDisplay`. With `parkedAtY`, both windows were parked
    /// first, observed parked with their top-left at (1511, `parkedAtY`)
    /// (while koko was still moving window 12 when
    /// `isParkedWhileBeingMoved`), and shown again by a switch. With
    /// `landedAtY`, both windows were parked, their parks landed at (1511,
    /// `landedAtY`), and a switch showed them again, with no observation
    /// in between.
    struct ParkPointRow: Sendable, CustomTestStringConvertible {
        let testDescription: String
        let bundleID: String
        let x: Double
        let y: Double
        var isMinimized = false
        var parkedAtY: Double?
        var isParkedWhileBeingMoved = false
        var landedAtY: Double?
        let stays: Bool
    }

    /// Parks both windows of `state`'s workspace 1, observes them parked with
    /// their top-left at (`x`, `y`), then switches back to workspace 1.
    private func parkObserveAndShow(
        _ state: inout WorkspaceState, at y: Double, x: Double = 1511, displays: [Display],
        bundleID: String = "com.apple.Terminal", isBeingMoved: Bool = false
    ) {
        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)
        var parked = Fixtures.observation(
            displays: displays,
            apps: [
                Fixtures.app(
                    pid: 501, bundleID: bundleID,
                    windows: [
                        Fixtures.window(11, Frame(x: x, y: y, width: 800, height: 500), title: "~"),
                        Fixtures.window(12, Frame(x: x, y: y, width: 600, height: 400), title: "vim"),
                    ])
            ])
        if isBeingMoved { parked.windowsBeingMoved = [WindowKey(rawValue: 2)] }
        #expect(state.handle(.observed(parked)) == [])
        expectInvariantsHold(state)
        _ = state.handle(.switchTo(WorkspaceID(rawValue: 1)))
        expectInvariantsHold(state)
    }

    /// Parks both windows of `state`'s workspace 1, lands both parks with
    /// their top-left at (`x`, `y`), then switches back to workspace 1:
    /// a fast switch away and back, with no observation in between.
    private func parkLandAndShow(_ state: inout WorkspaceState, at y: Double, x: Double = 1511) {
        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)
        for window in [WindowKey(rawValue: 1), WindowKey(rawValue: 2)] {
            #expect(state.handle(.parkLanded(window: window, topLeft: CGPoint(x: x, y: y))) == [])
            expectInvariantsHold(state)
        }
        _ = state.handle(.switchTo(WorkspaceID(rawValue: 1)))
        expectInvariantsHold(state)
    }

    @Test(arguments: [
        ParkPointRow(
            testDescription: "Terminal at its park point", bundleID: "com.apple.Terminal", x: 1511, y: 981,
            stays: true),
        ParkPointRow(
            testDescription: "Zoom at the corner itself", bundleID: "us.zoom.xos", x: 1512, y: 982, stays: true),
        ParkPointRow(
            testDescription: "Zoom at its own tolerance edge, beyond Terminal's", bundleID: "us.zoom.xos",
            x: 1512 + WorkspaceState.parkPointTolerance, y: 982 + WorkspaceState.parkPointTolerance, stays: true),
        ParkPointRow(
            testDescription: "Terminal just outside the tolerance", bundleID: "com.apple.Terminal",
            x: 1511 + WorkspaceState.parkPointTolerance + 1, y: 981, stays: false),
        ParkPointRow(
            testDescription: "Terminal just below the tolerance", bundleID: "com.apple.Terminal",
            x: 1511, y: 981 + WorkspaceState.parkPointTolerance + 1, stays: false),
        ParkPointRow(
            testDescription: "Terminal at its park point, minimized", bundleID: "com.apple.Terminal", x: 1511, y: 981,
            isMinimized: true, stays: false),
        ParkPointRow(
            testDescription: "Terminal where it was observed parked, 40 points above its park point",
            bundleID: "com.apple.Terminal", x: 1511, y: 941, parkedAtY: 941, stays: true),
        ParkPointRow(
            testDescription: "Terminal where it was observed parked while koko was still moving it",
            bundleID: "com.apple.Terminal", x: 1511, y: 941, parkedAtY: 941, isParkedWhileBeingMoved: true,
            stays: false),
        ParkPointRow(
            testDescription: "Terminal where its park landed, 40 points above its park point, unobserved since",
            bundleID: "com.apple.Terminal", x: 1511, y: 941, landedAtY: 941, stays: true),
    ])
    func
        `a shown window centred on another display stays only while at its own park point and not left alone, is put back when not left alone, and moves to the workspace shown there when left alone`(
            row: ParkPointRow
        )
    {
        let displays = besideBothSides
        let app = { Fixtures.app(pid: 501, bundleID: row.bundleID, windows: $0) }
        var state = Fixtures.launchedState(
            displays: displays,
            apps: [
                app([Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(12, notesFrame, title: "vim")])
            ])
        if let parkedAtY = row.parkedAtY {
            parkObserveAndShow(
                &state, at: parkedAtY, displays: displays, bundleID: row.bundleID,
                isBeingMoved: row.isParkedWhileBeingMoved)
        }
        if let landedAtY = row.landedAtY { parkLandAndShow(&state, at: landedAtY) }
        var before = state
        // Window 11, seen shown on the main display, is out of its park position for good.
        before.windows[WindowKey(rawValue: 1)]?.parkedTopLeft = nil
        // Both are seen since the switch back's restores, which they answer.
        for key in [WindowKey(rawValue: 1), WindowKey(rawValue: 2)] { before.windows[key]?.unansweredRestore = nil }
        let atPoint = Frame(x: row.x, y: row.y, width: 600, height: 400)

        let effects = state.handle(
            .observed(
                Fixtures.observation(
                    displays: displays,
                    apps: [
                        app([
                            Fixtures.window(11, terminalFrame, title: "~"),
                            Fixtures.window(12, atPoint, title: "vim", isMinimized: row.isMinimized),
                        ])
                    ])))

        expectInvariantsHold(state)
        if row.stays {
            #expect(effects == [])
            #expect(state.windows == before.windows)
            #expect(state.workspaces == before.workspaces)
        } else if row.isMinimized {
            #expect(effects == [])
            expectCrossedToTheSideDisplay(state, at: atPoint)
        } else {
            expectPutBackOnTheMainDisplay(state, effects: effects, bundleID: row.bundleID)
        }
    }

    @Test
    func
        `after a side display's frame changes, a window parked before forgets where it was seen and is no escape at its new park point`()
    {
        var state = Fixtures.launchedState(
            displays: besideBothSides, apps: [terminal([Fixtures.window(11, terminalFrame, title: "~")])])
        _ = state.handle(.newWorkspace)
        let key = WindowKey(rawValue: 1)
        func seen(at y: Double, on displays: [Display]) -> Event {
            .observed(
                Fixtures.observation(
                    displays: displays,
                    apps: [terminal([Fixtures.window(11, Frame(x: 1511, y: y, width: 800, height: 500), title: "~")])]))
        }
        #expect(state.handle(seen(at: 941, on: besideBothSides)) == [])
        #expect(state.windows[key]?.parkedTopLeft == CGPoint(x: 1511, y: 941))
        var moved = besideBothSides
        moved[1].frame = Frame(x: 1512, y: 200, width: 2560, height: 1440)
        moved[1].visibleFrame = Frame(x: 1512, y: 200, width: 2560, height: 1415)

        let reasserted = state.handle(seen(at: 941, on: moved))

        expectInvariantsHold(state)
        #expect(state.windows[key]?.parkedTopLeft == nil)
        let binding = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
        #expect(reasserted == [.park(window: key, binding: binding, position: CGPoint(x: 1511, y: 981))])

        let effects = state.handle(seen(at: 961, on: moved))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.windows[key]?.parkedTopLeft == CGPoint(x: 1511, y: 961))
        #expect(state.windows[key]?.visibility == .parked(lastShown: terminalFrame))
    }

    /// A settled observation of window 12 (shown at `notesFrame`, recorded
    /// there by a move koko has not finished) read at `frame`, retitled.
    struct BeingMovedRow: Sendable, CustomTestStringConvertible {
        let testDescription: String
        let frame: Frame
    }

    @Test(arguments: [
        BeingMovedRow(
            testDescription: "centred on the main display at its old frame",
            frame: Frame(x: 100, y: 100, width: 600, height: 400)),
        BeingMovedRow(
            testDescription: "centred on another display, far from its park point",
            frame: Frame(x: 2000, y: 200, width: 800, height: 500)),
    ])
    func
        `a shown window koko is still moving keeps its recorded frame and its workspace, and its title still refreshes`(
            row: BeingMovedRow
        )
    {
        let displays = [Fixtures.mainDisplay, Fixtures.sideDisplay]
        var state = twoTerminalWindows(displays: displays)
        var expected = state
        expected.windows[WindowKey(rawValue: 2)]?.fingerprint.title = "make"
        var observation = Fixtures.observation(
            displays: displays,
            apps: [
                terminal([
                    Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(12, row.frame, title: "make"),
                ])
            ])
        observation.windowsBeingMoved = [WindowKey(rawValue: 2)]

        let effects = state.handle(.observed(observation))

        #expect(effects == [])
        expectInvariantsHold(state)
        #expect(state.windows == expected.windows)
        #expect(state.workspaces == expected.workspaces)
    }

    /// A settled observation of window 12 (600 × 400) with its top-left at
    /// `x`, `y`, with `besideBothSides`; Terminal's park point on the main
    /// display is (1511, 981). The state holds window 12 as shown unless `isParked`. With
    /// `parkedAtY`, it was first parked, observed parked with its top-left at
    /// (1511, `parkedAtY`) (while koko was still moving it when
    /// `isParkedWhileBeingMoved`), and shown again by a switch. With
    /// `landedAtY`, it was parked, its park landed at (`landedAtX`,
    /// `landedAtY`), and a switch showed it again, with no observation in between.
    struct LeftAtParkPointRow: Sendable, CustomTestStringConvertible {
        let testDescription: String
        var x: Double = 1511
        var y: Double = 981
        var isMinimized = false
        var isBeingMoved = false
        var isParked = false
        var parkedAtY: Double?
        var isParkedWhileBeingMoved = false
        var landedAtX: Double = 1511
        var landedAtY: Double?
        let isReported: Bool
    }

    @Test(arguments: [
        LeftAtParkPointRow(testDescription: "shown and at its park point", isReported: true),
        LeftAtParkPointRow(testDescription: "minimized at its park point", isMinimized: true, isReported: false),
        LeftAtParkPointRow(
            testDescription: "at its park point while koko is still moving it", isBeingMoved: true, isReported: false),
        LeftAtParkPointRow(
            testDescription: "just outside the tolerance", x: 1511 + WorkspaceState.parkPointTolerance + 1,
            isReported: false),
        LeftAtParkPointRow(testDescription: "parked at its park point", isParked: true, isReported: false),
        LeftAtParkPointRow(
            testDescription: "where it was observed parked, 40 points above its park point", y: 941, parkedAtY: 941,
            isReported: true),
        LeftAtParkPointRow(
            testDescription: "where it was observed parked while koko was still moving it", y: 941, parkedAtY: 941,
            isParkedWhileBeingMoved: true, isReported: false),
        LeftAtParkPointRow(
            testDescription: "where its park landed, 40 points above its park point, with no observation since", y: 941,
            landedAtY: 941, isReported: true),
        LeftAtParkPointRow(
            testDescription: "back at its shown frame, where its park landed without moving it, on the main display",
            x: 700, y: 300, landedAtX: 700, landedAtY: 300, isReported: false),
    ])
    func `a window the state holds as shown is reported when seen at its own park point`(row: LeftAtParkPointRow) {
        let displays = besideBothSides
        var state = twoTerminalWindows(displays: displays)
        if let parkedAtY = row.parkedAtY {
            parkObserveAndShow(&state, at: parkedAtY, displays: displays, isBeingMoved: row.isParkedWhileBeingMoved)
        }
        if let landedAtY = row.landedAtY { parkLandAndShow(&state, at: landedAtY, x: row.landedAtX) }
        if row.isParked {
            _ = state.handle(.newWorkspace)
            expectInvariantsHold(state)
        }
        var observation = Fixtures.observation(
            displays: displays,
            apps: [
                terminal([
                    Fixtures.window(11, terminalFrame),
                    Fixtures.window(
                        12, Frame(x: row.x, y: row.y, width: 600, height: 400), isMinimized: row.isMinimized),
                ])
            ])
        if row.isBeingMoved { observation.windowsBeingMoved = [WindowKey(rawValue: 2)] }

        #expect(state.windowsLeftAtParkPoint(in: observation) == (row.isReported ? [WindowKey(rawValue: 2)] : []))
    }

    /// The main display with the other displays `others`, which put the
    /// parking corner where `testDescription` says, and window 12's park
    /// point (600 wide) in that corner for `bundleID`. With
    /// `observedParkedAt`, the parked windows are observed there, instead of
    /// their parks landing 40 points above the park point.
    struct CornerRow: Sendable, CustomTestStringConvertible {
        let testDescription: String
        var bundleID = "com.apple.Terminal"
        let others: [Frame]
        let parkPoint: CGPoint
        var observedParkedAt: CGPoint?
    }

    private static let rightOfMain = Frame(x: 1512, y: 0, width: 2560, height: 1440)
    private static let belowMainCentred = Frame(x: -524, y: 982, width: 2560, height: 1440)
    private static let rightOfMainNarrow = Frame(x: 1512, y: 0, width: 1000, height: 982)

    @Test(arguments: [
        CornerRow(testDescription: "bottom-right, one display", others: [], parkPoint: CGPoint(x: 1511, y: 981)),
        CornerRow(
            testDescription: "bottom-left, a display to the right",
            others: [Frame(x: 1512, y: 0, width: 2560, height: 1440)], parkPoint: CGPoint(x: -599, y: 981)),
        CornerRow(
            testDescription: "top-right, a display below, centred",
            others: [Frame(x: -524, y: 982, width: 2560, height: 1440)], parkPoint: CGPoint(x: 1511, y: 33)),
        CornerRow(
            testDescription: "top-left, a display to the right and one below, centred",
            others: [
                Frame(x: 1512, y: 0, width: 1000, height: 982), Frame(x: -524, y: 982, width: 2560, height: 1440),
            ],
            parkPoint: CGPoint(x: -599, y: 33)),
        CornerRow(
            testDescription: "bottom-left, Zoom", bundleID: "us.zoom.xos", others: [rightOfMain],
            parkPoint: CGPoint(x: -600, y: 982)),
        CornerRow(
            testDescription: "top-right, Zoom", bundleID: "us.zoom.xos", others: [belowMainCentred],
            parkPoint: CGPoint(x: 1512, y: 33)),
        CornerRow(
            testDescription: "top-left, Zoom", bundleID: "us.zoom.xos", others: [rightOfMainNarrow, belowMainCentred],
            parkPoint: CGPoint(x: -600, y: 33)),
        CornerRow(
            testDescription: "bottom-left, observed parked 40 points above its park point", others: [rightOfMain],
            parkPoint: CGPoint(x: -599, y: 981), observedParkedAt: CGPoint(x: -599, y: 941)),
        CornerRow(
            testDescription: "top-right, observed parked 40 points below its park point", others: [belowMainCentred],
            parkPoint: CGPoint(x: 1511, y: 33), observedParkedAt: CGPoint(x: 1511, y: 73)),
    ])
    func
        `a window is parked at its corner's park point and reported there, or where its park landed or was seen, once shown`(
            row: CornerRow
        )
    {
        let displays =
            [Fixtures.mainDisplay]
            + row.others.enumerated().map { index, frame in
                Display(
                    id: DisplayID(uuid: "0000000\(index)-0000-0000-0000-000000000000", index: 0), frame: frame,
                    visibleFrame: frame, isMain: false)
            }
        let app = { Fixtures.app(pid: 501, bundleID: row.bundleID, windows: $0) }
        func observation(at topLeft: CGPoint) -> Observation {
            Fixtures.observation(
                displays: displays,
                apps: [
                    app([
                        Fixtures.window(11, terminalFrame),
                        Fixtures.window(12, Frame(x: topLeft.x, y: topLeft.y, width: 600, height: 400)),
                    ])
                ])
        }
        let window12 = WindowKey(rawValue: 2)
        let off = WorkspaceState.parkPointTolerance + 1
        let edge = WorkspaceState.parkPointTolerance
        var state = Fixtures.launchedState(
            displays: displays,
            apps: [
                app([Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(12, notesFrame, title: "vim")])
            ])
        #expect(state.windowsLeftAtParkPoint(in: observation(at: row.parkPoint)) == [window12])
        #expect(
            state.windowsLeftAtParkPoint(
                in: observation(at: CGPoint(x: row.parkPoint.x + edge, y: row.parkPoint.y + edge))) == [window12])
        #expect(
            state.windowsLeftAtParkPoint(in: observation(at: CGPoint(x: row.parkPoint.x + off, y: row.parkPoint.y)))
                == [])
        #expect(
            state.windowsLeftAtParkPoint(in: observation(at: CGPoint(x: row.parkPoint.x, y: row.parkPoint.y + off)))
                == [])

        let parkedAt: CGPoint
        if let observedParkedAt = row.observedParkedAt {
            parkObserveAndShow(
                &state, at: observedParkedAt.y, x: observedParkedAt.x, displays: displays, bundleID: row.bundleID)
            parkedAt = observedParkedAt
        } else {
            let parks = state.handle(.newWorkspace).compactMap { effect -> CGPoint? in
                guard case .park(let window, _, let position) = effect, window == window12 else { return nil }
                return position
            }
            #expect(parks == [row.parkPoint])
            expectInvariantsHold(state)
            parkedAt = CGPoint(x: row.parkPoint.x, y: row.parkPoint.y - 40)
            _ = state.handle(.parkLanded(window: window12, topLeft: parkedAt))
            _ = state.handle(.switchTo(WorkspaceID(rawValue: 1)))
            expectInvariantsHold(state)
        }
        #expect(state.windowsLeftAtParkPoint(in: observation(at: parkedAt)) == [window12])
        #expect(state.windowsLeftAtParkPoint(in: observation(at: row.parkPoint)) == [])
    }

    @Test func `a parked window observed while minimized records no park point`() {
        let displays = [Fixtures.mainDisplay, Fixtures.sideDisplay]
        var state = twoTerminalWindows(displays: displays)
        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)

        // The side display to the right leaves the bottom-left corner clear.
        _ = state.handle(
            .observed(
                Fixtures.observation(
                    displays: displays,
                    apps: [
                        terminal([
                            Fixtures.window(11, Frame(x: -799, y: 941, width: 800, height: 500), title: "~"),
                            Fixtures.window(
                                12, Frame(x: -599, y: 941, width: 600, height: 400), title: "vim", isMinimized: true),
                        ])
                    ])))

        expectInvariantsHold(state)
        #expect(state.windows[WindowKey(rawValue: 1)]?.parkedTopLeft == CGPoint(x: -799, y: 941))
        #expect(state.windows[WindowKey(rawValue: 2)]?.parkedTopLeft == nil)
    }

    @Test
    func
        `a window seen shown on the main display no longer counts as at the position it was observed parked at, and is put back from there`()
    {
        let displays = besideBothSides
        var state = twoTerminalWindows(displays: displays)
        parkObserveAndShow(&state, at: 941, displays: displays)
        _ = state.handle(
            .observed(
                Fixtures.observation(
                    displays: displays,
                    apps: [
                        terminal([
                            Fixtures.window(11, terminalFrame, title: "~"),
                            Fixtures.window(12, notesFrame, title: "vim"),
                        ])
                    ])))
        expectInvariantsHold(state)
        let seenAgain = Fixtures.observation(
            displays: displays,
            apps: [
                terminal([
                    Fixtures.window(11, terminalFrame, title: "~"),
                    Fixtures.window(12, Frame(x: 1511, y: 941, width: 600, height: 400), title: "vim"),
                ])
            ])

        #expect(state.windowsLeftAtParkPoint(in: seenAgain) == [])
        let effects = state.handle(.observed(seenAgain))
        expectInvariantsHold(state)
        expectPutBackOnTheMainDisplay(state, effects: effects)
    }

    @Test
    func `a free window moved on the main display stays a member, shown at its new frame, which its placement follows`()
    {
        var state = twoTerminalWindows()
        let moved = Frame(x: 300, y: 200, width: 800, height: 500)

        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([Fixtures.window(11, moved, title: "~"), Fixtures.window(12, notesFrame, title: "vim")])
                ])))

        expectInvariantsHold(state)
        #expect(state.windows[WindowKey(rawValue: 1)]?.visibility == .shown(frame: moved))
        #expect(placements(state)?[MemberID(rawValue: 1)] == .free(frame: moved, display: main))
    }

    @Test
    func
        `an observation in which the lid closed and the external display became the main display removes no window from any workspace`()
    {
        var state = twoTerminalWindows(displays: [Fixtures.mainDisplay, Fixtures.sideDisplay])
        let before = state
        let external = Display(
            id: Fixtures.sideDisplay.id, frame: Frame(x: 0, y: 0, width: 2560, height: 1440),
            visibleFrame: Frame(x: 0, y: 25, width: 2560, height: 1415), isMain: true)
        // macOS brought both windows onto the external display, one past the laptop's width.
        let pastTheLaptop = Frame(x: 1700, y: 300, width: 800, height: 500)

        _ = state.handle(
            .observed(
                Fixtures.observation(
                    displays: [external],
                    apps: [terminal([Fixtures.window(11, terminalFrame), Fixtures.window(12, pastTheLaptop)])])))

        expectInvariantsHold(state)
        #expect(
            state.windows.keys.sorted { $0.rawValue < $1.rawValue } == [WindowKey(rawValue: 1), WindowKey(rawValue: 2)])
        #expect(state.workspaces.map(\.members) == before.workspaces.map(\.members))
    }

    @Test
    func `another display made the main display, with both still connected, removes no window from any workspace`() {
        var state = twoTerminalWindows(displays: [Fixtures.mainDisplay, Fixtures.sideDisplay])
        let before = state
        let external = Display(
            id: Fixtures.sideDisplay.id, frame: Frame(x: 0, y: 0, width: 2560, height: 1440),
            visibleFrame: Frame(x: 0, y: 25, width: 2560, height: 1415), isMain: true)
        let laptop = Display(
            id: Fixtures.mainDisplay.id, frame: Frame(x: -1512, y: 0, width: 1512, height: 982),
            visibleFrame: Frame(x: -1512, y: 0, width: 1512, height: 949), isMain: false)
        // The windows stayed on the laptop, which is now left of the new main display.
        let onLaptop = Frame(x: -1472, y: 60, width: 800, height: 500)

        _ = state.handle(
            .observed(
                Fixtures.observation(
                    displays: [external, laptop],
                    apps: [terminal([Fixtures.window(11, onLaptop), Fixtures.window(12, onLaptop)])])))

        expectInvariantsHold(state)
        #expect(state.windows.count == 2)
        #expect(state.workspaces.map(\.members) == before.workspaces.map(\.members))
    }

    @Test
    func `a known display's frame changing alone keeps every placement on a known display and removes no window`() {
        let pastSmallerWidth = Frame(x: 1000, y: 300, width: 400, height: 300)
        var state = Fixtures.launchedState(apps: [
            terminal([Fixtures.window(11, terminalFrame), Fixtures.window(12, pastSmallerWidth)])
        ])
        let before = state
        // A resolution change: the same display, still main, now 1024×768.
        let smaller = Display(
            id: Fixtures.mainDisplay.id, frame: Frame(x: 0, y: 0, width: 1024, height: 768),
            visibleFrame: Frame(x: 0, y: 33, width: 1024, height: 735), isMain: true)

        _ = state.handle(
            .observed(
                Fixtures.observation(
                    displays: [smaller],
                    apps: [terminal([Fixtures.window(11, terminalFrame), Fixtures.window(12, pastSmallerWidth)])])))

        expectInvariantsHold(state)
        #expect(state.windows.count == 2)
        #expect(state.workspaces.map(\.members) == before.workspaces.map(\.members))
        // Both placements, the one now past the display too, are mapped
        // proportionally between its two visible frames.
        #expect(
            placements(state) == [
                MemberID(rawValue: 1): .free(
                    frame: Frame(
                        x: 40 * 1024 / 1512, y: 33 + (60 - 33) * 735 / 949, width: 800 * 1024 / 1512,
                        height: 500 * 735 / 949),
                    display: main),
                MemberID(rawValue: 2): .free(
                    frame: Frame(
                        x: 1000 * 1024 / 1512, y: 33 + (300 - 33) * 735 / 949, width: 400 * 1024 / 1512,
                        height: 300 * 735 / 949),
                    display: main),
            ])
    }

    // MARK: Apps that do not answer

    @Test func `every window of an app reported as not answering keeps its membership and placement`() {
        var state = twoTerminalWindows()
        let before = state
        var hung = terminal([])
        hung.answer = .notAnswering

        _ = state.handle(
            .observed(
                Fixtures.observation(
                    apps: [hung],
                    alsoListed: [
                        Fixtures.listed(11, pid: 501, bounds: terminalFrame),
                        Fixtures.listed(12, pid: 501, bounds: notesFrame),
                    ])))

        expectInvariantsHold(state)
        #expect(state == before)
    }

    @Test
    func
        `a window missing from an app's answer but still in the CoreGraphics window list keeps its membership and placement`()
    {
        var state = twoTerminalWindows()
        let before = state

        _ = state.handle(
            .observed(
                Fixtures.observation(
                    apps: [terminal([Fixtures.window(11, terminalFrame, title: "~")])],
                    alsoListed: [Fixtures.listed(12, pid: 501, bounds: notesFrame)])))

        expectInvariantsHold(state)
        // The observation starts Terminal's restore burst, and changes nothing else.
        var expected = before
        expected.restoreBursts = state.restoreBursts
        #expect(state == expected)
    }

    // MARK: Locks and wake glitches

    @Test
    func
        `while the session is locked a window missing from the observation keeps its membership and a new window does not join`()
    {
        var state = twoTerminalWindows()
        let before = state

        _ = state.handle(
            .observed(
                Fixtures.observation(
                    apps: [terminal([Fixtures.window(13, terminalFrame)])], isSessionLocked: true)))

        expectInvariantsHold(state)
        #expect(state == before)
    }

    @Test
    func
        `in an observation with zero displays a window missing from it keeps its membership and a new window does not join`()
    {
        var state = twoTerminalWindows()
        let before = state

        _ = state.handle(
            .observed(Fixtures.observation(displays: [], apps: [terminal([Fixtures.window(13, terminalFrame)])])))

        expectInvariantsHold(state)
        #expect(state == before)
    }

    @Test func `an observation before the first launch changes nothing`() {
        var state = WorkspaceState()

        let effects = state.handle(
            .observed(Fixtures.observation(apps: [terminal([Fixtures.window(11, terminalFrame)])])))

        #expect(effects == [])
        #expect(state == WorkspaceState())
    }

    // MARK: Native tabs

    @Test
    func
        `one window id gone and one new for the same pid keep the same window key, membership and placement, with the new binding`()
    {
        var state = twoTerminalWindows()
        let before = state

        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([
                        Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(13, notesFrame, title: "vim"),
                    ])
                ])))

        expectInvariantsHold(state)
        let key = WindowKey(rawValue: 2)
        var expected = before.windows[key]
        expected?.binding.windowID = 13
        #expect(state.windows[key] == expected)
        #expect(state.windows.count == 2)
        #expect(state.workspaces == before.workspaces)
    }

    // A background native tab stays in the CoreGraphics list, off screen,
    // and its app leaves it out (AeroSpace tombstones.swift: "Background tabs").
    @Test
    func
        `a tab switch whose old tab id stays listed, with no destroyed notification, keeps the old window and the new tab joins as a new window`()
    {
        var state = twoTerminalWindows()
        let before = state

        _ = state.handle(
            .observed(
                Fixtures.observation(
                    apps: [
                        terminal([
                            Fixtures.window(11, terminalFrame, title: "~"),
                            Fixtures.window(13, notesFrame, title: "vim"),
                        ])
                    ],
                    alsoListed: [Fixtures.listed(12, pid: 501, bounds: notesFrame)])))

        expectInvariantsHold(state)
        #expect(state.windows[WindowKey(rawValue: 2)] == before.windows[WindowKey(rawValue: 2)])
        #expect(state.windows[WindowKey(rawValue: 3)]?.binding.windowID == 13)
        #expect(
            memberWindows(state) == [
                MemberID(rawValue: 1): WindowKey(rawValue: 1), MemberID(rawValue: 2): WindowKey(rawValue: 2),
                MemberID(rawValue: 3): WindowKey(rawValue: 3),
            ])
    }

    @Test func `two window ids gone and two new for one pid count as two closes and two opens`() {
        var state = twoTerminalWindows()

        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([Fixtures.window(13, terminalFrame), Fixtures.window(14, notesFrame)])
                ])))

        expectInvariantsHold(state)
        #expect(
            state.windows.mapValues(\.binding.windowID) == [WindowKey(rawValue: 3): 13, WindowKey(rawValue: 4): 14])
        #expect(
            memberWindows(state) == [
                MemberID(rawValue: 3): WindowKey(rawValue: 3), MemberID(rawValue: 4): WindowKey(rawValue: 4),
            ])
    }

    @Test func `one window id gone and one new of another size for the same pid are a close and an open`() {
        var state = twoTerminalWindows()

        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([
                        Fixtures.window(11, terminalFrame, title: "~"),
                        Fixtures.window(13, Frame(x: 700, y: 300, width: 586, height: 488)),
                    ])
                ])))

        expectInvariantsHold(state)
        #expect(
            state.windows.mapValues(\.binding.windowID) == [WindowKey(rawValue: 1): 11, WindowKey(rawValue: 3): 13])
        #expect(
            memberWindows(state) == [
                MemberID(rawValue: 1): WindowKey(rawValue: 1), MemberID(rawValue: 3): WindowKey(rawValue: 3),
            ])
    }

    @Test func `one id gone in one app and one new in another app are a close and an open`() {
        var state = Fixtures.launchedState(apps: [terminal([Fixtures.window(11, terminalFrame)])])

        _ = state.handle(
            .observed(Fixtures.observation(apps: [terminal([]), notes([Fixtures.window(21, notesFrame)])])))

        expectInvariantsHold(state)
        #expect(state.windows.mapValues(\.binding.windowID) == [WindowKey(rawValue: 2): 21])
    }

    // MARK: Titles and left alone

    @Test func `an empty title leaves the fingerprint's title unchanged and a non-empty one replaces it`() {
        var state = Fixtures.launchedState(apps: [terminal([Fixtures.window(11, terminalFrame, title: "~")])])
        let key = WindowKey(rawValue: 1)

        _ = state.handle(
            .observed(Fixtures.observation(apps: [terminal([Fixtures.window(11, terminalFrame, title: "")])])))
        expectInvariantsHold(state)
        #expect(state.windows[key]?.fingerprint.title == "~")

        _ = state.handle(.observed(Fixtures.observation(apps: [terminal([Fixtures.window(11, terminalFrame)])])))
        expectInvariantsHold(state)
        #expect(state.windows[key]?.fingerprint.title == "~")

        _ = state.handle(
            .observed(Fixtures.observation(apps: [terminal([Fixtures.window(11, terminalFrame, title: "vim")])])))
        expectInvariantsHold(state)
        #expect(state.windows[key]?.fingerprint.title == "vim")
    }

    @Test func `minimizing marks the window left alone and restoring clears it, membership unchanged`() {
        var state = twoTerminalWindows()
        let before = state
        let key = WindowKey(rawValue: 1)

        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([
                        Fixtures.window(11, terminalFrame, title: "~", isMinimized: true),
                        Fixtures.window(12, notesFrame, title: "vim"),
                    ])
                ])))
        expectInvariantsHold(state)
        #expect(state.windows[key]?.isLeftAlone == true)
        #expect(state.workspaces == before.workspaces)

        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([
                        Fixtures.window(11, terminalFrame, title: "~"), Fixtures.window(12, notesFrame, title: "vim"),
                    ])
                ])))
        expectInvariantsHold(state)
        #expect(state.windows[key]?.isLeftAlone == false)
        // The observations start Terminal's restore burst, and change nothing else.
        var expected = before
        expected.restoreBursts = state.restoreBursts
        #expect(state == expected)
    }

    @Test func `hiding the app or entering native fullscreen marks the window left alone`() {
        var state = twoTerminalWindows()

        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([
                        Fixtures.window(11, terminalFrame, isAppHidden: true),
                        Fixtures.window(12, Frame(x: 0, y: 0, width: 1512, height: 982), isFullscreen: true),
                    ])
                ])))

        expectInvariantsHold(state)
        #expect(state.windows.values.allSatisfy { $0.isLeftAlone })
        #expect(state.workspaces.first?.members.count == 2)
    }

    @Test func `a window first seen minimized joins once it is observed restored`() {
        var state = Fixtures.launchedState()

        _ = state.handle(
            .observed(Fixtures.observation(apps: [notes([Fixtures.window(21, notesFrame, isMinimized: true)])])))
        expectInvariantsHold(state)
        #expect(state.windows.isEmpty)

        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [notes([Fixtures.window(21, notesFrame)])], time: .seconds(60))))
        expectInvariantsHold(state)
        #expect(state.windows.values.map(\.binding.windowID) == [21])
        #expect(state.workspaces.first?.members.count == 1)
        #expect(state.windows.values.first?.isLeftAlone == false)
    }

    @Test func `a window unmovable past its settling time joins once it is observed movable`() {
        var state = Fixtures.launchedState()
        var connecting = Fixtures.window(21, notesFrame)
        connecting.isPositionSettable = false

        for seconds in [0, 6, 30] {
            _ = state.handle(
                .observed(Fixtures.observation(apps: [notes([connecting])], time: .seconds(seconds))))
        }
        expectInvariantsHold(state)
        #expect(state.windows.isEmpty)

        _ = state.handle(
            .observed(Fixtures.observation(apps: [notes([Fixtures.window(21, notesFrame)])], time: .seconds(60))))
        expectInvariantsHold(state)
        #expect(state.windows.values.map(\.binding.windowID) == [21])
        #expect(state.workspaces.first?.members.count == 1)
    }

    // MARK: Escaped parked windows

    /// Terminal's window 11 parked by a new workspace: key 1, parked from `terminalFrame`.
    private func parkedTerminalWindow(displays: [Display] = [Fixtures.mainDisplay]) -> WorkspaceState {
        var state = Fixtures.launchedState(
            displays: displays, apps: [terminal([Fixtures.window(11, terminalFrame, title: "~")])])
        _ = state.handle(.newWorkspace)
        return state
    }

    private let parkPoint = CGPoint(x: 1511, y: 981)

    @Test func `a parked window observed back on screen is parked again with exactly one park effect`() {
        var state = parkedTerminalWindow()
        let before = state

        let effects = state.handle(
            .observed(Fixtures.observation(apps: [terminal([Fixtures.window(11, notesFrame, title: "~")])])))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .park(
                    window: WindowKey(rawValue: 1), binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 11),
                    position: parkPoint)
            ])
        #expect(state.windows == before.windows)
    }

    @Test func `a parked window observed back on screen while the left button is down is not parked again`() {
        var state = parkedTerminalWindow()
        var observation = Fixtures.observation(apps: [terminal([Fixtures.window(11, notesFrame, title: "~")])])
        observation.isLeftMouseDown = true

        let effects = state.handle(.observed(observation))

        expectInvariantsHold(state)
        #expect(effects == [])
    }

    /// A parked window seen on any display away from its park point escaped (ADR-0010).
    @Test
    func
        `a parked window seen at its park point stays, and one seen centred on any display away from it is parked again at its own display's corner`()
    {
        let displays = [Fixtures.mainDisplay, Fixtures.sideDisplay]
        var state = parkedTerminalWindow(displays: displays)
        let before = state.workspaces
        // The side display to the right leaves the bottom-left corner clear.
        let corner = CGPoint(x: -799, y: 981)
        let park = Effect.park(
            window: WindowKey(rawValue: 1), binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 11),
            position: corner)
        func seen(at frame: Frame) -> [Effect] {
            let effects = state.handle(
                .observed(
                    Fixtures.observation(displays: displays, apps: [terminal([Fixtures.window(11, frame, title: "~")])])
                ))
            expectInvariantsHold(state)
            return effects
        }

        #expect(seen(at: Frame(x: corner.x, y: corner.y, width: 800, height: 500)) == [])
        #expect(seen(at: Frame(x: 2000, y: 200, width: 800, height: 500)) == [park])
        #expect(seen(at: Frame(x: 1511, y: 981, width: 800, height: 500)) == [park])
        #expect(seen(at: notesFrame) == [park])
        #expect(state.workspaces == before)
        #expect(state.windows[WindowKey(rawValue: 1)]?.visibility == .parked(lastShown: terminalFrame))
    }

    @Test
    func
        `a parked window whose park macOS left higher, centred on a neighbour display, records that point and stays parked`()
    {
        var state = parkedTerminalWindow(displays: besideBothSides)
        let key = WindowKey(rawValue: 1)
        func seen(atX x: Double) -> [Effect] {
            let effects = state.handle(
                .observed(
                    Fixtures.observation(
                        displays: besideBothSides,
                        apps: [
                            terminal([Fixtures.window(11, Frame(x: x, y: 941, width: 800, height: 500), title: "~")])
                        ])))
            expectInvariantsHold(state)
            return effects
        }

        #expect(seen(atX: 1511 + WorkspaceState.parkPointTolerance) == [])
        #expect(state.windows[key]?.parkedTopLeft == CGPoint(x: 1511 + WorkspaceState.parkPointTolerance, y: 941))

        #expect(
            seen(atX: 1511 + WorkspaceState.parkPointTolerance + 1) == [
                .park(
                    window: key, binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 11),
                    position: CGPoint(x: 1511, y: 981))
            ])
        #expect(state.windows[key]?.parkedTopLeft == CGPoint(x: 1511 + WorkspaceState.parkPointTolerance, y: 941))
    }

    @Test func `a parked window that is minimized is not parked again`() {
        var state = parkedTerminalWindow()

        let effects = state.handle(
            .observed(
                Fixtures.observation(apps: [terminal([Fixtures.window(11, notesFrame, title: "~", isMinimized: true)])])
            ))

        expectInvariantsHold(state)
        #expect(effects == [])
    }
}
