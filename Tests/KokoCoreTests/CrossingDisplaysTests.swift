import CoreGraphics
import KokoCore
import Testing

/// A shown window dragged to another display becomes a member of the
/// workspace shown there with the same member id and a free placement where
/// it now is; it never leaves koko (ADR-0010). One another app or macOS
/// moved there is put back where its placement says, with a HUD line
/// (crossings-and-rules owner decision 1). On the owner's MacBook and
/// AW2724HF, arrangements A and B.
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

    /// The displays as an observation reports them, with the names macOS gives them.
    private func named(_ displays: [Display]) -> [Display] {
        displays.map { display in
            var named = display
            named.name = display.id == Fixtures.macBookID ? "Built-in Retina Display" : "AW2724HF"
            return named
        }
    }

    /// The observation of the desk with Terminal at `terminalAt` and Notes
    /// at `notesAt`, the apps and displays named as macOS names them.
    private func observation(_ arrangement: OwnerDesk, terminalAt: Frame? = nil, notesAt: Frame? = nil)
        -> Observation
    {
        Fixtures.observation(
            displays: named(arrangement.displays),
            apps: [
                Fixtures.app(
                    pid: 501, bundleID: "com.apple.Terminal",
                    windows: [Fixtures.window(11, terminalAt ?? arrangement.onTheMacBook)], name: "Terminal"),
                Fixtures.app(
                    pid: 502, bundleID: "com.apple.Notes",
                    windows: [Fixtures.window(21, notesAt ?? arrangement.onTheExternal)], name: "Notes"),
            ])
    }

    /// Owner decision 1 of the crossings-and-rules spec (2026-11-25): only
    /// your own drag changes a window's workspace; a move by another app or
    /// macOS is undone.
    @Test(arguments: arrangements, [true, false])
    func `a free window another app moved onto the other display is put back on its own display, with a HUD line`(
        arrangement: OwnerDesk, toTheExternal: Bool
    ) throws {
        var state = desk(arrangement)
        let binding = toTheExternal ? terminalBinding : notesBinding
        let moving = try key(state, binding)
        let from = toTheExternal ? macBook : external
        let start = toTheExternal ? arrangement.onTheMacBook : arrangement.onTheExternal
        let moved = toTheExternal ? arrangement.movedToTheExternal : arrangement.movedToTheMacBook
        let source = try index(state, of: state.desk.shown[from])
        let memberID = try #require(member(state, of: moving))
        let elsewhere = Placement.free(frame: Frame(x: 1, y: 1, width: 10, height: 10), display: macBook)
        state.workspaces[source].arrangements[laptopAlone] = Arrangement(
            zoneLayout: nil, placements: [memberID: elsewhere])
        expectInvariantsHold(state)
        let before = memberships(state)

        let effects = state.handle(
            .observed(
                toTheExternal
                    ? observation(arrangement, terminalAt: moved) : observation(arrangement, notesAt: moved)))

        expectInvariantsHold(state)
        let line =
            toTheExternal ? "Terminal moved back to Built-in Retina Display" : "Notes moved back to AW2724HF"
        #expect(effects == [.restore(window: moving, binding: binding, frame: start), .announce(line)])
        #expect(memberships(state) == before)
        #expect(member(state, of: moving) == memberID)
        #expect(placement(state, of: moving) == .free(frame: start, display: from))
        #expect(state.workspaces[source].arrangements[laptopAlone]?.placements[memberID] == elsewhere)
        #expect(state.windows[moving]?.display == from)
        #expect(state.windows[moving]?.visibility == .shown(frame: start))
    }

    @Test(arguments: arrangements)
    func `a zoned window another app moved onto the AW2724HF is put back into its zone on the MacBook`(
        arrangement: OwnerDesk
    ) throws {
        var state = desk(arrangement)
        let moving = try key(state, terminalBinding)
        let memberID = try #require(member(state, of: moving))
        let source = try index(state, of: owner(state, of: moving))
        let start = arrangement.onTheMacBook
        let zone = try zone(state, on: macBook, at: CGPoint(x: start.x + start.width / 2, y: start.y + 10))
        state.workspaces[source].arrangements[state.currentConfiguration]?.placements[memberID] = .zone(
            id: zone.id, display: macBook)
        state.windows[moving]?.visibility = .shown(frame: zone.frame)
        expectInvariantsHold(state)
        let before = memberships(state)

        let effects = state.handle(.observed(observation(arrangement, terminalAt: arrangement.movedToTheExternal)))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .restore(window: moving, binding: terminalBinding, frame: zone.frame),
                .announce("Terminal moved back to Built-in Retina Display"),
            ])
        #expect(memberships(state) == before)
        #expect(placement(state, of: moving) == .zone(id: zone.id, display: macBook))
        #expect(state.windows[moving]?.display == macBook)
        #expect(state.windows[moving]?.visibility == .shown(frame: zone.frame))
    }

    /// The put-back's restore is in flight while macOS still reports the
    /// window where the other app left it: no second restore follows, and
    /// once it lands nothing more happens.
    @Test(arguments: arrangements)
    func `two observations in a row of a window another app moved onto the other display give one restore`(
        arrangement: OwnerDesk
    ) throws {
        var state = desk(arrangement)
        let moving = try key(state, terminalBinding)
        let before = memberships(state)
        let moved = arrangement.movedToTheExternal

        let first = state.handle(.observed(observation(arrangement, terminalAt: moved)))
        var inFlight = observation(arrangement, terminalAt: moved)
        inFlight.windowsBeingMoved = [moving]
        let second = state.handle(.observed(inFlight))
        let landed = state.handle(.observed(observation(arrangement)))

        expectInvariantsHold(state)
        let restores = (first + second + landed).filter { if case .restore = $0 { true } else { false } }
        #expect(restores == [.restore(window: moving, binding: terminalBinding, frame: arrangement.onTheMacBook)])
        #expect(second == [])
        #expect(landed == [])
        #expect(memberships(state) == before)
        #expect(placement(state, of: moving) == .free(frame: arrangement.onTheMacBook, display: macBook))
    }

    /// An app that refuses the put-back, or moves its window back as soon
    /// as it lands, answers koko's restore on the other display: that answer
    /// is final, so koko does not restore and announce on every scan.
    @Test(arguments: arrangements)
    func `a window still on the other display when it answers its put-back joins that display's workspace`(
        arrangement: OwnerDesk
    ) throws {
        var state = desk(arrangement)
        let moving = try key(state, terminalBinding)
        let moved = arrangement.movedToTheExternal

        let first = state.handle(.observed(observation(arrangement, terminalAt: moved)))
        var inFlight = observation(arrangement, terminalAt: moved)
        inFlight.windowsBeingMoved = [moving]
        _ = state.handle(.observed(inFlight))
        let answered = state.handle(.observed(observation(arrangement, terminalAt: moved)))
        let later = state.handle(.observed(observation(arrangement, terminalAt: moved)))

        expectInvariantsHold(state)
        #expect(first.contains(.announce("Terminal moved back to Built-in Retina Display")))
        #expect(!(answered + later).contains { if case .restore(moving, _, _) = $0 { true } else { false } })
        #expect(!(answered + later).contains { if case .announce = $0 { true } else { false } })
        #expect(owner(state, of: moving) == state.desk.shown[external])
        #expect(state.windows[moving]?.display == external)
        #expect(state.windows[moving]?.visibility == .shown(frame: moved))
    }

    /// macOS moves windows between displays when one goes away or comes
    /// back: that is a display change, which puts nothing back and changes
    /// no membership (ADR-0010).
    @Test
    func `on fixture A an unplug and a replug of the AW2724HF put no window back and change no membership`() throws {
        let arrangement = Self.arrangements[0]
        var state = desk(arrangement)
        let before = memberships(state)
        let macBookAlone = try #require(arrangement.displays.first { $0.id == macBook })
        let notesOnTheMacBook = Fixtures.observation(
            displays: [macBookAlone],
            apps: [terminal(arrangement.onTheMacBook), notes(arrangement.movedToTheMacBook)])

        let unplugged = state.handle(.observed(notesOnTheMacBook))
        let settled = state.handle(.observed(notesOnTheMacBook))
        let replugged = state.handle(
            .observed(
                Fixtures.observation(
                    displays: arrangement.displays,
                    apps: [terminal(arrangement.onTheMacBook), notes(arrangement.movedToTheMacBook)])))

        expectInvariantsHold(state)
        let lines = (unplugged + settled + replugged).compactMap { effect -> String? in
            if case .announce(let line) = effect { line } else { nil }
        }
        #expect(!lines.contains { $0.contains("moved back") })
        #expect(memberships(state) == before)
    }

    /// Issue 04 owner answer 2.3 (consistency review): a crossing never seats
    /// a window. Holds ⇧ so that the drop does not snap.
    @Test
    func `a seated app's window ⇧-dropped onto the other display stays free there, and no seat moves it`() throws {
        let arrangement = Self.arrangements[0]
        var state = desk(arrangement)
        let moving = try key(state, terminalBinding)
        let target = try index(state, of: state.desk.shown[external])
        let zone = try #require(
            state.workspaces[target].arrangements[state.currentConfiguration]?.zoneLayout?.zones.first?.id)
        state.workspaces[target].arrangements[state.currentConfiguration]?.seats = [
            zone: [BundleID(rawValue: "com.apple.Terminal")]
        ]
        expectInvariantsHold(state)
        let start = arrangement.onTheMacBook
        let moved = arrangement.movedToTheExternal
        let visible = try #require(arrangement.displays.first { $0.id == external }?.visibleFrame)
        #expect(visible.rect.contains(moved.rect))

        let drop = dragAndDrop(
            &state, 11, pid: 501, at: start, by: CGPoint(x: start.x + 100, y: start.y + 10),
            to: CGPoint(x: moved.x + 100, y: moved.y + 10), shift: true)
        let effects = state.handle(
            .observed(
                Fixtures.observation(
                    displays: arrangement.displays, apps: [terminal(drop.frame), notes(arrangement.onTheExternal)])))

        expectInvariantsHold(state)
        #expect(drop.frame == moved)
        #expect(drop.effects == [])
        #expect(effects == [])
        #expect(owner(state, of: moving) == state.workspaces[target].id)
        #expect(placement(state, of: moving) == .free(frame: moved, display: external))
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
    func `a native-tab swap whose new window is seen on the AW2724HF is put back on the MacBook`(
        arrangement: OwnerDesk
    ) throws {
        var state = desk(arrangement)
        let moving = try key(state, terminalBinding)
        let memberID = try #require(member(state, of: moving))
        let source = state.desk.shown[macBook]
        let moved = arrangement.movedToTheExternal
        let swapped = Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: [Fixtures.window(12, moved)])

        let effects = state.handle(
            .observed(
                Fixtures.observation(
                    displays: arrangement.displays, apps: [swapped, notes(arrangement.onTheExternal)])))

        expectInvariantsHold(state)
        let binding = LiveBinding(pid: 501, processStart: 5_010, windowID: 12)
        #expect(
            effects == [
                .restore(window: moving, binding: binding, frame: arrangement.onTheMacBook),
                .announce("com.apple.Terminal moved back to \(macBook.key)"),
            ])
        #expect(state.windows[moving]?.binding.windowID == 12)
        #expect(owner(state, of: moving) == source)
        #expect(member(state, of: moving) == memberID)
        #expect(placement(state, of: moving) == .free(frame: arrangement.onTheMacBook, display: macBook))
        #expect(state.windows[moving]?.display == macBook)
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
        let start = arrangement.onTheMacBook
        let moved = arrangement.movedToTheExternal

        _ = dragAndDrop(
            &state, 11, pid: 501, at: start, by: CGPoint(x: start.x + 100, y: start.y + 10),
            to: CGPoint(x: moved.x + 100, y: moved.y + 10), shift: true)

        expectInvariantsHold(state)
        #expect(owner(state, of: moving) == state.desk.shown[external])
        #expect(state.workspaces[source].lastFocused == nil)
    }

    // MARK: By a drag

    /// Grabs window `windowID` of `pid` at `frame` by `titleBar`, moves it
    /// until the cursor is at `cursor` and drops it there, with ⇧ held from
    /// the move on when `shift` is set. Returns the drop's effects and the
    /// dropped frame.
    private func dragAndDrop(
        _ state: inout WorkspaceState, _ windowID: UInt32, pid: Int32, at frame: Frame, by titleBar: CGPoint,
        to cursor: CGPoint, shift: Bool = false
    ) -> (effects: [Effect], frame: Frame) {
        _ = state.handle(
            .pointer(.down(location: titleBar, window: Fixtures.listed(windowID, pid: pid, bounds: frame))))
        expectInvariantsHold(state)
        let dropped = Frame(
            x: frame.x + cursor.x - titleBar.x, y: frame.y + cursor.y - titleBar.y, width: frame.width,
            height: frame.height)
        _ = state.handle(.pointer(.dragged(location: cursor, frame: dropped)))
        expectInvariantsHold(state)
        if shift {
            _ = state.handle(.pointer(.shiftChanged(isShiftDown: true)))
            expectInvariantsHold(state)
        }
        let effects = state.handle(.pointer(.up(location: cursor, frame: dropped)))
        expectInvariantsHold(state)
        return (effects, dropped)
    }

    /// Holds ⇧ since zones work on every display (MVP 03 Issue 13): without
    /// it, the drop snaps into the zone under the cursor (below).
    @Test(arguments: arrangements, [true, false])
    func `a ⇧ drop with the cursor and the window's centre on the other display moves it to the workspace shown there`(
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
            &state, binding.windowID, pid: binding.pid, at: start, by: titleBar, to: cursor, shift: true)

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

    /// Holds ⇧ since zones work on every display (MVP 03 Issue 13): without
    /// it, the drop snaps into the AW2724HF's zone under the cursor (below).
    @Test(arguments: arrangements)
    func `a tall window ⇧-dropped with the cursor on the AW2724HF and its centre on the MacBook keeps its workspace`(
        arrangement: OwnerDesk
    ) throws {
        var state = desk(arrangement, terminalAt: arrangement.tallOnTheMacBook)
        let moving = try key(state, terminalBinding)
        let before = state

        let drop = dragAndDrop(
            &state, 11, pid: 501, at: arrangement.tallOnTheMacBook, by: arrangement.tallTitleBar,
            to: arrangement.tallCursor, shift: true)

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

    /// The zone of the workspace shown on `display` that holds `point`, as
    /// its id and its frame in that display's visible frame.
    private func zone(_ state: WorkspaceState, on display: DisplayID, at point: CGPoint) throws
        -> (id: ZoneID, frame: Frame)
    {
        let shown = try #require(state.displays.first { $0.id == display })
        let layout = try #require(
            state.shownWorkspace(on: display)?.arrangements[state.currentConfiguration]?.zoneLayout)
        let frames = layout.zones.map {
            (id: $0.id, frame: Frame(ZoneGeometry.frame(for: $0.rect.fraction, in: shown.visibleFrame.rect)))
        }
        return try #require(frames.first { $0.frame.rect.contains(point) })
    }

    @Test(arguments: arrangements, [true, false])
    func `a drop without ⇧ on a zone of the other display moves it to the workspace shown there, in that zone`(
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
        let expected = try zone(state, on: to, at: cursor)
        let visible = try #require(arrangement.displays.first { $0.id == to }).visibleFrame.rect

        _ = state.handle(
            .pointer(
                .down(location: titleBar, window: Fixtures.listed(binding.windowID, pid: binding.pid, bounds: start))))
        _ = state.handle(.pointer(.dragged(location: cursor, frame: moved)))
        expectInvariantsHold(state)
        guard case .moving(_, let highlighted) = state.drag else {
            Issue.record("not moving: \(state.drag)")
            return
        }
        #expect(highlighted == expected.id)
        let effects = state.handle(.pointer(.up(location: cursor, frame: moved)))

        expectInvariantsHold(state)
        #expect(effects == [.restore(window: moving, binding: binding, frame: expected.frame)])
        #expect(visible.contains(expected.frame.rect))
        if arrangement.name == "A" && toTheExternal { #expect(expected.frame.y == -1_050) }
        #expect(owner(state, of: moving) == target)
        #expect(member(state, of: moving) == memberID)
        #expect(placement(state, of: moving) == .zone(id: expected.id, display: to))
        #expect(state.windows[moving]?.display == to)
        #expect(state.windows[moving]?.visibility == .shown(frame: expected.frame))
        #expect(state.workspaces[source].arrangements.values.allSatisfy { $0.placements[memberID] == nil })
    }

    @Test(arguments: arrangements, [true, false])
    func `a drop with the cursor on the other display's menu bar, under no zone, makes a free placement there`(
        arrangement: OwnerDesk, toTheExternal: Bool
    ) throws {
        var state = desk(arrangement)
        let binding = toTheExternal ? terminalBinding : notesBinding
        let moving = try key(state, binding)
        let to = toTheExternal ? external : macBook
        let start = toTheExternal ? arrangement.onTheMacBook : arrangement.onTheExternal
        let moved = toTheExternal ? arrangement.movedToTheExternal : arrangement.movedToTheMacBook
        let titleBar = CGPoint(x: start.x + 100, y: start.y + 10)
        let onTheMenuBar = CGPoint(
            x: moved.x + 100, y: try #require(arrangement.displays.first { $0.id == to }).frame.y + 10)
        let target = state.desk.shown[to]

        let drop = dragAndDrop(
            &state, binding.windowID, pid: binding.pid, at: start, by: titleBar, to: onTheMenuBar)

        #expect(drop.effects == [])
        #expect(owner(state, of: moving) == target)
        #expect(placement(state, of: moving) == .free(frame: drop.frame, display: to))
        #expect(state.windows[moving]?.display == to)
    }

    @Test(arguments: arrangements)
    func `a tall window dropped without ⇧ on a zone of the AW2724HF snaps there, whatever display holds its centre`(
        arrangement: OwnerDesk
    ) throws {
        var state = desk(arrangement, terminalAt: arrangement.tallOnTheMacBook)
        let moving = try key(state, terminalBinding)
        let target = state.desk.shown[external]
        let expected = try zone(state, on: external, at: arrangement.tallCursor)

        let drop = dragAndDrop(
            &state, 11, pid: 501, at: arrangement.tallOnTheMacBook, by: arrangement.tallTitleBar,
            to: arrangement.tallCursor)

        #expect(drop.effects == [.restore(window: moving, binding: terminalBinding, frame: expected.frame)])
        #expect(owner(state, of: moving) == target)
        #expect(placement(state, of: moving) == .zone(id: expected.id, display: external))
        #expect(state.windows[moving]?.display == external)
    }

    /// While invariant 4 is suspended (a desk re-assert pending on the
    /// button), a window can be shown on a display that shows another
    /// workspace than its own. The zone is from that workspace's layout, so
    /// the window joins it, as on another display.
    @Test(arguments: arrangements)
    func `a snap on the window's own display that shows another workspace moves it to that workspace, in that zone`(
        arrangement: OwnerDesk
    ) throws {
        var state = desk(arrangement)
        let moving = try key(state, terminalBinding)
        let start = arrangement.movedToTheExternal
        state.windows[moving]?.display = external
        state.windows[moving]?.visibility = .shown(frame: start)
        state.isDeskReassertPending = true
        expectInvariantsHold(state)
        let memberID = try #require(member(state, of: moving))
        let source = try index(state, of: owner(state, of: moving))
        let target = state.desk.shown[external]
        let titleBar = CGPoint(x: start.x + 100, y: start.y + 10)
        let cursor = CGPoint(x: titleBar.x + 20, y: titleBar.y + 20)
        let moved = Frame(x: start.x + 20, y: start.y + 20, width: start.width, height: start.height)
        let expected = try zone(state, on: external, at: cursor)

        _ = state.handle(
            .pointer(.down(location: titleBar, window: Fixtures.listed(11, pid: 501, bounds: start))))
        _ = state.handle(.pointer(.dragged(location: cursor, frame: moved)))
        let effects = state.handle(.pointer(.up(location: cursor, frame: moved)))

        expectInvariantsHold(state)
        #expect(effects == [.restore(window: moving, binding: terminalBinding, frame: expected.frame)])
        #expect(owner(state, of: moving) == target)
        #expect(member(state, of: moving) == memberID)
        #expect(placement(state, of: moving) == .zone(id: expected.id, display: external))
        #expect(state.workspaces[source].arrangements.values.allSatisfy { $0.placements[memberID] == nil })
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

    // MARK: The window with the keyboard

    /// The other window focused first, then the one at `last`, as clicks on
    /// each in turn: the workspace `last` moves to remembers the other one
    /// as its most recently focused member.
    private func focus(_ state: inout WorkspaceState, last: LiveBinding) {
        for binding in [terminalBinding, notesBinding] where binding != last {
            _ = state.handle(.activated(pid: binding.pid, focusedWindow: binding.windowID))
        }
        _ = state.handle(.activated(pid: last.pid, focusedWindow: last.windowID))
        expectInvariantsHold(state)
    }

    /// Once the focused window `moving` has crossed from `from` to `to`: it
    /// is the most recently focused member of the workspace shown on `to`
    /// and the head of the focus history, `to` is the focused display, and
    /// ⌃⌥⌘⇧ with the number of the workspace shown on `from` sends it back
    /// there, restored on `from`.
    private func expectTheKeyboardFollows(
        _ state: inout WorkspaceState, _ moving: WindowKey, of binding: LiveBinding, from: DisplayID,
        to: DisplayID, among displays: [Display]
    ) throws {
        let memberID = try #require(member(state, of: moving))
        let target = try index(state, of: state.desk.shown[to])
        #expect(owner(state, of: moving) == state.workspaces[target].id)
        #expect(state.workspaces[target].lastFocused == memberID)
        #expect(state.focusHistory.first == memberID)
        #expect(state.focusedWindow == moving)
        #expect(state.focusedDisplay == to)
        let back = try #require(state.workspaces[try index(state, of: state.desk.shown[from])].number)

        let effects = state.handle(.sendFrontWindow(toNumber: back))

        expectInvariantsHold(state)
        #expect(owner(state, of: moving) == state.desk.shown[from])
        #expect(member(state, of: moving) == memberID)
        #expect(state.windows[moving]?.display == from)
        guard case .shown(let placed)? = state.windows[moving]?.visibility else {
            Issue.record("not shown: \(String(describing: state.windows[moving]?.visibility))")
            return
        }
        let sentBackTo = try #require(displays.first { $0.id == from })
        #expect(sentBackTo.frame.rect.contains(placed.center))
        #expect(effects.first == .restore(window: moving, binding: binding, frame: placed))
    }

    /// The Issue 19 steps: a click on one window, then on the other, which
    /// is dragged by its title bar onto the other display. ⇧ makes the drop
    /// free.
    @Test(arguments: arrangements, [true, false])
    func
        `the focused window dragged onto the other display takes the keyboard there and is sent back by the old number`(
            arrangement: OwnerDesk, toTheExternal: Bool
        ) throws
    {
        try dragTheFocusedWindowAcross(arrangement, toTheExternal: toTheExternal, shift: true)
    }

    /// Without ⇧ the drop snaps into the other display's zone under the
    /// cursor, which crosses through the snap branch of the drop.
    @Test(arguments: arrangements, [true, false])
    func
        `the focused window snapped into the other display's zone takes the keyboard there and is sent back by the old number`(
            arrangement: OwnerDesk, toTheExternal: Bool
        ) throws
    {
        try dragTheFocusedWindowAcross(arrangement, toTheExternal: toTheExternal, shift: false)
    }

    private func dragTheFocusedWindowAcross(_ arrangement: OwnerDesk, toTheExternal: Bool, shift: Bool) throws {
        var state = desk(arrangement)
        let binding = toTheExternal ? terminalBinding : notesBinding
        let moving = try key(state, binding)
        let (from, to) = toTheExternal ? (macBook, external) : (external, macBook)
        let start = toTheExternal ? arrangement.onTheMacBook : arrangement.onTheExternal
        let moved = toTheExternal ? arrangement.movedToTheExternal : arrangement.movedToTheMacBook
        focus(&state, last: binding)

        let drop = dragAndDrop(
            &state, binding.windowID, pid: binding.pid, at: start, by: CGPoint(x: start.x + 100, y: start.y + 10),
            to: CGPoint(x: moved.x + 100, y: moved.y + 10), shift: shift)
        // Only a snap restores the window at the drop: this tells the two branches apart.
        #expect(drop.effects.isEmpty == shift)

        try expectTheKeyboardFollows(
            &state, moving, of: binding, from: from, to: to, among: arrangement.displays)
    }

    /// Another app moving the window by Accessibility: no pointer event,
    /// only the next observation, which puts the window back.
    @Test(arguments: arrangements, [true, false])
    func `the focused window another app moved onto the other display is put back and keeps the keyboard where it was`(
        arrangement: OwnerDesk, toTheExternal: Bool
    ) throws {
        var state = desk(arrangement)
        let binding = toTheExternal ? terminalBinding : notesBinding
        let moving = try key(state, binding)
        let from = toTheExternal ? macBook : external
        let apps =
            toTheExternal
            ? [terminal(arrangement.movedToTheExternal), notes(arrangement.onTheExternal)]
            : [terminal(arrangement.onTheMacBook), notes(arrangement.movedToTheMacBook)]
        focus(&state, last: binding)
        let memberID = try #require(member(state, of: moving))
        let source = try index(state, of: state.desk.shown[from])

        _ = state.handle(.observed(Fixtures.observation(displays: arrangement.displays, apps: apps)))

        expectInvariantsHold(state)
        #expect(owner(state, of: moving) == state.workspaces[source].id)
        #expect(state.workspaces[source].lastFocused == memberID)
        #expect(state.focusHistory.first == memberID)
        #expect(state.focusedWindow == moving)
        #expect(state.focusedDisplay == from)
    }

    /// The other window has the keyboard. By observation, a click on the
    /// bare desktop of the moving window's display makes that display the
    /// focused one first; a drag's own mouse-down does the same. Only the
    /// drag changes the window's workspace: the observation puts it back.
    @Test(arguments: arrangements, [(true, false), (false, false), (true, true), (false, true)])
    func
        `a window that crosses without the keyboard changes neither the most recently focused member nor the focused display`(
            arrangement: OwnerDesk, crossing: (toTheExternal: Bool, byDrag: Bool)
        ) throws
    {
        let (toTheExternal, byDrag) = crossing
        var state = desk(arrangement)
        let (binding, other) = toTheExternal ? (terminalBinding, notesBinding) : (notesBinding, terminalBinding)
        let moving = try key(state, binding)
        let focused = try key(state, other)
        let focusedMember = try #require(member(state, of: focused))
        let (from, to) = toTheExternal ? (macBook, external) : (external, macBook)
        let start = toTheExternal ? arrangement.onTheMacBook : arrangement.onTheExternal
        let moved = toTheExternal ? arrangement.movedToTheExternal : arrangement.movedToTheMacBook
        focus(&state, last: other)

        if byDrag {
            _ = dragAndDrop(
                &state, binding.windowID, pid: binding.pid, at: start,
                by: CGPoint(x: start.x + 100, y: start.y + 10), to: CGPoint(x: moved.x + 100, y: moved.y + 10),
                shift: true)
        } else {
            let display = try #require(arrangement.displays.first { $0.id == from }).frame
            let desktop = CGPoint(x: display.x + display.width - 5, y: display.y + display.height - 5)
            _ = state.handle(.pointer(.down(location: desktop, window: nil)))
            _ = state.handle(.pointer(.up(location: desktop, frame: start)))
            let apps =
                toTheExternal
                ? [terminal(moved), notes(arrangement.onTheExternal)]
                : [terminal(arrangement.onTheMacBook), notes(moved)]
            _ = state.handle(.observed(Fixtures.observation(displays: arrangement.displays, apps: apps)))
        }

        expectInvariantsHold(state)
        let target = try index(state, of: state.desk.shown[to])
        #expect(owner(state, of: moving) == state.desk.shown[byDrag ? to : from])
        #expect(state.workspaces[target].lastFocused == focusedMember)
        #expect(state.focusHistory.first == focusedMember)
        #expect(state.focusedWindow == focused)
        #expect(state.focusedDisplay == from)
    }

    /// What an observation reports as the frontmost app's focused window.
    enum Frontmost: CaseIterable, CustomTestStringConvertible {
        /// Notes' window, tracked and shown on the AW2724HF.
        case notes
        /// A window koko does not track.
        case untracked
        /// Notes' window, in an observation of a display change.
        case notesAfterADisplayChange

        var testDescription: String {
            switch self {
            case .notes: "Notes"
            case .untracked: "an untracked window"
            case .notesAfterADisplayChange: "Notes after a display change"
            }
        }
    }

    /// Terminal, on the MacBook, has the keyboard as the last activation left
    /// it; then an observation reports another frontmost window with no
    /// activation for it, as after a launch on the real Mac (MVP 03 Issue
    /// 21). A shown window koko tracks takes the keyboard there; an untracked
    /// one, or one seen in a display change's observation, changes nothing.
    @Test(arguments: arrangements, Frontmost.allCases)
    func `the frontmost window an observation reports takes the keyboard when no activation named it`(
        arrangement: OwnerDesk, frontmost: Frontmost
    ) throws {
        var state = desk(arrangement)
        focus(&state, last: terminalBinding)
        let before = state
        var observation = Fixtures.observation(
            displays: frontmost == .notesAfterADisplayChange ? arrangement.resized : arrangement.displays,
            apps: [terminal(arrangement.onTheMacBook), notes(arrangement.onTheExternal)])
        (observation.frontmostPID, observation.frontmostWindow) =
            frontmost == .untracked ? (503, 31) : (notesBinding.pid, notesBinding.windowID)

        _ = state.handle(.observed(observation))

        expectInvariantsHold(state)
        switch frontmost {
        case .notes:
            let notesKey = try key(state, notesBinding)
            let notesMember = try #require(member(state, of: notesKey))
            #expect(state.focusedWindow == notesKey)
            #expect(state.focusedDisplay == external)
            #expect(state.focusHistory.first == notesMember)
            #expect(state.workspaces[try index(state, of: state.desk.shown[external])].lastFocused == notesMember)
        case .untracked, .notesAfterADisplayChange:
            #expect(state.focusedWindow == before.focusedWindow)
            #expect(state.focusedDisplay == before.focusedDisplay)
            #expect(state.focusHistory == before.focusHistory)
        }
    }

    /// Terminal, alone in the MacBook's workspace and with the keyboard, is
    /// sent to the AW2724HF's workspace, which activates koko. An
    /// observation that lands before koko's activation still reports
    /// Terminal in front, now on the AW2724HF: since it already is the
    /// focused window, the keyboard stays on the display sent from (owner
    /// answer 5), and koko's activation leaves it there.
    @Test(arguments: arrangements)
    func `an observation that still reports the window just sent in front keeps the keyboard on the display sent from`(
        arrangement: OwnerDesk
    ) throws {
        var state = desk(arrangement)
        let terminalKey = try key(state, terminalBinding)
        focus(&state, last: terminalBinding)
        let number = try #require(state.workspaces[try index(state, of: state.desk.shown[external])].number)
        #expect(state.handle(.sendFrontWindow(toNumber: number)).last == .activateKoko)
        guard case .shown(let sentTo)? = state.windows[terminalKey]?.visibility else {
            Issue.record("not shown: \(String(describing: state.windows[terminalKey]?.visibility))")
            return
        }
        var observation = Fixtures.observation(
            displays: arrangement.displays, apps: [terminal(sentTo), notes(arrangement.onTheExternal)])
        (observation.frontmostPID, observation.frontmostWindow) = (terminalBinding.pid, terminalBinding.windowID)

        _ = state.handle(.observed(observation))
        expectInvariantsHold(state)
        #expect(state.focusedDisplay == macBook)
        _ = state.handle(.activated(pid: Fixtures.kokoPID, focusedWindow: nil))

        expectInvariantsHold(state)
        #expect(state.focusedDisplay == macBook)
    }

    /// Notes has the keyboard on the AW2724HF; Terminal is dropped onto the
    /// AW2724HF without it, so the drop's crossing hands it nothing. The
    /// observation after the drop reports Terminal in front, as macOS does
    /// once the drag's click has raised it: Terminal then takes the
    /// keyboard on its new display (MVP 03 Issue 21, run 2).
    @Test(arguments: arrangements)
    func `a window dropped onto the other display without the keyboard takes it from the observation that follows`(
        arrangement: OwnerDesk
    ) throws {
        var state = desk(arrangement)
        let terminalKey = try key(state, terminalBinding)
        let notesKey = try key(state, notesBinding)
        focus(&state, last: notesBinding)
        let start = arrangement.onTheMacBook
        let moved = arrangement.movedToTheExternal
        let drop = dragAndDrop(
            &state, terminalBinding.windowID, pid: terminalBinding.pid, at: start,
            by: CGPoint(x: start.x + 100, y: start.y + 10), to: CGPoint(x: moved.x + 100, y: moved.y + 10),
            shift: true)
        #expect(owner(state, of: terminalKey) == state.desk.shown[external])
        #expect(state.focusedWindow == notesKey)
        var observation = Fixtures.observation(
            displays: arrangement.displays, apps: [terminal(drop.frame), notes(arrangement.onTheExternal)])
        (observation.frontmostPID, observation.frontmostWindow) = (terminalBinding.pid, terminalBinding.windowID)

        _ = state.handle(.observed(observation))

        expectInvariantsHold(state)
        try expectTheKeyboardFollows(
            &state, terminalKey, of: terminalBinding, from: macBook, to: external, among: arrangement.displays)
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
        _ = state.handle(.setBuildMode(false))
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
    func `during show all a member of a shown workspace another app moved to the other display is put back`(
        arrangement: OwnerDesk
    ) throws {
        var state = desk(arrangement)
        let main = try #require(state.mainDisplay).id
        let other = main == macBook ? external : macBook
        // A member of the workspace the other display shows, moved onto the main display.
        let binding = other == external ? notesBinding : terminalBinding
        let moving = try key(state, binding)
        let start = other == external ? arrangement.onTheExternal : arrangement.onTheMacBook
        let moved = main == macBook ? arrangement.movedToTheMacBook : arrangement.movedToTheExternal
        _ = state.handle(.newWorkspace)
        _ = state.handle(.setBuildMode(false))
        _ = state.handle(.showAll)
        expectInvariantsHold(state)
        let memberID = try #require(member(state, of: moving))
        let before = memberships(state)
        let apps =
            main == macBook
            ? [terminal(arrangement.onTheMacBook), notes(moved)]
            : [terminal(moved), notes(arrangement.onTheExternal)]

        let effects = state.handle(.observed(Fixtures.observation(displays: arrangement.displays, apps: apps)))

        expectInvariantsHold(state)
        #expect(effects.first == .restore(window: moving, binding: binding, frame: start))
        #expect(memberships(state) == before)
        #expect(member(state, of: moving) == memberID)
        #expect(placement(state, of: moving) == .free(frame: start, display: other))
        #expect(state.windows[moving]?.display == other)
    }

    // MARK: The other placements

    /// Owner decision 2 of the crossings-and-rules spec (2026-11-25): a
    /// crossing changes only the active placement; the workspace left keeps
    /// the window's placements in its other variants and configurations.
    /// Core-tested on fixture A only, not checked on two monitors.
    private var fixtureA: OwnerDesk { Self.arrangements[0] }

    private func titleBar(of frame: Frame) -> CGPoint { CGPoint(x: frame.x + 100, y: frame.y + 10) }

    /// Adds a second variant, "halves", to the workspace at `index`, placing
    /// `member` in its right half on the MacBook, and returns that zone.
    private func addHalves(to state: inout WorkspaceState, workspace index: Int, placing member: MemberID) -> Zone {
        let halves = ZoneLayout(
            rects: [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)], accordions: [], ids: &state.nextIDs)
        let right = halves.zones[1]
        state.workspaces[index].variants.append(
            Variant(
                name: "halves",
                arrangements: [
                    state.currentConfiguration: Arrangement(
                        zoneLayout: halves, placements: [member: .zone(id: right.id, display: macBook)])
                ]))
        expectInvariantsHold(state)
        return right
    }

    /// Terminal ⇧-dropped from the MacBook onto the AW2724HF; returns the dropped frame.
    private func dragTerminalToTheExternal(_ state: inout WorkspaceState) -> Frame {
        let start = fixtureA.onTheMacBook
        return dragAndDrop(
            &state, 11, pid: 501, at: start, by: titleBar(of: start), to: titleBar(of: fixtureA.movedToTheExternal),
            shift: true
        ).frame
    }

    /// Whether any arrangement of the workspace at `index`, in any variant
    /// and configuration, places or remembers `member`.
    private func knows(_ state: WorkspaceState, workspace index: Int, _ member: MemberID) -> Bool {
        state.workspaces[index].variants.contains { variant in
            variant.arrangements.values.contains { $0.placements[member] != nil || $0.remembered[member] != nil }
        }
    }

    @Test(arguments: ["a drag", "a send"])
    func `a window dragged to the AW2724HF and brought back by drag or send goes to its zone in the other variant`(
        back: String
    ) throws {
        var state = desk(fixtureA)
        let moving = try key(state, terminalBinding)
        let memberID = try #require(member(state, of: moving))
        let home = try index(state, of: owner(state, of: moving))
        let right = addHalves(to: &state, workspace: home, placing: memberID)

        let away = dragTerminalToTheExternal(&state)
        #expect(owner(state, of: moving) == state.desk.shown[external])
        #expect(
            state.workspaces[home].variants[1].arrangements[state.currentConfiguration]?.placements[memberID] == nil)
        #expect(state.workspaces[home].arrangements[state.currentConfiguration]?.remembered[memberID] == nil)
        if back == "a drag" {
            _ = dragAndDrop(
                &state, 11, pid: 501, at: away, by: titleBar(of: away), to: titleBar(of: fixtureA.onTheMacBook),
                shift: true)
        } else {
            _ = state.handle(.activated(pid: 501, focusedWindow: 11))
            _ = state.handle(.sendFrontWindow(toNumber: try #require(state.workspaces[home].number)))
            expectInvariantsHold(state)
        }
        #expect(owner(state, of: moving) == state.workspaces[home].id)

        let effects = state.handle(.applyVariant(1, to: state.workspaces[home].id))

        expectInvariantsHold(state)
        let shown = try #require(fixtureA.displays.first { $0.id == macBook })
        let zoneFrame = Frame(ZoneGeometry.frame(for: right.rect.fraction, in: shown.visibleFrame.rect))
        #expect(placement(state, of: moving) == .zone(id: right.id, display: macBook))
        #expect(effects == [.restore(window: moving, binding: terminalBinding, frame: zoneFrame)])
        #expect(
            state.workspaces.allSatisfy { workspace in
                workspace.variants.allSatisfy { $0.arrangements.values.allSatisfy { $0.remembered.isEmpty } }
            })
    }

    @Test
    func `a window dragged away and back keeps its zone for the MacBook alone, used once the AW2724HF is unplugged`()
        throws
    {
        var state = desk(fixtureA)
        let moving = try key(state, terminalBinding)
        let memberID = try #require(member(state, of: moving))
        let home = try index(state, of: owner(state, of: moving))
        var alone = try #require(state.workspaces[home].arrangements[state.currentConfiguration])
        let right = try #require(alone.zoneLayout?.zones.last)
        alone.placements = [memberID: .zone(id: right.id, display: macBook)]
        state.workspaces[home].arrangements[laptopAlone] = alone
        expectInvariantsHold(state)

        let away = dragTerminalToTheExternal(&state)
        let back = dragAndDrop(
            &state, 11, pid: 501, at: away, by: titleBar(of: away), to: titleBar(of: fixtureA.onTheMacBook),
            shift: true
        ).frame
        #expect(owner(state, of: moving) == state.workspaces[home].id)
        #expect(
            state.workspaces[home].arrangements[laptopAlone]?.placements[memberID]
                == .zone(id: right.id, display: macBook))

        let shown = try #require(fixtureA.displays.first { $0.id == macBook })
        _ = state.handle(
            .observed(Fixtures.observation(displays: [shown], apps: [terminal(back), notes(fixtureA.onTheExternal)])))

        expectInvariantsHold(state)
        #expect(state.currentConfiguration == laptopAlone)
        #expect(placement(state, of: moving) == .zone(id: right.id, display: macBook))
    }

    @Test
    func
        `a window dragged away and then closed is forgotten by the workspace it left and remembered by its own through its provisional place`()
        throws
    {
        var state = desk(fixtureA)
        let moving = try key(state, terminalBinding)
        let memberID = try #require(member(state, of: moving))
        let home = try index(state, of: owner(state, of: moving))
        addHalves(to: &state, workspace: home, placing: memberID)
        _ = dragTerminalToTheExternal(&state)
        #expect(knows(state, workspace: home, memberID))

        let closed = Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: [])
        _ = state.handle(
            .observed(
                Fixtures.observation(displays: fixtureA.displays, apps: [closed, notes(fixtureA.onTheExternal)])))

        expectInvariantsHold(state)
        #expect(state.windows[moving] == nil)
        #expect(!knows(state, workspace: home, memberID))
        let crossedInto = try #require(state.waitingPlaces.first { $0.member == memberID })
        #expect(crossedInto.isProvisional)
        #expect(crossedInto.workspace != state.workspaces[home].id)
        let owner = try index(state, of: crossedInto.workspace)
        #expect(knows(state, workspace: owner, memberID))
        #expect(state.workspaces.indices.allSatisfy { $0 == owner || !knows(state, workspace: $0, memberID) })
    }

    /// What a workspace remembers follows a display change as its placements
    /// do: here the AW2724HF moves to the MacBook's right while Notes is away.
    @Test func `a free place remembered while the AW2724HF moves follows it, and Notes sent back goes there`() throws {
        var state = desk(fixtureA)
        let moving = try key(state, notesBinding)
        let memberID = try #require(member(state, of: moving))
        let home = try index(state, of: owner(state, of: moving))
        let start = fixtureA.onTheExternal
        state.workspaces[home].variants.append(
            Variant(
                name: "free",
                arrangements: [
                    state.currentConfiguration: Arrangement(
                        zoneLayout: nil, placements: [memberID: .free(frame: start, display: external)])
                ]))
        expectInvariantsHold(state)
        let away = dragAndDrop(
            &state, 21, pid: 502, at: start, by: titleBar(of: start), to: titleBar(of: fixtureA.movedToTheMacBook),
            shift: true
        ).frame
        let right = Display(
            id: external, frame: Frame(x: 1470, y: 0, width: 1920, height: 1080),
            visibleFrame: Frame(x: 1470, y: 30, width: 1920, height: 1050), isMain: false)
        _ = state.handle(
            .observed(
                Fixtures.observation(
                    displays: [fixtureA.displays[0], right], apps: [terminal(fixtureA.onTheMacBook), notes(away)])))
        expectInvariantsHold(state)

        _ = state.handle(.activated(pid: 502, focusedWindow: 21))
        _ = state.handle(.sendFrontWindow(toNumber: try #require(state.workspaces[home].number)))
        expectInvariantsHold(state)
        #expect(owner(state, of: moving) == state.workspaces[home].id)
        _ = state.handle(.applyVariant(1, to: state.workspaces[home].id))

        expectInvariantsHold(state)
        let followed = Frame(x: start.x + 1_712, y: start.y + 1_080, width: start.width, height: start.height)
        #expect(placement(state, of: moving) == .free(frame: followed, display: external))
    }

    @Test func `a window sent to the AW2724HF's workspace is forgotten by every variant of the workspace it left`()
        throws
    {
        var state = desk(fixtureA)
        let moving = try key(state, terminalBinding)
        let memberID = try #require(member(state, of: moving))
        let home = try index(state, of: owner(state, of: moving))
        addHalves(to: &state, workspace: home, placing: memberID)
        let there = try index(state, of: state.desk.shown[external])

        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        _ = state.handle(.sendFrontWindow(toNumber: try #require(state.workspaces[there].number)))

        expectInvariantsHold(state)
        #expect(owner(state, of: moving) == state.workspaces[there].id)
        #expect(!knows(state, workspace: home, memberID))
    }

    /// Whether no arrangement remembers anything and every zone placement
    /// names a zone of its arrangement's layout.
    private func nothingRememberedNorDangling(_ state: WorkspaceState) -> Bool {
        state.workspaces.allSatisfy { workspace in
            workspace.variants.allSatisfy { variant in
                variant.arrangements.values.allSatisfy { arrangement in
                    arrangement.remembered.isEmpty
                        && arrangement.placements.values.allSatisfy { placement in
                            guard case .zone(let id, _) = placement else { return true }
                            return arrangement.zoneLayout?.zones.contains { $0.id == id } == true
                        }
                }
            }
        }
    }

    /// Terminal back in `home`, which then goes to its "halves" variant:
    /// Terminal is placed in `right`.
    private func expectTerminalInTheRightHalf(
        _ state: inout WorkspaceState, home: WorkspaceID, _ moving: WindowKey, right: Zone
    ) throws {
        #expect(owner(state, of: moving) == home)
        _ = state.handle(.applyVariant(1, to: home))
        expectInvariantsHold(state)
        #expect(placement(state, of: moving) == .zone(id: right.id, display: macBook))
        #expect(nothingRememberedNorDangling(state))
    }

    /// The zone edit is read back at a relaunch (`adoptVariantDefinitions`),
    /// while Terminal is a member of the AW2724HF's workspace.
    @Test(arguments: [true, false])
    func `a zone place remembered across a settings.json zone edit follows the overlap rule, or goes with the zones`(
        keepsZones: Bool
    ) throws {
        var state = desk(fixtureA)
        let moving = try key(state, terminalBinding)
        let memberID = try #require(member(state, of: moving))
        let home = try index(state, of: owner(state, of: moving))
        addHalves(to: &state, workspace: home, placing: memberID)
        let away = dragTerminalToTheExternal(&state)
        var definitions = state.variantDefinitions
        let number = try #require(state.workspaces[home].number)
        definitions[number]?[1].zones = keepsZones ? [ZoneRect(0, 0, 0.4, 1), ZoneRect(0.4, 0, 0.6, 1)] : []
        let saved = try RuntimeStateCodec.decode(RuntimeStateCodec.encode(state))

        var relaunched = WorkspaceState()
        _ = relaunched.handle(
            .launched(
                persisted: saved,
                observation: Fixtures.observation(
                    displays: fixtureA.displays, apps: [terminal(away), notes(fixtureA.onTheExternal)]),
                bootSession: Fixtures.bootSession, variants: definitions))
        expectInvariantsHold(relaunched)
        #expect(owner(relaunched, of: moving) == relaunched.desk.shown[external])
        _ = dragAndDrop(
            &relaunched, 11, pid: 501, at: away, by: titleBar(of: away), to: titleBar(of: fixtureA.onTheMacBook),
            shift: true)
        let homeID = relaunched.workspaces[home].id

        if keepsZones {
            let edited = try #require(
                relaunched.workspaces[home].variants[1].arrangements[relaunched.currentConfiguration]?.zoneLayout)
            try expectTerminalInTheRightHalf(&relaunched, home: homeID, moving, right: edited.zones[1])
        } else {
            #expect(owner(relaunched, of: moving) == homeID)
            _ = relaunched.handle(.applyVariant(1, to: homeID))
            expectInvariantsHold(relaunched)
            let placed = try #require(placement(relaunched, of: moving))
            guard case .free = placed else {
                Issue.record("expected a free placement, got \(placed)")
                return
            }
            #expect(nothingRememberedNorDangling(relaunched))
        }
    }

    @Test
    func
        `a window dragged away comes back by a delete of the workspace it joined and goes to its zone in the other variant`()
        throws
    {
        var state = desk(fixtureA)
        let moving = try key(state, terminalBinding)
        let memberID = try #require(member(state, of: moving))
        let home = try index(state, of: owner(state, of: moving))
        let homeID = state.workspaces[home].id
        let right = addHalves(to: &state, workspace: home, placing: memberID)
        _ = dragTerminalToTheExternal(&state)
        let joined = try #require(state.desk.shown[external])
        _ = state.handle(.focusDisplay(external))
        _ = state.handle(.newWorkspace)
        let created = try #require(state.desk.shown[external])
        for step: Event in [.rename(created, to: "Mail"), .setBuildMode(false)] {
            _ = state.handle(step)
            expectInvariantsHold(state)
        }
        #expect(state.deleteDestination(of: joined, on: macBook) == homeID)

        _ = state.handle(.delete(joined, display: macBook))

        expectInvariantsHold(state)
        try expectTerminalInTheRightHalf(&state, home: homeID, moving, right: right)
    }

    @Test
    func
        `a window dragged away and into a new workspace comes back by Cancel and goes to its zone in the other variant`()
        throws
    {
        var state = desk(fixtureA)
        let moving = try key(state, terminalBinding)
        let memberID = try #require(member(state, of: moving))
        let home = try index(state, of: owner(state, of: moving))
        let homeID = state.workspaces[home].id
        let right = addHalves(to: &state, workspace: home, placing: memberID)
        let away = dragTerminalToTheExternal(&state)
        _ = state.handle(.focusDisplay(macBook))
        _ = state.handle(.newWorkspace)
        let created = try #require(state.desk.shown[macBook])
        expectInvariantsHold(state)
        _ = dragAndDrop(
            &state, 11, pid: 501, at: away, by: titleBar(of: away), to: titleBar(of: fixtureA.onTheMacBook),
            shift: true)
        #expect(owner(state, of: moving) == created)

        _ = state.handle(.cancelNewWorkspace)

        expectInvariantsHold(state)
        try expectTerminalInTheRightHalf(&state, home: homeID, moving, right: right)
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
