import CoreGraphics
import KokoCore
import Testing

/// A display change keeps each display's workspace (ADR-0010): a lost
/// display's workspace hides as its returning one, unless a survivor showing
/// an empty workspace takes it, and comes back on replug; a change of main
/// display or of frames alone switches nothing. On the owner's MacBook and
/// AW2724HF (arrangements A and B, the lid closed), and on a laptop with two
/// identical monitors.
struct DisplayChangeKeepsWorkspacesTests {
    private let macBook = Fixtures.macBookID
    private let external = Fixtures.externalID
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)
    private let macBookAlone = [Fixtures.arrangementA[0]]
    private let arrangement = DisplayConfigurationID(displays: Fixtures.arrangementA.map(\.id))
    private let laptopAlone = DisplayConfigurationID(displays: [Fixtures.macBookID])
    private let lidClosed = DisplayConfigurationID(displays: [Fixtures.externalID])

    /// Terminal's windows 11 and 12 on the MacBook, Notes' 21 and Mail's 31
    /// on the AW2724HF, in arrangement A.
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let vimFrame = Frame(x: 600, y: 200, width: 800, height: 500)
    private let notesFrame = Frame(x: -142, y: -950, width: 960, height: 630)
    private let mailFrame = Frame(x: 500, y: -700, width: 600, height: 400)
    /// Where macOS puts Notes and Mail when the AW2724HF goes away.
    private let notesMovedOntoTheMacBook = Frame(x: 100, y: 100, width: 960, height: 630)
    private let mailMovedOntoTheMacBook = Frame(x: 700, y: 300, width: 600, height: 400)
    /// How far both displays move from arrangement A to B, and the AW2724HF from A to the lid closed.
    private let shift = (x: 242.0, y: 1080.0)

    /// The windows macOS shows, by CoreGraphics id, as the effects leave them.
    private struct World {
        var frames: [UInt32: Frame]
        var minimized: Set<UInt32> = []

        mutating func apply(_ effects: [Effect]) {
            for effect in effects {
                switch effect {
                case .restore(_, let binding, let frame):
                    frames[binding.windowID] = frame
                case .park(_, let binding, let position):
                    guard let frame = frames[binding.windowID] else { continue }
                    frames[binding.windowID] = Frame(
                        x: position.x, y: position.y, width: frame.width, height: frame.height)
                case .focus, .activateKoko, .movePointer, .announce:
                    break
                }
            }
        }

        mutating func shift(_ ids: [UInt32], by offset: (x: Double, y: Double)) {
            for id in ids {
                guard let frame = frames[id] else { continue }
                frames[id] = Frame(
                    x: frame.x + offset.x, y: frame.y + offset.y, width: frame.width, height: frame.height)
            }
        }
    }

    private static let apps: [(pid: Int32, bundleID: String, windows: [UInt32])] = [
        (501, "com.apple.Terminal", [11, 12]), (502, "com.apple.Notes", [21]), (503, "com.apple.mail", [31]),
    ]

    private func binding(_ windowID: UInt32) -> LiveBinding {
        let pid = Self.apps.first { $0.windows.contains(windowID) }?.pid ?? 0
        return LiveBinding(pid: pid, processStart: Double(pid) * 10, windowID: windowID)
    }

    private func observation(_ displays: [Display], _ world: World) -> Observation {
        let apps = Self.apps.compactMap { app -> ObservedApp? in
            let windows = app.windows.compactMap { id in
                world.frames[id].map { Fixtures.window(id, $0, isMinimized: world.minimized.contains(id)) }
            }
            return windows.isEmpty ? nil : Fixtures.app(pid: app.pid, bundleID: app.bundleID, windows: windows)
        }
        return Fixtures.observation(displays: displays, apps: apps)
    }

    private func launch(_ displays: [Display], _ world: World) -> WorkspaceState {
        let state = Fixtures.launchedState(displays: displays, apps: observation(displays, world).apps)
        expectInvariantsHold(state)
        return state
    }

    /// One observation of `world` on `displays`, whose effects `world` then carries out.
    private func observe(_ state: inout WorkspaceState, _ displays: [Display], _ world: inout World) -> [Effect] {
        let effects = state.handle(.observed(observation(displays, world)))
        expectInvariantsHold(state)
        world.apply(effects)
        return effects
    }

    private func key(_ state: WorkspaceState, _ windowID: UInt32) throws -> WindowKey {
        try #require(state.windows.values.first { $0.binding.windowID == windowID }?.key)
    }

    private func member(_ state: WorkspaceState, _ key: WindowKey) throws -> MemberID {
        let id = state.workspaces.compactMap { $0.members.values.first { $0.window == key }?.id }.first
        return try #require(id)
    }

    private func index(_ state: WorkspaceState, of workspace: WorkspaceID?) throws -> Int {
        try #require(state.workspaces.firstIndex { $0.id == workspace })
    }

    private func memberships(_ state: WorkspaceState) -> [WindowKey: WorkspaceID] {
        var memberships: [WindowKey: WorkspaceID] = [:]
        for workspace in state.workspaces {
            for member in workspace.members.values { memberships[member.window] = workspace.id }
        }
        return memberships
    }

    private func parks(of key: WindowKey, in effects: [Effect]) -> [CGPoint] {
        effects.compactMap { if case .park(key, _, let position) = $0 { position } else { nil } }
    }

    private func restores(of key: WindowKey, in effects: [Effect]) -> [Frame] {
        effects.compactMap { if case .restore(key, _, let frame) = $0 { frame } else { nil } }
    }

    private func isFocus(_ effect: Effect) -> Bool {
        switch effect {
        case .focus, .activateKoko: true
        case .restore, .park, .movePointer, .announce: false
        }
    }

    /// Where `app`'s window of `width` parks on `display` among `displays`.
    private func parkPoint(on display: DisplayID, among displays: [Display], app: String, width: Double) throws
        -> CGPoint
    {
        let parking = try #require(displays.first { $0.id == display })
        return ParkingGeometry.parkPoint(
            in: parking.visibleFrame, of: parking.frame,
            corner: ParkingGeometry.corner(for: parking.frame, among: displays.map(\.frame)),
            app: BundleID(rawValue: app), width: width)
    }

    private func shifted(_ frame: Frame, by offset: (x: Double, y: Double)) -> Frame {
        Frame(x: frame.x + offset.x, y: frame.y + offset.y, width: frame.width, height: frame.height)
    }

    /// `frame` scaled and moved from the `from` area into the `to` area.
    private func mapped(_ frame: Frame, from: Frame, into to: Frame) -> Frame {
        Frame(
            x: to.x + (frame.x - from.x) * to.width / from.width,
            y: to.y + (frame.y - from.y) * to.height / from.height,
            width: frame.width * to.width / from.width, height: frame.height * to.height / from.height)
    }

    /// Arrangement A after a first launch with the given windows.
    private func world(_ ids: [UInt32]) -> World {
        let frames: [UInt32: Frame] = [11: terminalFrame, 12: vimFrame, 21: notesFrame, 31: mailFrame]
        return World(frames: frames.filter { ids.contains($0.key) })
    }

    // MARK: Unplug and replug

    @Test
    func
        `unplugging the AW2724HF parks its workspace's windows on the MacBook as its returning workspace, and the replug restores each once on the AW2724HF`()
        throws
    {
        var world = world([11, 21, 31])
        var state = launch(Fixtures.arrangementA, world)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        let (notes, mail) = (try key(state, 21), try key(state, 31))
        let before = memberships(state)
        let stored = state.workspaces[try index(state, of: workspace2)].arrangements[arrangement]
        world.frames[21] = notesMovedOntoTheMacBook
        world.frames[31] = mailMovedOntoTheMacBook

        let unplug = observe(&state, macBookAlone, &world)

        #expect(
            parks(of: notes, in: unplug) == [
                try parkPoint(on: macBook, among: macBookAlone, app: "com.apple.Notes", width: 960)
            ])
        #expect(
            parks(of: mail, in: unplug) == [
                try parkPoint(on: macBook, among: macBookAlone, app: "com.apple.mail", width: 600)
            ])
        #expect(memberships(state) == before)
        #expect(state.desk.shown == [macBook: workspace1])
        #expect(state.desk.returning == [external: workspace2])

        let replug = observe(&state, Fixtures.arrangementA, &world)

        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        #expect(state.desk.returning == [:])
        #expect(memberships(state) == before)
        let visible = Fixtures.arrangementA[1].visibleFrame.rect
        for key in [notes, mail] {
            let restored = restores(of: key, in: replug)
            #expect(restored.count == 1, "\(key)")
            #expect(restored.allSatisfy { visible.contains($0.rect) }, "\(key) at \(restored)")
            #expect(parks(of: key, in: replug) == [], "\(key)")
            #expect(state.windows[key]?.display == external)
        }
        #expect(state.workspaces[try index(state, of: workspace2)].arrangements[arrangement] == stored)
    }

    @Test func `a flap, an unplug then a replug, puts each display back on its own workspace`() throws {
        var world = world([21, 31])
        var state = launch(Fixtures.arrangementA, world)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        let before = memberships(state)
        world.frames[21] = notesMovedOntoTheMacBook
        world.frames[31] = mailMovedOntoTheMacBook

        _ = observe(&state, macBookAlone, &world)
        #expect(state.desk.shown == [macBook: workspace2])
        _ = observe(&state, Fixtures.arrangementA, &world)

        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        #expect(state.desk.returning == [:])
        #expect(memberships(state) == before)
    }

    /// `event`, whose effects `world` then carries out.
    private func act(_ state: inout WorkspaceState, _ event: Event, _ world: inout World) {
        world.apply(state.handle(event))
        expectInvariantsHold(state)
    }

    /// A switch away and back counts as the owner's: the MacBook no longer
    /// holds the AW2724HF's workspace for it.
    @Test
    func
        `after the MacBook took the AW2724HF's workspace and was switched away and back, the replug leaves it on the MacBook and the AW2724HF shows the empty hidden one`()
        throws
    {
        var world = world([21, 31])
        var state = launch(Fixtures.arrangementA, world)
        let (notes, mail) = (try key(state, 21), try key(state, 31))
        let before = memberships(state)
        world.frames[21] = notesMovedOntoTheMacBook
        world.frames[31] = mailMovedOntoTheMacBook
        _ = observe(&state, macBookAlone, &world)
        #expect(state.desk.shown == [macBook: workspace2])
        #expect(state.desk.held == [macBook: workspace2])

        act(&state, .switchTo(workspace1, display: macBook), &world)
        #expect(state.desk.held == [:])
        act(&state, .switchTo(workspace2, display: macBook), &world)
        let replug = observe(&state, Fixtures.arrangementA, &world)

        #expect(state.desk.shown == [macBook: workspace2, external: workspace1])
        #expect(state.desk.returning == [:])
        #expect(state.desk.held == [:])
        #expect(memberships(state) == before)
        // Arrangement A places them on the AW2724HF: they are mapped onto the MacBook that shows them.
        let visible = Fixtures.arrangementA[0].visibleFrame.rect
        for key in [notes, mail] {
            #expect(restores(of: key, in: replug).allSatisfy { visible.contains($0.rect) }, "\(key)")
            #expect(parks(of: key, in: replug) == [], "\(key)")
            #expect(state.windows[key]?.display == macBook)
        }
    }

    /// The MacBook keeps Workspace 1 with Terminal at the unplug, so the
    /// AW2724HF's Workspace 2 hides; the owner then switches the MacBook to
    /// it. The AW2724HF gets back a hidden workspace that prefers it,
    /// Workspace 1 with Terminal, else a new empty one.
    @Test(arguments: [false, true])
    func
        `a replug leaves the AW2724HF's workspace on the MacBook the owner switched to it, and the AW2724HF shows a hidden workspace that prefers it, else a new one`(
            prefersTheAW: Bool
        ) throws
    {
        var world = world([11, 21, 31])
        var state = launch(Fixtures.arrangementA, world)
        if prefersTheAW { state.prefer([1: external]) }
        let terminal = try key(state, 11)
        let before = memberships(state)
        world.frames[21] = notesMovedOntoTheMacBook
        world.frames[31] = mailMovedOntoTheMacBook
        _ = observe(&state, macBookAlone, &world)
        #expect(state.desk.shown == [macBook: workspace1])
        #expect(state.desk.held == [:])
        act(&state, .switchTo(workspace2, display: macBook), &world)

        let replug = observe(&state, Fixtures.arrangementA, &world)

        #expect(state.desk.shown[macBook] == workspace2)
        let shownOnTheAW = try #require(state.desk.shown[external])
        #expect(state.desk.returning == [:])
        #expect(memberships(state) == before)
        if prefersTheAW {
            #expect(shownOnTheAW == workspace1)
            #expect(restores(of: terminal, in: replug).count == 1)
            #expect(state.windows[terminal]?.display == external)
        } else {
            #expect(state.workspaces[try index(state, of: shownOnTheAW)].number == 3)
            #expect(state.workspaces[try index(state, of: shownOnTheAW)].members.isEmpty)
            #expect(restores(of: terminal, in: replug) == [])
        }
    }

    /// A third display to the MacBook's right, with Mail on it.
    private let rightDisplay = Display(
        id: DisplayID(uuid: "5E7A9C1B-2D4F-4A6E-9B8C-1F3D5E7A9C2B", index: 0),
        frame: Frame(x: 1470, y: 0, width: 1920, height: 1080),
        visibleFrame: Frame(x: 1470, y: 0, width: 1920, height: 1080), isMain: false)

    /// With three displays, the empty MacBook takes the right display's
    /// workspace at the unplug. Left alone, the replug takes it back; moved
    /// by the owner to the AW2724HF, it stays there and the right display
    /// gets a new workspace (the only hidden one left has Notes).
    @Test(arguments: [false, true])
    func
        `with three displays, a replug takes back the workspace the MacBook took at the unplug, unless the owner moved it to the AW2724HF`(
            moved: Bool
        ) throws
    {
        let three = Fixtures.arrangementA + [rightDisplay]
        var world = World(frames: [21: notesFrame, 31: Frame(x: 1600, y: 100, width: 600, height: 400)])
        var state = launch(three, world)
        let workspace3 = WorkspaceID(rawValue: 3)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2, rightDisplay.id: workspace3])
        let mail = try key(state, 31)
        let before = memberships(state)
        world.frames[31] = mailMovedOntoTheMacBook
        _ = observe(&state, Fixtures.arrangementA, &world)
        #expect(state.desk.shown == [macBook: workspace3, external: workspace2])
        #expect(state.desk.held == [macBook: workspace3])
        if moved {
            act(&state, .moveWorkspaceToDisplay(from: macBook, to: external), &world)
            #expect(state.desk.shown == [macBook: workspace1, external: workspace3])
            #expect(state.desk.held == [:])
        }

        _ = observe(&state, three, &world)

        #expect(state.desk.returning == [:])
        #expect(state.desk.held == [:])
        #expect(memberships(state) == before)
        if moved {
            #expect(state.desk.shown[macBook] == workspace1)
            #expect(state.desk.shown[external] == workspace3)
            let right = try #require(state.desk.shown[rightDisplay.id])
            #expect(state.workspaces[try index(state, of: right)].number == 4)
            #expect(state.windows[mail]?.display == external)
        } else {
            #expect(state.desk.shown == [macBook: workspace1, external: workspace2, rightDisplay.id: workspace3])
            #expect(state.windows[mail]?.display == rightDisplay.id)
        }
    }

    /// ⌃⌥⌘N on the MacBook that took the right display's workspace shows a
    /// new one there, so the MacBook no longer holds it; the replug takes
    /// it back, as it is hidden.
    @Test func `⌃⌥⌘N on the MacBook that took a gone display's workspace ends the hold, and the replug takes it back`()
        throws
    {
        let three = Fixtures.arrangementA + [rightDisplay]
        var world = World(frames: [21: notesFrame, 31: Frame(x: 1600, y: 100, width: 600, height: 400)])
        var state = launch(three, world)
        let workspace3 = WorkspaceID(rawValue: 3)
        world.frames[31] = mailMovedOntoTheMacBook
        _ = observe(&state, Fixtures.arrangementA, &world)
        #expect(state.desk.held == [macBook: workspace3])

        act(&state, .newWorkspace, &world)
        let created = try #require(state.desk.shown[macBook])
        #expect(created != workspace3)
        #expect(state.desk.held == [:])

        _ = observe(&state, three, &world)

        #expect(state.desk.shown == [macBook: created, external: workspace2, rightDisplay.id: workspace3])
        #expect(state.desk.held == [:])
        #expect(state.desk.returning == [:])
    }

    /// A swap of the MacBook's and the AW2724HF's workspaces is the owner's:
    /// the right display's workspace, which the MacBook took at the unplug,
    /// stays on the AW2724HF at the replug, and the right display gets the
    /// MacBook's empty Workspace 1, hidden since the unplug.
    @Test
    func `a swap after the MacBook took a gone display's workspace leaves it where the swap put it at the replug`()
        throws
    {
        let three = Fixtures.arrangementA + [rightDisplay]
        var world = World(frames: [21: notesFrame, 31: Frame(x: 1600, y: 100, width: 600, height: 400)])
        var state = launch(three, world)
        let workspace3 = WorkspaceID(rawValue: 3)
        let mail = try key(state, 31)
        world.frames[31] = mailMovedOntoTheMacBook
        _ = observe(&state, Fixtures.arrangementA, &world)
        #expect(state.desk.held == [macBook: workspace3])

        act(&state, .swapShownWorkspaces(from: macBook, to: external), &world)
        #expect(state.desk.shown == [macBook: workspace2, external: workspace3])
        #expect(state.desk.held == [:])

        _ = observe(&state, three, &world)

        #expect(state.desk.shown[macBook] == workspace2)
        #expect(state.desk.shown[external] == workspace3)
        #expect(state.desk.shown[rightDisplay.id] == workspace1)
        #expect(state.desk.held == [:])
        #expect(state.windows[mail]?.display == external)
    }

    /// The AW2724HF leaves with an empty Workspace 2, which hides as its
    /// returning workspace. A display plugged in meanwhile gets a new
    /// workspace, not Workspace 2, so the AW2724HF's replug gets Workspace 2
    /// back: no display shows it without the owner putting it there.
    @Test
    func `a display plugged in while the AW2724HF is gone gets a new workspace, not the AW2724HF's returning one`()
        throws
    {
        var world = world([11])
        var state = launch(Fixtures.arrangementA, world)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        _ = observe(&state, macBookAlone, &world)
        #expect(state.desk.returning == [external: workspace2])

        _ = observe(&state, macBookAlone + [rightDisplay], &world)
        let right = try #require(state.desk.shown[rightDisplay.id])
        #expect(right != workspace2)
        #expect(state.desk.returning == [external: workspace2])

        _ = observe(&state, Fixtures.arrangementA + [rightDisplay], &world)

        #expect(state.desk.shown == [macBook: workspace1, external: workspace2, rightDisplay.id: right])
        #expect(state.desk.returning == [:])
    }

    @Test(arguments: [false, true])
    func `the returning display takes its workspace out of build and keeps edits to it`(
        previousIsShownElsewhere: Bool
    ) throws {
        var world = world([21])
        var state = launch(Fixtures.arrangementA, world)
        let owners = memberships(state)
        world.frames[21] = notesMovedOntoTheMacBook
        _ = observe(&state, macBookAlone, &world)
        act(&state, .setBuildMode(true), &world)
        #expect(state.desk.buildDisplay == macBook)
        #expect(state.desk.held[macBook] == workspace2)
        act(&state, .rename(workspace2, to: "Code"), &world)
        if previousIsShownElsewhere {
            // This new display takes the hidden, empty workspace 1, which the
            // MacBook would otherwise receive when the AW2724HF takes back 2.
            _ = observe(&state, macBookAlone + [rightDisplay], &world)
            #expect(state.desk.shown[rightDisplay.id] == workspace1)
            #expect(state.desk.view == .building)
        }
        let final = Fixtures.arrangementA + (previousIsShownElsewhere ? [rightDisplay] : [])
        _ = observe(&state, final, &world)

        #expect(state.desk.view == .normal)
        #expect(state.desk.buildDisplay == nil)
        #expect(state.desk.shown[macBook] == (previousIsShownElsewhere ? WorkspaceID(rawValue: 3) : workspace1))
        #expect(state.desk.previous[macBook] == workspace2)
        #expect(state.desk.held.isEmpty)
        #expect(state.desk.returning.isEmpty)
        #expect(state.shownWorkspace(on: external)?.id == workspace2)
        #expect(state.shownWorkspace(on: external)?.name == "Code")
        #expect(memberships(state) == owners)
    }

    @Test func `a change of main display or resolution keeps the same build workspace and its name prompt`() throws {
        var world = world([11, 21])
        var state = launch(Fixtures.arrangementA, world)
        act(&state, .newWorkspace, &world)
        let built = try #require(state.namePrompt)
        let id = try #require(state.desk.buildDisplay)
        var resized = Fixtures.arrangementB
        let laptop = try #require(resized.firstIndex { $0.id == id })
        resized[laptop].frame.width += 200
        resized[laptop].visibleFrame.width += 200
        for displays in [Fixtures.arrangementB, resized] {
            _ = observe(&state, displays, &world)
            #expect(state.desk.view == .building)
            #expect(state.desk.buildDisplay == id)
            #expect(state.desk.shown[id] == built)
            #expect(state.namePrompt == built)
        }
    }

    /// The replug gives the AW2724HF its returning workspace back while
    /// Notes, a member of it, is held on the MacBook, which shows Workspace
    /// 1 again: until the button is up Notes is on a display that shows
    /// another workspace than its own. Seen in `RandomSequenceTests`, seed 1
    /// with the `workspaceMove` weight at 0.005.
    @Test
    func
        `a replug seen mid-drag takes the held window's workspace to the AW2724HF, and a drop on a MacBook zone moves it into Workspace 1's zone`()
        throws
    {
        var world = world([21, 31])
        var state = launch(Fixtures.arrangementA, world)
        let notes = try key(state, 21)
        let notesMember = try member(state, notes)
        world.frames[21] = notesMovedOntoTheMacBook
        world.frames[31] = mailMovedOntoTheMacBook
        _ = observe(&state, macBookAlone, &world)
        #expect(state.desk.shown == [macBook: workspace2])
        let start = try #require(world.frames[21])
        let titleBar = CGPoint(x: start.x + 100, y: start.y + 10)
        func moved(to cursor: CGPoint) -> Frame {
            Frame(
                x: start.x + cursor.x - titleBar.x, y: start.y + cursor.y - titleBar.y, width: start.width,
                height: start.height)
        }
        let first = CGPoint(x: titleBar.x + 40, y: titleBar.y + 40)
        let cursor = CGPoint(x: 300, y: 400)
        let leftHalf = Frame(x: 0, y: 33, width: 735, height: 857)
        let own = try index(state, of: workspace1)
        let left = try #require(state.workspaces[own].arrangements[arrangement]?.zoneLayout?.zones.first)

        _ = state.handle(.pointer(.down(location: titleBar, window: Fixtures.listed(21, pid: 502, bounds: start))))
        _ = state.handle(.pointer(.dragged(location: first, frame: moved(to: first))))
        world.frames[21] = moved(to: first)
        var replug = observation(Fixtures.arrangementA, world)
        replug.isLeftMouseDown = true
        #expect(state.handle(.observed(replug)) == [])
        expectInvariantsHold(state)
        #expect(state.isDeskReassertPending)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        #expect(state.windows[notes]?.display == macBook)
        _ = state.handle(.pointer(.dragged(location: cursor, frame: moved(to: cursor))))
        let effects = state.handle(.pointer(.up(location: cursor, frame: moved(to: cursor))))

        expectInvariantsHold(state)
        #expect(effects == [.restore(window: notes, binding: binding(21), frame: leftHalf)])
        world.apply(effects)
        #expect(memberships(state)[notes] == workspace1)
        #expect(
            state.workspaces[own].arrangements[arrangement]?.placements[notesMember]
                == .zone(id: left.id, display: macBook))

        _ = observe(&state, Fixtures.arrangementA, &world)

        #expect(!state.isDeskReassertPending)
        #expect(memberships(state)[notes] == workspace1)
        #expect(state.windows[notes]?.visibility == .shown(frame: leftHalf))
        #expect(state.windows[notes]?.display == macBook)
    }

    @Test
    func `the display just gone leaves its windows parked in their workspace at that scan and the next settled one`()
        throws
    {
        var world = world([11, 21, 31])
        var state = launch(Fixtures.arrangementA, world)
        let (notes, mail) = (try key(state, 21), try key(state, 31))
        let before = memberships(state)
        world.frames[21] = notesMovedOntoTheMacBook
        world.frames[31] = mailMovedOntoTheMacBook

        // The same scan sees the display gone and its windows on the MacBook,
        // and macOS has not carried out the parks by the next one.
        let atTheChange = state.handle(.observed(observation(macBookAlone, world)))
        expectInvariantsHold(state)
        #expect(memberships(state) == before)
        let settled = state.handle(.observed(observation(macBookAlone, world)))

        expectInvariantsHold(state)
        #expect(memberships(state) == before)
        for key in [notes, mail] {
            #expect(parks(of: key, in: atTheChange).count == 1, "\(key)")
            #expect(parks(of: key, in: settled).count == 1, "\(key)")
            guard case .parked = state.windows[key]?.visibility else {
                Issue.record("\(key) is not parked")
                continue
            }
        }
    }

    @Test(arguments: ["last focused", "lowest key", "minimized"])
    func `an unplug that parks the focused window focuses a shown member of the MacBook's workspace`(case: String)
        throws
    {
        var world = world([11, 12, 21, 31])
        var state = launch(Fixtures.arrangementA, world)
        let (terminal, vim) = (try key(state, 11), try key(state, 12))
        if `case` == "last focused" { _ = state.handle(.activated(pid: 501, focusedWindow: 12)) }
        _ = state.handle(.activated(pid: 502, focusedWindow: 21))
        #expect(state.focusedWindow == (try key(state, 21)))
        if `case` == "minimized" { world.minimized = [11, 12] }
        world.frames[21] = notesMovedOntoTheMacBook
        world.frames[31] = mailMovedOntoTheMacBook

        let effects = observe(&state, macBookAlone, &world)

        let expected: Effect =
            switch `case` {
            case "last focused": .focus(window: vim, binding: binding(12))
            case "lowest key": .focus(window: terminal, binding: binding(11))
            default: .activateKoko
            }
        #expect(effects.filter(isFocus) == [expected])
        #expect(effects.last == expected)
    }

    @Test
    func `an unplug with the MacBook's workspace empty hands it the focused window's workspace and focuses nothing`()
        throws
    {
        var world = world([21, 31])
        var state = launch(Fixtures.arrangementA, world)
        _ = state.handle(.activated(pid: 502, focusedWindow: 21))
        world.frames[21] = notesMovedOntoTheMacBook
        world.frames[31] = mailMovedOntoTheMacBook

        let effects = observe(&state, macBookAlone, &world)

        #expect(state.desk.shown == [macBook: workspace2])
        #expect(effects.filter(isFocus) == [])
    }

    @Test
    func `an unplug that hands the MacBook the AW2724HF's workspace while the name prompt is open closes the prompt`()
        throws
    {
        var world = world([11, 21, 31])
        var state = launch(Fixtures.arrangementA, world)
        world.apply(state.handle(.newWorkspace))
        expectInvariantsHold(state)
        let created = try #require(state.namePrompt)
        world.frames[21] = notesMovedOntoTheMacBook
        world.frames[31] = mailMovedOntoTheMacBook

        _ = observe(&state, macBookAlone, &world)

        #expect(state.desk.shown == [macBook: workspace2])
        #expect(state.desk.previous[macBook] == created)
        #expect(state.namePrompt == nil)
        #expect(state.desk.view == .normal)
    }

    @Test
    func
        `a relaunch with the AW2724HF unplugged while koko was stopped parks its workspace's windows on the MacBook, and plugging it in gives them back`()
        throws
    {
        var world = world([11, 21, 31])
        var state = launch(Fixtures.arrangementA, world)
        let (notes, mail) = (try key(state, 21), try key(state, 31))
        let before = memberships(state)
        world.apply(state.handle(.quit(at: Fixtures.savedAt)))
        let saved = try RuntimeStateCodec.decode(RuntimeStateCodec.encode(state))
        world.frames[21] = notesMovedOntoTheMacBook
        world.frames[31] = mailMovedOntoTheMacBook

        var relaunched = WorkspaceState()
        let effects = relaunched.handle(
            .launched(
                persisted: saved, observation: observation(macBookAlone, world), bootSession: Fixtures.bootSession)
        )
        world.apply(effects)

        expectInvariantsHold(relaunched)
        #expect(relaunched.desk.shown == [macBook: workspace1])
        #expect(relaunched.desk.returning == [external: workspace2])
        #expect(memberships(relaunched) == before)
        #expect(
            parks(of: notes, in: effects) == [
                try parkPoint(on: macBook, among: macBookAlone, app: "com.apple.Notes", width: 960)
            ])
        #expect(
            parks(of: mail, in: effects) == [
                try parkPoint(on: macBook, among: macBookAlone, app: "com.apple.mail", width: 600)
            ])

        let plug = observe(&relaunched, Fixtures.arrangementA, &world)

        #expect(relaunched.desk.shown == [macBook: workspace1, external: workspace2])
        #expect(memberships(relaunched) == before)
        #expect(restores(of: notes, in: plug) == [notesFrame])
        #expect(restores(of: mail, in: plug) == [mailFrame])
    }

    @Test func `the laptop alone with its workspace empty takes the first twin's workspace and the other one hides`()
        throws
    {
        let twin = "8F2A6D4C-3B1E-4A9F-9C7D-2E5B6A1C3D4F"
        let twin1 = Display(
            id: DisplayID(uuid: twin, index: 0), frame: Frame(x: 1470, y: 0, width: 1920, height: 1080),
            visibleFrame: Frame(x: 1470, y: 30, width: 1920, height: 1050), isMain: false)
        let twin2 = Display(
            id: DisplayID(uuid: twin, index: 1), frame: Frame(x: 3390, y: 0, width: 1920, height: 1080),
            visibleFrame: Frame(x: 3390, y: 30, width: 1920, height: 1050), isMain: false)
        let displays = macBookAlone + [twin1, twin2]
        var world = World(frames: [
            21: Frame(x: 1600, y: 100, width: 960, height: 630), 31: Frame(x: 3500, y: 100, width: 600, height: 400),
        ])
        var state = launch(displays, world)
        let laptopsOwn = try #require(state.desk.shown[macBook])
        let first = try #require(state.desk.shown[twin1.id])
        let second = try #require(state.desk.shown[twin2.id])
        let before = memberships(state)
        world.frames[21] = notesMovedOntoTheMacBook
        world.frames[31] = mailMovedOntoTheMacBook

        _ = observe(&state, macBookAlone, &world)

        #expect(state.desk.shown == [macBook: first])
        #expect(state.desk.previous[macBook] == laptopsOwn)
        #expect(state.desk.returning == [twin1.id: first, twin2.id: second])
        #expect(memberships(state) == before)
    }

    @Test
    func
        `a window minimized while its display went away comes back on the display that took its workspace once it is restored`()
        throws
    {
        let third = Display(
            id: DisplayID(uuid: "8F2A6D4C-3B1E-4A9F-9C7D-2E5B6A1C3D4F", index: 0),
            frame: Frame(x: 1470, y: 0, width: 1920, height: 1080),
            visibleFrame: Frame(x: 1470, y: 30, width: 1920, height: 1050), isMain: false)
        let displays = Fixtures.arrangementA + [third]
        var world = World(frames: [11: terminalFrame, 21: Frame(x: 1600, y: 100, width: 960, height: 630)])
        var state = launch(displays, world)
        let notes = try key(state, 21)
        let taken = try #require(state.desk.shown[third.id])
        world.minimized = [21]
        _ = observe(&state, displays, &world)

        _ = observe(&state, Fixtures.arrangementA, &world)
        #expect(state.desk.shown[external] == taken)
        world.minimized = []
        world.frames[21] = Frame(x: 300, y: 200, width: 960, height: 630)
        let effects = observe(&state, Fixtures.arrangementA, &world)

        #expect(restores(of: notes, in: effects).count == 1)
        #expect(state.windows[notes]?.display == external)
    }

    // MARK: The lid

    @Test
    func `a lid close with the AW2724HF's workspace empty shows the MacBook's there, and the lid open gives it back`()
        throws
    {
        var world = world([11])
        var state = launch(Fixtures.arrangementA, world)
        let terminal = try key(state, 11)
        world.frames[11] = Frame(x: 200, y: 200, width: 800, height: 500)

        _ = observe(&state, Fixtures.lidClosed, &world)

        #expect(state.desk.shown == [external: workspace1])
        #expect(state.desk.previous[external] == workspace2)
        #expect(state.desk.returning == [macBook: workspace1])
        #expect(state.windows[terminal]?.display == external)

        _ = observe(&state, Fixtures.arrangementA, &world)

        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        #expect(state.desk.returning == [:])
        #expect(state.windows[terminal]?.display == macBook)
    }

    @Test
    func
        `a lid close with the AW2724HF's workspace holding members keeps it there, moved with the display, and hides the MacBook's`()
        throws
    {
        var world = world([11, 21, 31])
        var state = launch(Fixtures.arrangementA, world)
        let (terminal, notes, mail) = (try key(state, 11), try key(state, 21), try key(state, 31))
        world.shift([21, 31], by: shift)
        world.frames[11] = Frame(x: 300, y: 300, width: 800, height: 500)

        let effects = observe(&state, Fixtures.lidClosed, &world)

        #expect(state.desk.shown == [external: workspace2])
        #expect(state.desk.returning == [macBook: workspace1])
        #expect(
            parks(of: terminal, in: effects) == [
                try parkPoint(on: external, among: Fixtures.lidClosed, app: "com.apple.Terminal", width: 800)
            ])
        let index = try index(state, of: workspace2)
        for (key, frame) in [(notes, notesFrame), (mail, mailFrame)] {
            #expect(state.windows[key]?.visibility == .shown(frame: shifted(frame, by: shift)))
            #expect(
                state.workspaces[index].arrangements[lidClosed]?.placements[try member(state, key)]
                    == .free(frame: shifted(frame, by: shift), display: external))
        }

        _ = observe(&state, Fixtures.arrangementA, &world)

        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        #expect(state.windows[terminal]?.visibility == .shown(frame: terminalFrame))
    }

    // MARK: Same displays, new frames

    @Test
    func `arrangement A becoming B switches nothing and moves each frame with its display, and B to A moves it back`()
        throws
    {
        var world = world([11, 21, 31])
        var state = launch(Fixtures.arrangementA, world)
        let terminal = try key(state, 11)
        // The MacBook shows a new, empty workspace, so Terminal's is hidden and parked.
        world.apply(state.handle(.newWorkspace))
        _ = state.handle(.setBuildMode(false))
        expectInvariantsHold(state)
        let before = state
        world.shift([11, 21, 31], by: shift)

        let toB = observe(&state, Fixtures.arrangementB, &world)

        #expect(state.desk == before.desk)
        #expect(memberships(state) == memberships(before))
        // No shown window parks; the hidden one parks again at its display's moved corner.
        #expect(toB.filter { if case .park = $0 { true } else { false } }.count == 1)
        #expect(
            parks(of: terminal, in: toB) == [
                try parkPoint(on: macBook, among: Fixtures.arrangementB, app: "com.apple.Terminal", width: 800)
            ])
        for (key, window) in before.windows {
            #expect(state.windows[key]?.display == window.display)
            guard case .shown(let frame) = window.visibility else { continue }
            #expect(state.windows[key]?.visibility == .shown(frame: shifted(frame, by: shift)))
        }

        world.shift([11, 21, 31], by: (-shift.x, -shift.y))
        let toA = observe(&state, Fixtures.arrangementA, &world)

        #expect(state.desk == before.desk)
        #expect(
            parks(of: terminal, in: toA) == [
                try parkPoint(on: macBook, among: Fixtures.arrangementA, app: "com.apple.Terminal", width: 800)
            ])
        for (key, window) in before.windows {
            #expect(state.windows[key]?.visibility == window.visibility)
            #expect(state.windows[key]?.display == window.display)
        }
    }

    @Test
    func `a new resolution on the AW2724HF keeps its workspace with every member, mapped onto it, and parks nothing`()
        throws
    {
        var world = world([11, 21, 31])
        var state = launch(Fixtures.arrangementA, world)
        let (notes, mail) = (try key(state, 21), try key(state, 31))
        let before = memberships(state)
        let old = Fixtures.arrangementA[1].visibleFrame
        let resized = Display(
            id: external, frame: Frame(x: -242, y: -1440, width: 2560, height: 1440),
            visibleFrame: Frame(x: -242, y: -1410, width: 2560, height: 1410), isMain: false)

        let effects = observe(&state, [Fixtures.arrangementA[0], resized], &world)

        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        #expect(memberships(state) == before)
        #expect(effects.allSatisfy { if case .park = $0 { false } else { true } })
        let index = try index(state, of: workspace2)
        for (key, frame) in [(notes, notesFrame), (mail, mailFrame)] {
            let expected = mapped(frame, from: old, into: resized.visibleFrame)
            #expect(state.windows[key]?.visibility == .shown(frame: expected))
            #expect(
                state.workspaces[index].arrangements[arrangement]?.placements[try member(state, key)]
                    == .free(frame: expected, display: external))
        }
    }

    // MARK: Arrangements

    @Test
    func
        `seeding an unseen configuration copies each workspace's one layout, keeps every zone placement's id and lands the gone display's placements on main`()
        throws
    {
        var world = world([11, 21, 31])
        var state = launch(Fixtures.arrangementA, world)
        let (terminal, notes, mail) = (try key(state, 11), try key(state, 21), try key(state, 31))
        let (terminalMember, notesMember, mailMember) = (
            try member(state, terminal), try member(state, notes), try member(state, mail)
        )
        let external = Fixtures.arrangementA[1]
        let main = Fixtures.arrangementA[0]
        let own = try index(state, of: workspace1)
        let other = try index(state, of: workspace2)
        let macBookLayout = try #require(state.workspaces[own].arrangements[arrangement]?.zoneLayout)
        let awLayout = try #require(state.workspaces[other].arrangements[arrangement]?.zoneLayout)
        state.workspaces[own].arrangements[arrangement]?.placements[terminalMember] = .zone(
            id: macBookLayout.zones[1].id, display: macBook)
        state.workspaces[other].arrangements[arrangement]?.placements[mailMember] = .zone(
            id: awLayout.zones[1].id, display: external.id)
        expectInvariantsHold(state)
        world.frames[21] = notesMovedOntoTheMacBook
        world.frames[31] = mailMovedOntoTheMacBook

        _ = observe(&state, macBookAlone, &world)

        #expect(
            state.workspaces[own].arrangements[laptopAlone]
                == Arrangement(
                    zoneLayout: macBookLayout,
                    placements: [terminalMember: .zone(id: macBookLayout.zones[1].id, display: macBook)]))
        #expect(
            state.workspaces[other].arrangements[laptopAlone]
                == Arrangement(
                    zoneLayout: awLayout,
                    placements: [
                        notesMember: .free(
                            frame: mapped(notesFrame, from: external.visibleFrame, into: main.visibleFrame),
                            display: macBook),
                        mailMember: .zone(id: awLayout.zones[1].id, display: macBook),
                    ]))
    }

    @Test
    func
        `after a lid close the AW2724HF alone resolves the MacBook workspace's zones in its own visible frame, the layout keeping its ids`()
        throws
    {
        var world = world([11])
        var state = launch(Fixtures.arrangementA, world)
        let terminal = try key(state, 11)
        let own = try index(state, of: workspace1)
        let layout = try #require(state.workspaces[own].arrangements[arrangement]?.zoneLayout)
        let terminalMember = try member(state, terminal)
        state.workspaces[own].arrangements[arrangement]?.placements[terminalMember] = .zone(
            id: layout.zones[1].id, display: macBook)
        expectInvariantsHold(state)
        world.frames[11] = Frame(x: 200, y: 200, width: 800, height: 500)

        let effects = observe(&state, Fixtures.lidClosed, &world)

        #expect(state.desk.shown == [external: workspace1])
        #expect(state.workspaces[own].arrangements[lidClosed]?.zoneLayout == layout)
        let rightHalf = Frame(
            ZoneGeometry.frame(for: layout.zones[1].rect.fraction, in: Fixtures.lidClosed[0].visibleFrame.rect))
        #expect(rightHalf == Frame(x: 960, y: 30, width: 960, height: 1050))
        #expect(restores(of: terminal, in: effects) == [rightHalf])
        #expect(state.windows[terminal]?.visibility == .shown(frame: rightHalf))
    }

    @Test
    func
        `a lid close in arrangement A then a lid open in B centres every free placement on its own display and changes no membership after`()
        throws
    {
        var world = world([11, 21, 31])
        var state = launch(Fixtures.arrangementA, world)
        let before = memberships(state)
        world.shift([21, 31], by: shift)
        world.frames[11] = Frame(x: 300, y: 300, width: 800, height: 500)
        _ = observe(&state, Fixtures.lidClosed, &world)

        _ = observe(&state, Fixtures.arrangementB, &world)

        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        for workspace in state.workspaces {
            for (member, placement) in workspace.arrangements[arrangement]?.placements ?? [:] {
                guard case .free(let frame, let display) = placement else { continue }
                let own = Fixtures.arrangementB.first { $0.id == display }
                #expect(own?.frame.rect.contains(frame.center) == true, "member \(member) at \(frame)")
            }
        }
        _ = observe(&state, Fixtures.arrangementB, &world)
        #expect(memberships(state) == before)
    }

    // MARK: Zone layouts on either display

    @Test
    func
        `a layout chosen in arrangement B on the AW2724HF gives the same zone fractions in the MacBook's visible frame when the workspace shows there`()
        throws
    {
        var world = World(frames: [11: terminalFrame])
        var state = launch(Fixtures.arrangementB, world)
        let terminal = try key(state, 11)
        #expect(state.desk.shown == [external: workspace1, macBook: workspace2])
        let thirds = try #require(BuiltInTemplates.all.first { $0.name == "Thirds" })
        _ = state.handle(.setBuildMode(true))
        world.apply(state.handle(.chooseTemplate(thirds, on: external)))
        let own = try index(state, of: workspace1)
        let layout = try #require(state.workspaces[own].arrangements[arrangement]?.zoneLayout)
        #expect(layout.zones.map(\.rect) == thirds.zones)
        let terminalMember = try member(state, terminal)
        state.workspaces[own].arrangements[arrangement]?.placements[terminalMember] = .zone(
            id: layout.zones[2].id, display: external)
        world.apply(state.handle(.newWorkspace))
        _ = state.handle(.setBuildMode(false))
        _ = state.handle(.pointer(.down(location: CGPoint(x: 900, y: 1500), window: nil)))
        expectInvariantsHold(state)
        #expect(state.focusedDisplay == macBook)

        let effects = state.handle(.switchToNumber(1, display: nil))

        expectInvariantsHold(state)
        #expect(state.desk.shown[macBook] == workspace1)
        let macBookB = Fixtures.arrangementB[1]
        let rightThird = Frame(ZoneGeometry.frame(for: thirds.zones[2].fraction, in: macBookB.visibleFrame.rect))
        #expect(restores(of: terminal, in: effects) == [rightThird])
        #expect(state.workspaces[own].arrangements[arrangement]?.zoneLayout == layout)
    }

    @Test func `in arrangement B the main display's workspace shows its own zones on the AW2724HF`() throws {
        var world = world([11, 21, 31])
        var state = launch(Fixtures.arrangementA, world)
        world.shift([11, 21, 31], by: shift)
        _ = observe(&state, Fixtures.arrangementB, &world)
        _ = state.handle(.setBuildMode(true))
        #expect(state.desk.shown[external] == workspace2)

        #expect(
            ZoneOverlayModel(state).zones == [
                Frame(x: 0, y: 30, width: 960, height: 1050), Frame(x: 960, y: 30, width: 960, height: 1050),
            ])
    }

    @Test func `in arrangement B a drop on the AW2724HF snaps into a zone of its workspace's layout`() throws {
        var world = world([11, 21, 31])
        var state = launch(Fixtures.arrangementA, world)
        world.shift([11, 21, 31], by: shift)
        _ = observe(&state, Fixtures.arrangementB, &world)
        let notes = try key(state, 21)
        let index = try index(state, of: workspace2)
        let left = try #require(state.workspaces[index].arrangements[arrangement]?.zoneLayout?.zones.first)
        let frame = shifted(notesFrame, by: shift)
        let titleBar = CGPoint(x: frame.x + 300, y: frame.y + 10)
        let cursor = CGPoint(x: 500, y: 600)
        let dropped = Frame(
            x: frame.x + cursor.x - titleBar.x, y: frame.y + cursor.y - titleBar.y, width: frame.width,
            height: frame.height)

        _ = state.handle(.pointer(.down(location: titleBar, window: Fixtures.listed(21, pid: 502, bounds: frame))))
        _ = state.handle(.pointer(.dragged(location: cursor, frame: dropped)))
        let effects = state.handle(.pointer(.up(location: cursor, frame: dropped)))

        expectInvariantsHold(state)
        let leftHalf = Frame(x: 0, y: 30, width: 960, height: 1050)
        #expect(effects == [.restore(window: notes, binding: binding(21), frame: leftHalf)])
        #expect(
            state.workspaces[index].arrangements[arrangement]?.placements[try member(state, notes)]
                == .zone(id: left.id, display: external))
    }

    @Test func `a state saved in arrangement B shows its workspace's zones on the MacBook in A`() throws {
        var world = World(frames: [11: shifted(terminalFrame, by: shift)])
        let state = launch(Fixtures.arrangementB, world)
        let saved = try RuntimeStateCodec.decode(RuntimeStateCodec.encode(state))
        var relaunched = WorkspaceState()
        world.apply(
            relaunched.handle(
                .launched(
                    persisted: saved, observation: observation(Fixtures.arrangementB, world),
                    bootSession: Fixtures.bootSession)))
        expectInvariantsHold(relaunched)
        world.shift([11], by: (-shift.x, -shift.y))

        _ = observe(&relaunched, Fixtures.arrangementA, &world)
        _ = relaunched.handle(.setBuildMode(true))

        let shown = try #require(relaunched.shownWorkspace(on: macBook))
        #expect(shown.arrangements[arrangement]?.zoneLayout != nil)
        #expect(
            ZoneOverlayModel(relaunched).zones == [
                Frame(x: 0, y: 33, width: 735, height: 857), Frame(x: 735, y: 33, width: 735, height: 857),
            ])
    }
}
