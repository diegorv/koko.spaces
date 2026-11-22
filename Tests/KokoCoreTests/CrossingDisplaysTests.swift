import CoreGraphics
import KokoCore
import Testing

/// A shown window moved to another display, by Accessibility, by hand or by
/// a drag, becomes a member of the workspace shown there with the same
/// member id and a free placement where it now is; it never leaves koko
/// (ADR-0010). On the owner's MacBook and AW2724HF, arrangements A and B.
struct CrossingDisplaysTests {
    struct OwnerDesk: Sendable, CustomTestStringConvertible {
        let name: String
        let displays: [Display]
        /// The same displays with the display other than the main one at another resolution.
        let resized: [Display]
        /// Terminal's frame on the MacBook and Notes' on the AW2724HF.
        let onTheMacBook: Frame
        let onTheExternal: Frame
        /// Where Terminal is seen once moved onto the AW2724HF, and Notes once moved onto the MacBook.
        let movedToTheExternal: Frame
        let movedToTheMacBook: Frame
        /// A Terminal window taller than the gap it is dragged across, its
        /// title bar, and a cursor on the AW2724HF from which the window,
        /// dropped, is still centred on the MacBook.
        let tallOnTheMacBook: Frame
        let tallTitleBar: CGPoint
        let tallCursor: CGPoint

        var testDescription: String { name }
    }

    static let arrangements = [
        OwnerDesk(
            name: "A", displays: Fixtures.arrangementA,
            resized: [
                Fixtures.arrangementA[0],
                Display(
                    id: Fixtures.externalID, frame: Frame(x: -242, y: -1440, width: 2560, height: 1440),
                    visibleFrame: Frame(x: -242, y: -1410, width: 2560, height: 1410), isMain: false),
            ],
            onTheMacBook: Frame(x: 40, y: 60, width: 800, height: 500),
            onTheExternal: Frame(x: -142, y: -950, width: 960, height: 630),
            movedToTheExternal: Frame(x: 300, y: -700, width: 800, height: 500),
            movedToTheMacBook: Frame(x: 200, y: 200, width: 960, height: 630),
            tallOnTheMacBook: Frame(x: 300, y: 100, width: 600, height: 800),
            tallTitleBar: CGPoint(x: 600, y: 110), tallCursor: CGPoint(x: 600, y: -10)),
        OwnerDesk(
            name: "B", displays: Fixtures.arrangementB,
            resized: [
                Fixtures.arrangementB[0],
                Display(
                    id: Fixtures.macBookID, frame: Frame(x: 242, y: 1080, width: 1728, height: 1117),
                    visibleFrame: Frame(x: 242, y: 1113, width: 1728, height: 1084), isMain: false),
            ],
            onTheMacBook: Frame(x: 400, y: 1200, width: 600, height: 400),
            onTheExternal: Frame(x: 40, y: 60, width: 800, height: 500),
            movedToTheExternal: Frame(x: 900, y: 300, width: 600, height: 400),
            movedToTheMacBook: Frame(x: 500, y: 1300, width: 800, height: 500),
            tallOnTheMacBook: Frame(x: 500, y: 1150, width: 600, height: 800),
            tallTitleBar: CGPoint(x: 800, y: 1160), tallCursor: CGPoint(x: 800, y: 1070)),
    ]

    private let macBook = Fixtures.macBookID
    private let external = Fixtures.externalID
    private let terminalBinding = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private let notesBinding = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)
    /// The laptop alone: a configuration other than the current one.
    private let laptopAlone = DisplayConfigurationID(displays: [Fixtures.macBookID])

    private func terminal(_ frame: Frame) -> ObservedApp {
        Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: [Fixtures.window(11, frame)])
    }

    private func notes(_ frame: Frame) -> ObservedApp {
        Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, frame)])
    }

    /// After a first launch: Terminal on the MacBook, a member of the
    /// workspace shown there, and Notes on the AW2724HF, a member of its.
    private func desk(_ arrangement: OwnerDesk, terminalAt frame: Frame? = nil) -> WorkspaceState {
        let state = Fixtures.launchedState(
            displays: arrangement.displays,
            apps: [terminal(frame ?? arrangement.onTheMacBook), notes(arrangement.onTheExternal)])
        expectInvariantsHold(state)
        return state
    }

    private func key(_ state: WorkspaceState, _ binding: LiveBinding) throws -> WindowKey {
        try #require(state.windows.values.first { $0.binding == binding }?.key)
    }

    private func owner(_ state: WorkspaceState, of key: WindowKey) -> WorkspaceID? {
        state.workspaces.first { $0.members.values.contains { $0.window == key } }?.id
    }

    private func member(_ state: WorkspaceState, of key: WindowKey) -> MemberID? {
        state.workspaces.lazy.compactMap { $0.members.values.first { $0.window == key }?.id }.first
    }

    private func placement(_ state: WorkspaceState, of key: WindowKey) -> Placement? {
        guard let workspace = state.workspaces.first(where: { $0.members.values.contains { $0.window == key } }),
            let member = workspace.members.values.first(where: { $0.window == key })
        else { return nil }
        return workspace.arrangements[state.currentConfiguration]?.placements[member.id]
    }

    private func memberships(_ state: WorkspaceState) -> [WindowKey: WorkspaceID] {
        var memberships: [WindowKey: WorkspaceID] = [:]
        for workspace in state.workspaces {
            for member in workspace.members.values { member.window.map { memberships[$0] = workspace.id } }
        }
        return memberships
    }

    private func index(_ state: WorkspaceState, of workspace: WorkspaceID?) throws -> Int {
        try #require(state.workspaces.firstIndex { $0.id == workspace })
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

    // MARK: By observation

    @Test(arguments: arrangements, [true, false])
    func `a settled observation of a shown window centred on the other display moves it to the workspace shown there`(
        arrangement: OwnerDesk, toTheExternal: Bool
    ) throws {
        var state = desk(arrangement)
        let binding = toTheExternal ? terminalBinding : notesBinding
        let moving = try key(state, binding)
        let (from, to) = toTheExternal ? (macBook, external) : (external, macBook)
        let moved = toTheExternal ? arrangement.movedToTheExternal : arrangement.movedToTheMacBook
        let source = try index(state, of: state.desk.shown[from])
        let target = try index(state, of: state.desk.shown[to])
        let memberID = try #require(member(state, of: moving))
        state.workspaces[source].arrangements[laptopAlone] = Arrangement(
            zoneLayouts: [:],
            placements: [memberID: .free(frame: Frame(x: 1, y: 1, width: 10, height: 10), display: macBook)])
        state.windows[moving]?.parkedTopLeft = CGPoint(x: 1, y: 1)
        expectInvariantsHold(state)

        let apps =
            toTheExternal
            ? [terminal(moved), notes(arrangement.onTheExternal)]
            : [terminal(arrangement.onTheMacBook), notes(moved)]
        let effects = state.handle(.observed(Fixtures.observation(displays: arrangement.displays, apps: apps)))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(owner(state, of: moving) == state.workspaces[target].id)
        #expect(state.workspaces[target].members[memberID]?.window == moving)
        #expect(placement(state, of: moving) == .free(frame: moved, display: to))
        #expect(state.windows[moving]?.display == to)
        #expect(state.windows[moving]?.visibility == .shown(frame: moved))
        #expect(state.windows[moving]?.parkedTopLeft == nil)
        #expect(state.workspaces[source].members[memberID] == nil)
        #expect(state.workspaces[source].arrangements.values.allSatisfy { $0.placements[memberID] == nil })
    }

    @Test(arguments: arrangements, ["a display change", "a pending re-assert", "koko moving it", "koko's drag"])
    func `the same sighting changes no membership while the displays are unsettled, koko moves it or its drag holds it`(
        arrangement: OwnerDesk, gate: String
    ) throws {
        var state = desk(arrangement)
        let moving = try key(state, terminalBinding)
        let before = memberships(state)
        var displays = arrangement.displays
        var isLeftMouseDown = false
        var beingMoved: Set<WindowKey> = []
        switch gate {
        case "a display change":
            displays = arrangement.resized
        case "a pending re-assert":
            var held = Fixtures.observation(
                displays: arrangement.resized,
                apps: [terminal(arrangement.onTheMacBook), notes(arrangement.onTheExternal)])
            held.isLeftMouseDown = true
            _ = state.handle(.observed(held))
            expectInvariantsHold(state)
            #expect(state.isDeskReassertPending)
            displays = arrangement.resized
            isLeftMouseDown = true
        case "koko moving it":
            beingMoved = [moving]
        default:
            let titleBar = CGPoint(x: arrangement.onTheMacBook.x + 100, y: arrangement.onTheMacBook.y + 10)
            _ = state.handle(
                .pointer(
                    .down(location: titleBar, window: Fixtures.listed(11, pid: 501, bounds: arrangement.onTheMacBook))))
            let start = arrangement.onTheMacBook
            _ = state.handle(
                .pointer(
                    .dragged(
                        location: CGPoint(x: titleBar.x + 50, y: titleBar.y + 50),
                        frame: Frame(x: start.x + 50, y: start.y + 50, width: start.width, height: start.height))))
            expectInvariantsHold(state)
            #expect(state.drag.grab?.window == moving)
            isLeftMouseDown = true
        }

        var observation = Fixtures.observation(
            displays: displays, apps: [terminal(arrangement.movedToTheExternal), notes(arrangement.onTheExternal)])
        observation.isLeftMouseDown = isLeftMouseDown
        observation.windowsBeingMoved = beingMoved
        _ = state.handle(.observed(observation))

        expectInvariantsHold(state)
        #expect(memberships(state) == before)
    }

    @Test(arguments: arrangements)
    func `a native-tab swap whose new window is seen on the AW2724HF moves it to the workspace shown there`(
        arrangement: OwnerDesk
    ) throws {
        var state = desk(arrangement)
        let moving = try key(state, terminalBinding)
        let memberID = try #require(member(state, of: moving))
        let target = state.desk.shown[external]
        let moved = arrangement.movedToTheExternal
        let swapped = Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: [Fixtures.window(12, moved)])

        _ = state.handle(
            .observed(
                Fixtures.observation(
                    displays: arrangement.displays, apps: [swapped, notes(arrangement.onTheExternal)])))

        expectInvariantsHold(state)
        #expect(state.windows[moving]?.binding.windowID == 12)
        #expect(owner(state, of: moving) == target)
        #expect(member(state, of: moving) == memberID)
        #expect(placement(state, of: moving) == .free(frame: moved, display: external))
        #expect(state.windows[moving]?.display == external)
    }

    @Test(arguments: arrangements)
    func `a member whose window is seen on the display showing its own workspace only takes that display`(
        arrangement: OwnerDesk
    ) throws {
        var state = desk(arrangement)
        let notesKey = try key(state, notesBinding)
        let memberID = try #require(member(state, of: notesKey))
        let workspace = try index(state, of: owner(state, of: notesKey))
        state.windows[notesKey]?.display = macBook
        state.workspaces[workspace].arrangements[state.currentConfiguration]?.placements[memberID] = .free(
            frame: arrangement.movedToTheMacBook, display: macBook)

        _ = state.handle(
            .observed(
                Fixtures.observation(
                    displays: arrangement.displays,
                    apps: [terminal(arrangement.onTheMacBook), notes(arrangement.onTheExternal)])))

        expectInvariantsHold(state)
        #expect(owner(state, of: notesKey) == state.workspaces[workspace].id)
        #expect(member(state, of: notesKey) == memberID)
        #expect(placement(state, of: notesKey) == .free(frame: arrangement.onTheExternal, display: external))
        #expect(state.windows[notesKey]?.display == external)
    }

    @Test(arguments: arrangements)
    func `a crossing of its workspace's most recently focused member leaves that workspace with none`(
        arrangement: OwnerDesk
    ) throws {
        var state = desk(arrangement)
        let moving = try key(state, terminalBinding)
        let memberID = try #require(member(state, of: moving))
        let source = try index(state, of: owner(state, of: moving))
        state.workspaces[source].lastFocused = memberID
        expectInvariantsHold(state)

        _ = state.handle(
            .observed(
                Fixtures.observation(
                    displays: arrangement.displays,
                    apps: [terminal(arrangement.movedToTheExternal), notes(arrangement.onTheExternal)])))

        expectInvariantsHold(state)
        #expect(owner(state, of: moving) == state.desk.shown[external])
        #expect(state.workspaces[source].lastFocused == nil)
    }

    // MARK: By a drag

    /// Grabs window `windowID` of `pid` at `frame` by `titleBar`, moves it
    /// until the cursor is at `cursor` and drops it there. Returns the
    /// drop's effects and the dropped frame.
    private func dragAndDrop(
        _ state: inout WorkspaceState, _ windowID: UInt32, pid: Int32, at frame: Frame, by titleBar: CGPoint,
        to cursor: CGPoint
    ) -> (effects: [Effect], frame: Frame) {
        _ = state.handle(
            .pointer(.down(location: titleBar, window: Fixtures.listed(windowID, pid: pid, bounds: frame))))
        expectInvariantsHold(state)
        let dropped = Frame(
            x: frame.x + cursor.x - titleBar.x, y: frame.y + cursor.y - titleBar.y, width: frame.width,
            height: frame.height)
        _ = state.handle(.pointer(.dragged(location: cursor, frame: dropped)))
        expectInvariantsHold(state)
        let effects = state.handle(.pointer(.up(location: cursor, frame: dropped)))
        expectInvariantsHold(state)
        return (effects, dropped)
    }

    @Test(arguments: arrangements, [true, false])
    func `a drop with the cursor and the window's centre on the other display moves it to the workspace shown there`(
        arrangement: OwnerDesk, toTheExternal: Bool
    ) throws {
        var state = desk(arrangement)
        let binding = toTheExternal ? terminalBinding : notesBinding
        let moving = try key(state, binding)
        let to = toTheExternal ? external : macBook
        let start = toTheExternal ? arrangement.onTheMacBook : arrangement.onTheExternal
        let moved = toTheExternal ? arrangement.movedToTheExternal : arrangement.movedToTheMacBook
        let titleBar = CGPoint(x: start.x + 100, y: start.y + 10)
        let cursor = CGPoint(x: moved.x + 100, y: moved.y + 10)
        let memberID = try #require(member(state, of: moving))
        let source = try index(state, of: owner(state, of: moving))
        let target = state.desk.shown[to]

        let drop = dragAndDrop(
            &state, binding.windowID, pid: binding.pid, at: start, by: titleBar, to: cursor)

        #expect(drop.frame == moved)
        #expect(drop.effects == [])
        #expect(owner(state, of: moving) == target)
        #expect(member(state, of: moving) == memberID)
        #expect(placement(state, of: moving) == .free(frame: moved, display: to))
        #expect(state.windows[moving]?.display == to)
        #expect(state.windows[moving]?.visibility == .shown(frame: moved))
        #expect(state.windows[moving]?.parkedTopLeft == nil)
        #expect(state.workspaces[source].arrangements.values.allSatisfy { $0.placements[memberID] == nil })
        #expect(state.drag == .idle)
    }

    @Test(arguments: arrangements)
    func `a tall window dropped with the cursor on the AW2724HF and its centre on the MacBook keeps its workspace`(
        arrangement: OwnerDesk
    ) throws {
        var state = desk(arrangement, terminalAt: arrangement.tallOnTheMacBook)
        let moving = try key(state, terminalBinding)
        let before = state

        let drop = dragAndDrop(
            &state, 11, pid: 501, at: arrangement.tallOnTheMacBook, by: arrangement.tallTitleBar,
            to: arrangement.tallCursor)

        #expect(drop.effects == [])
        #expect(state.workspaces == before.workspaces)
        #expect(state.windows == before.windows)

        _ = state.handle(
            .observed(
                Fixtures.observation(
                    displays: arrangement.displays, apps: [terminal(drop.frame), notes(arrangement.onTheExternal)])))

        expectInvariantsHold(state)
        #expect(memberships(state) == memberships(before))
        #expect(state.windows[moving]?.display == macBook)
        #expect(state.windows[moving]?.visibility == .shown(frame: drop.frame))
    }

    @Test(arguments: arrangements)
    func `a resize whose cursor ends on the AW2724HF changes no membership at the drop`(arrangement: OwnerDesk) throws {
        var state = desk(arrangement)
        let moving = try key(state, terminalBinding)
        let before = memberships(state)
        let start = arrangement.onTheMacBook
        let top = try #require(arrangement.displays.first { $0.id == macBook }).frame.y
        let cursor = CGPoint(x: start.x + start.width / 2, y: top - 10)
        let resized = Frame(x: start.x, y: cursor.y, width: start.width, height: start.height + start.y - cursor.y)

        _ = state.handle(
            .pointer(
                .down(
                    location: CGPoint(x: cursor.x, y: start.y),
                    window: Fixtures.listed(11, pid: 501, bounds: start))))
        _ = state.handle(.pointer(.dragged(location: cursor, frame: resized)))
        expectInvariantsHold(state)
        guard case .resizing = state.drag else {
            Issue.record("not a resize: \(state.drag)")
            return
        }
        _ = state.handle(.pointer(.up(location: cursor, frame: resized)))

        expectInvariantsHold(state)
        #expect(memberships(state) == before)
        #expect(state.windows[moving]?.display == macBook)
    }

    // MARK: During show all

    @Test(arguments: arrangements)
    func
        `during show all a member of a hidden workspace moved to the other display keeps its workspace and parks there after`(
            arrangement: OwnerDesk
        ) throws
    {
        var state = desk(arrangement)
        let main = try #require(state.mainDisplay).id
        let other = main == macBook ? external : macBook
        let moving = try key(state, main == macBook ? terminalBinding : notesBinding)
        let hidden = try #require(state.desk.shown[main])
        _ = state.handle(.newWorkspace)
        let empty = try #require(state.desk.shown[main])
        _ = state.handle(.showAll)
        expectInvariantsHold(state)
        let memberID = try #require(member(state, of: moving))
        let moved = other == external ? arrangement.movedToTheExternal : arrangement.movedToTheMacBook
        let apps =
            other == external
            ? [terminal(moved), notes(arrangement.onTheExternal)]
            : [terminal(arrangement.onTheMacBook), notes(moved)]

        let effects = state.handle(.observed(Fixtures.observation(displays: arrangement.displays, apps: apps)))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(owner(state, of: moving) == hidden)
        #expect(member(state, of: moving) == memberID)
        #expect(placement(state, of: moving) == .free(frame: moved, display: other))
        #expect(state.windows[moving]?.display == other)
        #expect(state.windows[moving]?.visibility == .shown(frame: moved))

        let ended = state.handle(.switchTo(empty))

        expectInvariantsHold(state)
        let app = other == external ? "com.apple.Terminal" : "com.apple.Notes"
        let binding = other == external ? terminalBinding : notesBinding
        let corner = try parkPoint(on: other, among: arrangement.displays, app: app, width: moved.width)
        #expect(ended.contains(.park(window: moving, binding: binding, position: corner)))
        #expect(state.windows[moving]?.visibility == .parked(lastShown: moved))
        #expect(state.windows[moving]?.display == other)
    }

    @Test(arguments: arrangements)
    func `during show all a member of a shown workspace moved to the other display moves to the workspace shown there`(
        arrangement: OwnerDesk
    ) throws {
        var state = desk(arrangement)
        let main = try #require(state.mainDisplay).id
        let other = main == macBook ? external : macBook
        // A member of the workspace the other display shows, moved onto the main display.
        let moving = try key(state, other == external ? notesBinding : terminalBinding)
        let moved = main == macBook ? arrangement.movedToTheMacBook : arrangement.movedToTheExternal
        _ = state.handle(.newWorkspace)
        let shownOnMain = try #require(state.desk.shown[main])
        _ = state.handle(.showAll)
        expectInvariantsHold(state)
        let memberID = try #require(member(state, of: moving))
        let apps =
            main == macBook
            ? [terminal(arrangement.onTheMacBook), notes(moved)]
            : [terminal(moved), notes(arrangement.onTheExternal)]

        _ = state.handle(.observed(Fixtures.observation(displays: arrangement.displays, apps: apps)))

        expectInvariantsHold(state)
        #expect(owner(state, of: moving) == shownOnMain)
        #expect(member(state, of: moving) == memberID)
        #expect(placement(state, of: moving) == .free(frame: moved, display: main))
        #expect(state.windows[moving]?.display == main)
    }

    // MARK: At a relaunch

    @Test(arguments: arrangements)
    func
        `a relaunch that finds the AW2724HF's member on the MacBook keeps its workspace and restores it on the AW2724HF`(
            arrangement: OwnerDesk
        ) throws
    {
        let state = desk(arrangement)
        let notesKey = try key(state, notesBinding)
        let saved = try RuntimeStateCodec.decode(RuntimeStateCodec.encode(state))
        let apps = [terminal(arrangement.onTheMacBook), notes(arrangement.movedToTheMacBook)]

        var relaunched = WorkspaceState()
        let effects = relaunched.handle(
            .launched(
                persisted: saved, observation: Fixtures.observation(displays: arrangement.displays, apps: apps),
                bootSession: Fixtures.bootSession))

        expectInvariantsHold(relaunched)
        #expect(effects == [.restore(window: notesKey, binding: notesBinding, frame: arrangement.onTheExternal)])
        #expect(memberships(relaunched) == memberships(state))
        #expect(relaunched.workspaces == state.workspaces)
        #expect(relaunched.windows[notesKey]?.display == external)
        #expect(relaunched.windows[notesKey]?.visibility == .shown(frame: arrangement.onTheExternal))
    }
}
