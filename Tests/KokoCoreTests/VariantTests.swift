import CoreGraphics
import KokoCore
import Testing

/// A workspace's named variants: ⌃⌥⌘L (`cycleVariant`), the build-mode
/// panel's row (`chooseVariant`, `addVariant`, `renameVariant`,
/// `deleteVariant`) and the memory each variant keeps.
struct VariantTests {
    private static let kokoBrainFrame = Frame(x: 60, y: 80, width: 600, height: 500)
    private static let claudeFrame = Frame(x: 700, y: 120, width: 600, height: 500)
    private let kokoBrain = LiveBinding(pid: 601, processStart: 6_010, windowID: 31)
    private let claude = LiveBinding(pid: 602, processStart: 6_020, windowID: 41)
    private let notes = LiveBinding(pid: 603, processStart: 6_030, windowID: 51)
    private var macBook: Display { TwoDisplayDesk.macBook }
    private var external: Display { TwoDisplayDesk.external }
    /// The workspace the MacBook shows after the first launch on arrangement A.
    private static let onMacBook = WorkspaceID(rawValue: 1)

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }
    private func member(_ rawValue: Int) -> MemberID { MemberID(rawValue: rawValue) }

    private func names(_ effect: Effect, _ window: WindowKey) -> Bool {
        switch effect {
        case .restore(let key, _, _), .park(let key, _, _), .focus(let key, _): key == window
        default: false
        }
    }

    private func template(_ name: String) throws -> Template {
        try #require(BuiltInTemplates.all.first { $0.name == name })
    }

    /// The fraction `x`, `y`, `w`, `h` of `display`'s visible frame.
    private func frame(_ x: Double, _ w: Double, on display: Display) -> Frame {
        Frame(ZoneGeometry.frame(for: FractionRect(x, 0, w, 1), in: display.visibleFrame.rect))
    }

    /// The apps of the desk: KokoBrain (window 31, key and member 1) and
    /// Claude (window 41, key and member 2) on the MacBook, Notes (window 51,
    /// key and member 3) on the AW2724HF, and `terminal` windows of pid 501.
    private static func apps(terminal: [WindowCandidate] = []) -> [ObservedApp] {
        [
            Fixtures.app(
                pid: 601, bundleID: "dev.diegorv.KokoBrain", windows: [Fixtures.window(31, kokoBrainFrame)]),
            Fixtures.app(
                pid: 602, bundleID: "com.anthropic.claudefordesktop", windows: [Fixtures.window(41, claudeFrame)]),
            Fixtures.app(
                pid: 603, bundleID: "com.apple.Notes",
                windows: [Fixtures.window(51, Frame(x: -142, y: -950, width: 960, height: 630))]),
        ] + (terminal.isEmpty ? [] : [Fixtures.app(pid: 501, windows: terminal)])
    }

    /// The 2026-11-22 desk on arrangement A: the MacBook's workspace,
    /// numbered 3 like the owner's, with KokoBrain in the left half and
    /// Claude in the right half of "Variant 1" (Halves), put and seated
    /// there with `koko zone --seat`; Notes alone, free, in Workspace 2 on
    /// the AW2724HF. Claude has the focus.
    private func desk() -> WorkspaceState {
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA, apps: Self.apps())
        state.workspaces[0].number = 3
        state.workspaces[0].name = "Workspace 3"
        _ = state.handle(.activated(pid: 601, focusedWindow: 31))
        _ = state.handle(.putFrontWindowInZone(1, seats: true))
        _ = state.handle(.activated(pid: 602, focusedWindow: 41))
        _ = state.handle(.putFrontWindowInZone(2, seats: true))
        expectInvariantsHold(state)
        return state
    }

    /// Runs `events` in order, checking the invariants after each, and
    /// returns the last one's effects.
    @discardableResult
    private func run(_ state: inout WorkspaceState, _ events: [Event]) -> [Effect] {
        var effects: [Effect] = []
        for event in events {
            effects = state.handle(event)
            expectInvariantsHold(state)
        }
        return effects
    }

    /// `desk()` with a second variant, "stacked", added in build mode on the
    /// MacBook and given Full, then build mode left: "stacked" is active.
    private func deskWithStacked() throws -> WorkspaceState {
        var state = desk()
        run(
            &state,
            [
                .setBuildMode(true), .addVariant(named: "stacked", on: macBook.id),
                .chooseTemplate(try template("Full"), on: macBook.id), .setBuildMode(false),
            ])
        return state
    }

    private func workspace(_ state: WorkspaceState, on display: Display? = nil) throws -> Workspace {
        try #require(state.shownWorkspace(on: (display ?? macBook).id))
    }

    private func placement(_ state: WorkspaceState, _ rawValue: Int, on display: Display? = nil) throws -> Placement? {
        try workspace(state, on: display).arrangements[state.currentConfiguration]?.placements[member(rawValue)]
    }

    private func zones(_ state: WorkspaceState, on display: Display? = nil) throws -> [Zone] {
        try #require(try workspace(state, on: display).arrangements[state.currentConfiguration]?.zoneLayout).zones
    }

    /// KokoBrain, Claude and Notes where the state shows them, plus
    /// `terminal` windows where they are given.
    private func observation(_ state: WorkspaceState, terminal: [WindowCandidate] = []) -> Observation {
        let apps = Self.apps().map { app -> ObservedApp in
            guard case .answered(let candidates) = app.answer else { return app }
            var app = app
            app.answer = .answered(
                candidates.map { candidate in
                    var candidate = candidate
                    let window = state.windows.values.first {
                        $0.binding.pid == app.pid && $0.binding.windowID == candidate.windowID
                    }
                    if case .shown(let frame)? = window?.visibility { candidate.frame = frame }
                    return candidate
                })
            return app
        }
        let terminalApp = terminal.isEmpty ? [] : [Fixtures.app(pid: 501, windows: terminal)]
        return Fixtures.observation(displays: Fixtures.arrangementA, apps: apps + terminalApp)
    }

    // MARK: The memory

    @Test func `a stacked variant and back puts each window on its side again`() throws {
        var state = try deskWithStacked()
        let halves = try #require(state.workspaces[0].variants[0].arrangements[state.currentConfiguration]?.zoneLayout)
        #expect(try placement(state, 1) == .zone(id: try zones(state)[0].id, display: macBook.id))
        #expect(try placement(state, 2) == .zone(id: try zones(state)[0].id, display: macBook.id))

        let effects = run(&state, [.cycleVariant])

        #expect(try workspace(state).activeVariant == 0)
        #expect(try placement(state, 1) == .zone(id: halves.zones[0].id, display: macBook.id))
        #expect(try placement(state, 2) == .zone(id: halves.zones[1].id, display: macBook.id))
        let left = frame(0, 0.5, on: macBook)
        let right = frame(0.5, 0.5, on: macBook)
        #expect(
            effects == [
                .restore(window: key(1), binding: kokoBrain, frame: left),
                .restore(window: key(2), binding: claude, frame: right),
            ])
        #expect(state.windows[key(1)]?.visibility == .shown(frame: left))
        #expect(state.windows[key(2)]?.visibility == .shown(frame: right))
    }

    @Test func `Halves, Full and Halves again inside one variant still go by the overlap rule, both left`() throws {
        var state = desk()

        run(
            &state,
            [
                .setBuildMode(true), .chooseTemplate(try template("Full"), on: macBook.id),
                .chooseTemplate(try template("Halves"), on: macBook.id), .setBuildMode(false),
            ])

        let left = try zones(state)[0].id
        #expect(try placement(state, 1) == .zone(id: left, display: macBook.id))
        #expect(try placement(state, 2) == .zone(id: left, display: macBook.id))
        #expect(try workspace(state).variants.count == 1)
    }

    @Test func `the divider of each variant comes back with it`() throws {
        var state = desk()
        run(
            &state,
            [
                .setBuildMode(true), .renameVariant(0, to: "side by side", on: macBook.id),
                .addVariant(named: "stacked", on: macBook.id), .chooseTemplate(try template("Full"), on: macBook.id),
                .setBuildMode(false), .cycleVariant,
            ])
        // Resize KokoBrain's right edge to 60 percent: the divider follows.
        let start = frame(0, 0.5, on: macBook)
        let wider = frame(0, 0.6, on: macBook)
        let listed = Fixtures.listed(31, pid: 601, bounds: start)
        let corner = CGPoint(x: wider.x + wider.width - 1, y: wider.y + wider.height - 1)
        run(
            &state,
            [
                .pointer(.down(location: CGPoint(x: start.x + start.width - 1, y: start.center.y), window: listed)),
                .pointer(.dragged(location: corner, frame: wider)), .pointer(.up(location: corner, frame: wider)),
            ])
        #expect(try zones(state).map(\.rect) == [ZoneRect(0, 0, 0.6, 1), ZoneRect(0.6, 0, 0.4, 1)])

        run(&state, [.cycleVariant])
        #expect(try workspace(state).variants[try workspace(state).activeVariant].name == "stacked")
        let effects = run(&state, [.cycleVariant])

        #expect(try workspace(state).variants[try workspace(state).activeVariant].name == "side by side")
        #expect(try zones(state).map(\.rect) == [ZoneRect(0, 0, 0.6, 1), ZoneRect(0.6, 0, 0.4, 1)])
        #expect(
            effects == [
                .restore(window: key(1), binding: kokoBrain, frame: frame(0, 0.6, on: macBook)),
                .restore(window: key(2), binding: claude, frame: frame(0.6, 0.4, on: macBook)),
            ])
    }

    @Test func `a window that joined while another variant was active takes the zone that overlaps its zone most`()
        throws
    {
        var state = try deskWithStacked()
        // Terminal's windows 61 (key and member 4) and 62 (key and member 5) open on the MacBook in "stacked".
        let free = Frame(x: 900, y: 300, width: 400, height: 300)
        let terminal = [Fixtures.window(61, Frame(x: 200, y: 200, width: 400, height: 300)), Fixtures.window(62, free)]
        run(&state, [.observed(observation(state, terminal: terminal))])
        run(&state, [.activated(pid: 501, focusedWindow: 61), .putFrontWindowInZone(1)])
        #expect(try placement(state, 5) == .free(frame: free, display: macBook.id))

        run(&state, [.cycleVariant])

        let halves = try zones(state)
        #expect(try placement(state, 4) == .zone(id: halves[0].id, display: macBook.id))
        #expect(try placement(state, 5) == .free(frame: free, display: macBook.id))
        #expect(state.windows[key(4)]?.visibility == .shown(frame: frame(0, 0.5, on: macBook)))
    }

    /// The frame of `zone`, with no accordion mark, in the MacBook's visible frame.
    private func frame(of zone: Zone) -> Frame {
        Frame(ZoneGeometry.frame(for: zone.rect.fraction, in: macBook.visibleFrame.rect))
    }

    /// Appends a "thirds" variant (Thirds, no placements) seating `seats`
    /// by zone index to the MacBook's workspace, and returns its zones.
    @discardableResult
    private func appendThirds(to state: inout WorkspaceState, seats: [Int: String] = [:]) throws -> [Zone] {
        let index = try #require(state.workspaces.firstIndex { $0.id == state.desk.shown[macBook.id] })
        let thirds = ZoneLayout(rects: try template("Thirds").zones, accordions: [], ids: &state.nextIDs)
        var arrangement = Arrangement(zoneLayout: thirds, placements: [:])
        for (zone, app) in seats { arrangement.seats[thirds.zones[zone].id] = [BundleID(rawValue: app)] }
        state.workspaces[index].variants.append(
            Variant(name: "thirds", arrangements: [state.currentConfiguration: arrangement]))
        expectInvariantsHold(state)
        return thirds.zones
    }

    @Test
    func
        `going into a Thirds variant with no placements spreads the Full windows over the thirds, the first in zone 1`()
        throws
    {
        var state = desk()
        run(&state, [.setBuildMode(true), .chooseTemplate(try template("Full"), on: macBook.id)])
        let thirds = try appendThirds(to: &state)

        let effects = run(&state, [.chooseVariant(1, on: macBook.id)])

        #expect(try placement(state, 1) == .zone(id: thirds[0].id, display: macBook.id))
        #expect(try placement(state, 2) == .zone(id: thirds[1].id, display: macBook.id))
        let (first, second) = (frame(of: thirds[0]), frame(of: thirds[1]))
        #expect(
            effects == [
                .restore(window: key(1), binding: kokoBrain, frame: first),
                .restore(window: key(2), binding: claude, frame: second),
            ])
        #expect(state.windows[key(1)]?.visibility == .shown(frame: first))
        #expect(state.windows[key(2)]?.visibility == .shown(frame: second))
        #expect(try workspace(state).variants[1].arrangements[state.currentConfiguration]?.seats == [:])
    }

    @Test
    func `from stacked to a thirds variant without seats and back to a 60 / 40 variant, no two windows share a zone`()
        throws
    {
        var state = desk()
        let index = try #require(state.workspaces.firstIndex { $0.id == state.desk.shown[macBook.id] })
        let configuration = state.currentConfiguration
        let wide = ZoneLayout(
            rects: [ZoneRect(0, 0, 0.6, 1), ZoneRect(0.6, 0, 0.4, 1)], accordions: [], ids: &state.nextIDs)
        state.workspaces[index].variants[0].arrangements[configuration] = Arrangement(
            zoneLayout: wide, placements: [member(1): .zone(id: wide.zones[0].id, display: macBook.id)],
            seats: [wide.zones[0].id: [BundleID(rawValue: "dev.diegorv.KokoBrain")]])
        var full = ZoneLayout(rects: [ZoneRect(0, 0, 1, 1)], accordions: [], ids: &state.nextIDs)
        full.zones[0].accordion = .horizontal
        let stacked = full.zones[0].id
        state.workspaces[index].variants.append(
            Variant(
                name: "stacked",
                arrangements: [
                    configuration: Arrangement(
                        zoneLayout: full,
                        placements: [
                            member(1): .zone(id: stacked, display: macBook.id),
                            member(2): .zone(id: stacked, display: macBook.id),
                        ])
                ]))
        state.workspaces[index].activeVariant = 1
        let thirds = try appendThirds(to: &state)

        let intoThirds = run(&state, [.cycleVariant])

        #expect(try placement(state, 1) == .zone(id: thirds[0].id, display: macBook.id))
        #expect(try placement(state, 2) == .zone(id: thirds[1].id, display: macBook.id))
        #expect(
            intoThirds == [
                .restore(window: key(1), binding: kokoBrain, frame: frame(of: thirds[0])),
                .restore(window: key(2), binding: claude, frame: frame(of: thirds[1])),
            ])

        let intoWide = run(&state, [.cycleVariant])

        #expect(try workspace(state).activeVariant == 0)
        #expect(try placement(state, 1) == .zone(id: wide.zones[0].id, display: macBook.id))
        #expect(try placement(state, 2) == .zone(id: wide.zones[1].id, display: macBook.id))
        #expect(
            intoWide == [
                .restore(window: key(1), binding: kokoBrain, frame: frame(0, 0.6, on: macBook)),
                .restore(window: key(2), binding: claude, frame: frame(0.6, 0.4, on: macBook)),
            ])

        run(&state, [.cycleVariant, .cycleVariant])

        #expect(try workspace(state).activeVariant == 2)
        #expect(try placement(state, 1) == .zone(id: thirds[0].id, display: macBook.id))
        #expect(try placement(state, 2) == .zone(id: thirds[1].id, display: macBook.id))
    }

    @Test func `a zone the incoming variant seats an app in is not given to another window`() throws {
        var state = desk()
        run(&state, [.setBuildMode(true), .chooseTemplate(try template("Full"), on: macBook.id)])
        let thirds = try appendThirds(to: &state, seats: [1: "com.apple.Notes"])

        let effects = run(&state, [.chooseVariant(1, on: macBook.id)])

        #expect(try placement(state, 1) == .zone(id: thirds[0].id, display: macBook.id))
        #expect(try placement(state, 2) == .zone(id: thirds[2].id, display: macBook.id))
        #expect(!effects.contains { names($0, key(3)) })
    }

    @Test func `a seated window takes its seat before a window mapped by overlap, which goes to the next empty zone`()
        throws
    {
        var state = desk()
        run(&state, [.setBuildMode(true), .chooseTemplate(try template("Full"), on: macBook.id)])
        let thirds = try appendThirds(to: &state, seats: [0: "com.anthropic.claudefordesktop"])

        run(&state, [.chooseVariant(1, on: macBook.id)])

        #expect(try placement(state, 2) == .zone(id: thirds[0].id, display: macBook.id))
        #expect(try placement(state, 1) == .zone(id: thirds[1].id, display: macBook.id))
    }

    @Test func `a window goes to an empty zone even when that zone does not overlap its old one`() throws {
        var state = desk()
        let thirds = try appendThirds(
            to: &state, seats: [0: "com.apple.Notes", 1: "com.anthropic.claudefordesktop"])

        let effects = run(&state, [.setBuildMode(true), .chooseVariant(1, on: macBook.id)])

        #expect(try placement(state, 2) == .zone(id: thirds[1].id, display: macBook.id))
        #expect(try placement(state, 1) == .zone(id: thirds[2].id, display: macBook.id))
        #expect(!effects.contains { names($0, key(3)) })
    }

    @Test func `with every zone taken, a window goes to the zone that overlaps its old zone most`() throws {
        var state = desk()
        run(&state, [.setBuildMode(true), .addVariant(named: "copy", on: macBook.id), .setBuildMode(false)])
        // Terminal's window 61 (key and member 4) opens on the MacBook and is put in the right half.
        let terminal = [Fixtures.window(61, Frame(x: 200, y: 200, width: 400, height: 300))]
        run(&state, [.observed(observation(state, terminal: terminal))])
        run(&state, [.activated(pid: 501, focusedWindow: 61), .putFrontWindowInZone(2)])

        run(&state, [.cycleVariant])

        #expect(try workspace(state).activeVariant == 0)
        let halves = try zones(state)
        #expect(try placement(state, 4) == .zone(id: halves[1].id, display: macBook.id))
    }

    @Test func `a window with no place in the incoming variant keeps its side when that zone is empty`() throws {
        var state = desk()
        let thirds = try appendThirds(to: &state)

        run(&state, [.setBuildMode(true), .chooseVariant(1, on: macBook.id)])

        #expect(try placement(state, 1) == .zone(id: thirds[0].id, display: macBook.id))
        #expect(try placement(state, 2) == .zone(id: thirds[2].id, display: macBook.id))
    }

    @Test func `going into a variant with no zones gives each member it does not place a free placement at its frame`()
        throws
    {
        var state = desk()
        let index = try #require(state.workspaces.firstIndex { $0.id == state.desk.shown[macBook.id] })
        state.workspaces[index].variants.append(
            Variant(
                name: "no zones",
                arrangements: [state.currentConfiguration: Arrangement(zoneLayout: nil, placements: [:])]))
        expectInvariantsHold(state)

        let effects = run(&state, [.setBuildMode(true), .chooseVariant(1, on: macBook.id)])

        let left = frame(0, 0.5, on: macBook)
        let right = frame(0.5, 0.5, on: macBook)
        #expect(try placement(state, 1) == .free(frame: left, display: macBook.id))
        #expect(try placement(state, 2) == .free(frame: right, display: macBook.id))
        #expect(
            effects == [
                .restore(window: key(1), binding: kokoBrain, frame: left),
                .restore(window: key(2), binding: claude, frame: right),
            ])
    }

    /// A crossing keeps the others (crossings-and-rules owner decision 2).
    @Test func `a window sent or closed is forgotten by every variant, one dragged away only by the active one`() throws
    {
        var state = try deskWithStacked()
        let terminal = [Fixtures.window(61, Frame(x: 200, y: 200, width: 400, height: 300))]
        run(&state, [.observed(observation(state, terminal: terminal)), .cycleVariant, .cycleVariant])
        func placesAnywhere(_ rawValue: Int) throws -> Bool {
            try workspace(state).variants.contains { variant in
                variant.arrangements.values.contains {
                    $0.placements[member(rawValue)] != nil || $0.remembered[member(rawValue)] != nil
                }
            }
        }
        #expect(
            try workspace(state).variants.allSatisfy { $0.arrangements.values.allSatisfy { $0.placements.count == 3 } })

        // A send: Claude to Workspace 2 on the AW2724HF.
        run(&state, [.activated(pid: 602, focusedWindow: 41), .sendFrontWindow(toNumber: 2)])
        #expect(try !placesAnywhere(2))

        // A close: KokoBrain's window is gone while its app keeps running,
        // so it leaves a provisional place whose placements are remembered.
        var closed = observation(state, terminal: terminal)
        closed.apps = closed.apps.map { app in
            guard app.pid == 601 else { return app }
            var app = app
            app.answer = .answered([])
            return app
        }
        closed.windowList.removeAll { $0.pid == 601 }
        let placed = try workspace(state).variants.map { variant in
            variant.arrangements.mapValues { $0.placements[member(1)] }
        }
        run(&state, [.observed(closed)])
        #expect(state.waitingPlaces.map(\.member) == [member(1)])
        #expect(state.waitingPlaces.first?.isProvisional == true)
        #expect(
            try workspace(state).variants.allSatisfy {
                $0.arrangements.values.allSatisfy { $0.placements[member(1)] == nil }
            })
        #expect(
            try workspace(state).variants.map { variant in variant.arrangements.mapValues { $0.remembered[member(1)] } }
                == placed)
        #expect(placed.allSatisfy { $0.values.allSatisfy { $0 != nil } })

        // A crossing: Terminal's window is ⇧-dropped onto the AW2724HF.
        let terminalKey = try #require(state.windows.values.first { $0.binding.pid == 501 }?.key)
        guard case .shown(let start)? = state.windows[terminalKey]?.visibility else {
            Issue.record("Terminal's window is not shown")
            return
        }
        let dropped = Frame(x: 200, y: -800, width: start.width, height: start.height)
        let cursor = CGPoint(x: dropped.x + 100, y: dropped.y + 10)
        run(
            &state,
            [
                .pointer(
                    .down(
                        location: CGPoint(x: start.x + 100, y: start.y + 10),
                        window: Fixtures.listed(61, pid: 501, bounds: start))),
                .pointer(.dragged(location: cursor, frame: dropped)), .pointer(.shiftChanged(isShiftDown: true)),
                .pointer(.up(location: cursor, frame: dropped)),
            ])
        #expect(try workspace(state, on: external).members[member(4)] != nil)
        let left = try workspace(state)
        #expect(left.variants.allSatisfy { $0.arrangements.values.allSatisfy { $0.placements[member(4)] == nil } })
        #expect(
            left.variants.indices.allSatisfy { index in
                let remembered = left.variants[index].arrangements[state.currentConfiguration]?.remembered
                return (remembered?[member(4)] != nil) == (index != left.activeVariant)
            })
    }

    // MARK: ⌃⌥⌘L

    @Test func `⌃⌥⌘L wraps after the last variant`() throws {
        var state = try deskWithStacked()
        run(&state, [.setBuildMode(true), .addVariant(named: "third", on: macBook.id), .setBuildMode(false)])
        #expect(try workspace(state).activeVariant == 2)

        run(&state, [.cycleVariant])

        #expect(try workspace(state).activeVariant == 0)
    }

    @Test func `⌃⌥⌘L does nothing with one variant, in show all or before the first launch`() throws {
        var single = desk()
        let before = single
        #expect(run(&single, [.cycleVariant]) == [])
        #expect(single == before)

        var showingAll = try deskWithStacked()
        run(&showingAll, [.showAll])
        let shown = showingAll
        #expect(run(&showingAll, [.cycleVariant]) == [])
        #expect(showingAll == shown)

        var unlaunched = WorkspaceState()
        #expect(unlaunched.handle(.cycleVariant) == [])
        #expect(unlaunched == WorkspaceState())
    }

    @Test func `a left-alone member gets its placement but is not moved`() throws {
        var state = desk()
        run(&state, [.setBuildMode(true), .addVariant(named: "stacked", on: macBook.id), .setBuildMode(false)])
        run(&state, [.cycleVariant])
        // A fullscreen Terminal window (key and member 4) joins "Variant 1".
        let fullscreen = Fixtures.window(61, Frame(x: 0, y: 0, width: 1470, height: 956), isFullscreen: true)
        run(&state, [.observed(observation(state, terminal: [fullscreen]))])
        #expect(state.windows[key(4)]?.isLeftAlone == true)

        let effects = run(&state, [.cycleVariant])

        #expect(try placement(state, 4) == .free(frame: fullscreen.frame, display: macBook.id))
        #expect(!effects.contains { if case .restore(let window, _, _) = $0 { window == key(4) } else { false } })
    }

    @Test func `with the focus on the AW2724HF, ⌃⌥⌘L cycles the workspace shown there and leaves the MacBook alone`()
        throws
    {
        var state = try deskWithStacked()
        TwoDisplayDesk.focus(external.id, in: &state)
        run(
            &state,
            [
                .setBuildMode(true), .addVariant(named: "halves", on: external.id),
                .chooseTemplate(try template("Halves"), on: external.id), .setBuildMode(false),
            ])
        run(&state, [.activated(pid: 603, focusedWindow: 51), .putFrontWindowInZone(2)])
        let macBookWorkspace = try workspace(state)

        let effects = run(&state, [.cycleVariant])

        #expect(try workspace(state) == macBookWorkspace)
        #expect(try workspace(state, on: external).activeVariant == 0)
        #expect(try placement(state, 3, on: external) == .free(frame: TwoDisplayDesk.notesFrame, display: external.id))
        #expect(effects == [.restore(window: key(3), binding: notes, frame: TwoDisplayDesk.notesFrame)])
    }

    @Test func `a cycle while building on the AW2724HF changes only the AW2724HF's workspace`() throws {
        var state = try deskWithStacked()
        TwoDisplayDesk.focus(external.id, in: &state)
        run(&state, [.setBuildMode(true), .addVariant(named: "second", on: external.id)])
        let macBookWorkspace = try workspace(state)

        let effects = run(&state, [.cycleVariant])

        #expect(try workspace(state) == macBookWorkspace)
        #expect(try workspace(state, on: external).activeVariant == 0)
        #expect(effects == [.restore(window: key(3), binding: notes, frame: TwoDisplayDesk.notesFrame)])
        #expect(state.desk.view == .building)
    }

    // MARK: The panel's events

    @Test func `the panel's events act only on the build display, and outside build mode change nothing`() throws {
        var state = try deskWithStacked()
        let before = state
        let events: [Event] = [
            .chooseVariant(0, on: macBook.id), .addVariant(named: "other", on: macBook.id),
            .renameVariant(0, to: "other", on: macBook.id), .deleteVariant(0, on: macBook.id),
        ]
        for event in events {
            #expect(run(&state, [event]) == [])
        }
        #expect(state == before)

        run(&state, [.setBuildMode(true)])
        let building = state
        for event: Event in [
            .chooseVariant(0, on: external.id), .addVariant(named: "other", on: external.id),
            .renameVariant(0, to: "other", on: external.id), .deleteVariant(0, on: external.id),
        ] {
            #expect(run(&state, [event]) == [])
        }
        #expect(state == building)
    }

    @Test
    func
        `adding a variant copies every configuration of the active one, appends it, makes it active and moves nothing`()
        throws
    {
        var state = desk()
        let index = try #require(state.workspaces.firstIndex { $0.id == state.desk.shown[macBook.id] })
        let elsewhere = DisplayConfigurationID(displays: [macBook.id])
        state.workspaces[index].arrangements[elsewhere] =
            state.workspaces[index].arrangements[state.currentConfiguration]
        expectInvariantsHold(state)
        run(&state, [.setBuildMode(true)])
        let before = state

        let effects = run(&state, [.addVariant(named: "  stacked ", on: macBook.id)])

        #expect(effects == [])
        let workspace = state.workspaces[index]
        #expect(workspace.variants.map(\.name) == ["Variant 1", "stacked"])
        #expect(workspace.activeVariant == 1)
        #expect(workspace.variants[1].arrangements == before.workspaces[index].variants[0].arrangements)
        #expect(state.windows == before.windows)
    }

    @Test(arguments: ["", "   ", "variant 1", " VARIANT 1 "])
    func `adding a variant is refused for a blank or taken name, ignoring case`(name: String) {
        var state = desk()
        run(&state, [.setBuildMode(true)])
        let before = state

        #expect(run(&state, [.addVariant(named: name, on: macBook.id)]) == [])
        #expect(state == before)
    }

    @Test func `a tenth variant is refused`() throws {
        var state = desk()
        run(&state, [.setBuildMode(true)])
        for number in 2...9 { run(&state, [.addVariant(named: "Variant \(number)", on: macBook.id)]) }
        #expect(try workspace(state).variants.count == 9)
        let before = state

        run(&state, [.addVariant(named: "ten", on: macBook.id)])

        #expect(state == before)
    }

    @Test func `renaming a variant keeps its place, allows its own name in another case and refuses another's`() throws
    {
        var state = try deskWithStacked()
        run(&state, [.setBuildMode(true)])

        run(&state, [.renameVariant(1, to: "Stacked", on: macBook.id)])
        #expect(try workspace(state).variants.map(\.name) == ["Variant 1", "Stacked"])
        run(&state, [.renameVariant(0, to: " side by side ", on: macBook.id)])
        #expect(try workspace(state).variants.map(\.name) == ["side by side", "Stacked"])
        #expect(try workspace(state).activeVariant == 1)

        let before = state
        run(&state, [.renameVariant(0, to: "STACKED", on: macBook.id)])
        run(&state, [.renameVariant(0, to: " ", on: macBook.id)])
        run(&state, [.renameVariant(5, to: "five", on: macBook.id)])
        #expect(state == before)
    }

    @Test func `the last variant cannot be deleted`() {
        var state = desk()
        run(&state, [.setBuildMode(true)])
        let before = state

        #expect(run(&state, [.deleteVariant(0, on: macBook.id)]) == [])
        #expect(state == before)
    }

    @Test func `deleting the active variant activates the first, with restores`() throws {
        var state = try deskWithStacked()
        let halves = try #require(state.workspaces[0].variants[0].arrangements[state.currentConfiguration]?.zoneLayout)
        run(&state, [.setBuildMode(true)])

        let effects = run(&state, [.deleteVariant(1, on: macBook.id)])

        #expect(try workspace(state).variants.map(\.name) == ["Variant 1"])
        #expect(try workspace(state).activeVariant == 0)
        #expect(try placement(state, 1) == .zone(id: halves.zones[0].id, display: macBook.id))
        #expect(
            effects == [
                .restore(window: key(1), binding: kokoBrain, frame: frame(0, 0.5, on: macBook)),
                .restore(window: key(2), binding: claude, frame: frame(0.5, 0.5, on: macBook)),
            ])
    }

    @Test func `deleting the active variant maps a member only it placed into the first, by the overlap rule`() throws {
        var state = try deskWithStacked()
        let terminal = [Fixtures.window(61, Frame(x: 200, y: 200, width: 400, height: 300))]
        run(&state, [.observed(observation(state, terminal: terminal))])
        run(&state, [.activated(pid: 501, focusedWindow: 61), .putFrontWindowInZone(1), .setBuildMode(true)])

        run(&state, [.deleteVariant(1, on: macBook.id)])

        #expect(try placement(state, 4) == .zone(id: try zones(state)[0].id, display: macBook.id))
    }

    @Test func `deleting a variant before the active one keeps the active one`() throws {
        var state = try deskWithStacked()
        run(&state, [.setBuildMode(true), .addVariant(named: "third", on: macBook.id)])
        let arrangements = try workspace(state).arrangements

        let effects = run(&state, [.deleteVariant(0, on: macBook.id)])

        #expect(effects == [])
        #expect(try workspace(state).variants.map(\.name) == ["stacked", "third"])
        #expect(try workspace(state).activeVariant == 1)
        #expect(try workspace(state).arrangements == arrangements)
    }

    @Test func `choosing the active variant again restores its windows to their placements`() throws {
        var state = desk()
        let moved = Frame(x: 100, y: 100, width: 300, height: 300)
        state.windows[key(1)]?.visibility = .shown(frame: moved)
        run(&state, [.setBuildMode(true)])

        let effects = run(&state, [.chooseVariant(0, on: macBook.id)])

        #expect(
            effects == [
                .restore(window: key(1), binding: kokoBrain, frame: frame(0, 0.5, on: macBook)),
                .restore(window: key(2), binding: claude, frame: frame(0.5, 0.5, on: macBook)),
            ])
    }

    // MARK: applyVariant, the CLI's variant outside build mode

    @Test func `applyVariant outside build mode arranges each window to its seat`() throws {
        var state = desk()
        let thirds = try appendThirds(to: &state, seats: [0: "com.anthropic.claudefordesktop"])
        #expect(state.desk.view == .normal)

        let effects = run(&state, [.applyVariant(1, to: state.shownID(on: macBook.id))])

        #expect(try workspace(state).activeVariant == 1)
        #expect(try placement(state, 2) == .zone(id: thirds[0].id, display: macBook.id))
        #expect(state.windows[key(2)]?.visibility == .shown(frame: frame(of: thirds[0])))
        #expect(effects.contains(.restore(window: key(2), binding: claude, frame: frame(of: thirds[0]))))
        #expect(state.desk.view == .normal)
        #expect(state.desk.buildDisplay == nil)
    }

    @Test func `applyVariant in build mode on that display gives the same state as chooseVariant`() throws {
        var applied = desk()
        try appendThirds(to: &applied, seats: [0: "com.anthropic.claudefordesktop"])
        run(&applied, [.setBuildMode(true)])
        #expect(applied.desk.buildDisplay == macBook.id)
        var chosen = applied

        let appliedEffects = run(&applied, [.applyVariant(1, to: applied.shownID(on: macBook.id))])
        let chosenEffects = run(&chosen, [.chooseVariant(1, on: macBook.id)])

        #expect(applied == chosen)
        #expect(appliedEffects == chosenEffects)
        #expect(!appliedEffects.isEmpty)
    }

    @Test func `applyVariant during show all or with no variant at that index changes nothing`() throws {
        var showingAll = try deskWithStacked()
        run(&showingAll, [.showAll])
        let shown = showingAll
        #expect(run(&showingAll, [.applyVariant(0, to: showingAll.shownID(on: macBook.id))]) == [])
        #expect(showingAll == shown)

        var state = try deskWithStacked()
        let before = state
        #expect(run(&state, [.applyVariant(2, to: state.shownID(on: macBook.id))]) == [])
        #expect(run(&state, [.applyVariant(-1, to: state.shownID(on: macBook.id))]) == [])
        #expect(state == before)
    }

    // MARK: The CLI's twins of the panel's events

    @Test(arguments: [
        (
            Event.addVariant(named: "wide", on: TwoDisplayDesk.macBook.id),
            Event.createVariant(named: "wide", in: Self.onMacBook)
        ),
        (
            Event.renameVariant(0, to: "side by side", on: TwoDisplayDesk.macBook.id),
            Event.nameVariant(0, to: "side by side", in: Self.onMacBook)
        ),
        (Event.deleteVariant(1, on: TwoDisplayDesk.macBook.id), Event.removeVariant(1, in: Self.onMacBook)),
    ])
    func `each variant twin in build mode on that display gives the same state and effects as the panel's event`(
        panel: Event, twin: Event
    ) throws {
        var byPanel = try deskWithStacked()
        run(&byPanel, [.setBuildMode(true)])
        var byTwin = byPanel
        let before = byPanel

        let panelEffects = run(&byPanel, [panel])
        let twinEffects = run(&byTwin, [twin])

        #expect(byPanel != before)
        #expect(byTwin == byPanel)
        #expect(twinEffects == panelEffects)
    }

    @Test func `variant add outside build mode copies the active variant with its seats and makes it active`() throws {
        var state = desk()
        let before = state
        #expect(try workspace(state).arrangements[state.currentConfiguration]?.seats.isEmpty == false)

        let effects = run(&state, [.createVariant(named: " wide ", in: state.shownID(on: macBook.id))])

        #expect(effects == [])
        let workspace = try workspace(state)
        #expect(workspace.variants.map(\.name) == ["Variant 1", "wide"])
        #expect(workspace.activeVariant == 1)
        #expect(workspace.variants[1].arrangements == workspace.variants[0].arrangements)
        #expect(workspace.variants[0].arrangements == (try self.workspace(before)).variants[0].arrangements)
        #expect(state.windows == before.windows)
        #expect(state.desk.view == .normal)
        #expect(state.desk.buildDisplay == nil)
    }

    @Test func `variant rename outside build mode keeps its place and the active variant`() throws {
        var state = try deskWithStacked()
        let before = state

        #expect(run(&state, [.nameVariant(0, to: " side by side ", in: state.shownID(on: macBook.id))]) == [])
        #expect(try workspace(state).variants.map(\.name) == ["side by side", "stacked"])
        #expect(run(&state, [.nameVariant(1, to: "STACKED", in: state.shownID(on: macBook.id))]) == [])

        #expect(try workspace(state).variants.map(\.name) == ["side by side", "STACKED"])
        #expect(try workspace(state).activeVariant == 1)
        #expect(try workspace(state).arrangements == (try workspace(before)).arrangements)
        #expect(state.windows == before.windows)
        #expect(state.desk.view == .normal)
    }

    @Test func `variant delete outside build mode of the active variant arranges the windows to the first one`() throws
    {
        var state = try deskWithStacked()
        #expect(state.desk.view == .normal)

        let effects = run(&state, [.removeVariant(1, in: state.shownID(on: macBook.id))])

        #expect(try workspace(state).variants.map(\.name) == ["Variant 1"])
        #expect(try workspace(state).activeVariant == 0)
        #expect(
            effects == [
                .restore(window: key(1), binding: kokoBrain, frame: frame(0, 0.5, on: macBook)),
                .restore(window: key(2), binding: claude, frame: frame(0.5, 0.5, on: macBook)),
            ])
        #expect(state.desk.view == .normal)
    }

    @Test
    func `variant delete outside build mode of a variant before the active one keeps the active one and moves nothing`()
        throws
    {
        var state = try deskWithStacked()
        run(&state, [.createVariant(named: "third", in: state.shownID(on: macBook.id))])
        let before = state

        let effects = run(&state, [.removeVariant(0, in: state.shownID(on: macBook.id))])

        #expect(effects == [])
        #expect(try workspace(state).variants.map(\.name) == ["stacked", "third"])
        #expect(try workspace(state).activeVariant == 1)
        #expect(try workspace(state).arrangements == (try workspace(before)).arrangements)
        #expect(state.windows == before.windows)
    }

    /// A twin event the core refuses, on the desk it is sent to.
    enum TwinRefusal: CaseIterable {
        case tenthVariant, blankName, takenName, renameToAnothersName, blankRename, lastVariant, renameWithNoVariant
        case deleteWithNoVariant
    }

    @Test(arguments: TwinRefusal.allCases)
    func `the twins refuse a tenth variant, a blank or taken name, the last variant and an index with no variant`(
        refusal: TwinRefusal
    ) throws {
        var state = try deskWithStacked()
        let event: Event
        switch refusal {
        case .tenthVariant:
            for number in 3...9 {
                run(&state, [.createVariant(named: "Variant \(number)", in: state.shownID(on: macBook.id))])
            }
            #expect(try workspace(state).variants.count == Workspace.maximumVariants)
            event = .createVariant(named: "ten", in: state.shownID(on: macBook.id))
        case .blankName: event = .createVariant(named: " \n", in: state.shownID(on: macBook.id))
        case .takenName: event = .createVariant(named: " STACKED ", in: state.shownID(on: macBook.id))
        case .renameToAnothersName: event = .nameVariant(0, to: "Stacked", in: state.shownID(on: macBook.id))
        case .blankRename: event = .nameVariant(0, to: "  ", in: state.shownID(on: macBook.id))
        case .lastVariant:
            state = desk()
            event = .removeVariant(0, in: state.shownID(on: macBook.id))
        case .renameWithNoVariant: event = .nameVariant(2, to: "two", in: state.shownID(on: macBook.id))
        case .deleteWithNoVariant: event = .removeVariant(2, in: state.shownID(on: macBook.id))
        }
        let before = state

        #expect(run(&state, [event]) == [])
        #expect(state == before)
    }

    @Test func `variant delete of the active variant during show all changes nothing, and of another one deletes it`()
        throws
    {
        var state = try deskWithStacked()
        run(&state, [.showAll])
        let shown = state

        #expect(run(&state, [.removeVariant(1, in: state.shownID(on: macBook.id))]) == [])
        #expect(state == shown)

        #expect(run(&state, [.removeVariant(0, in: state.shownID(on: macBook.id))]) == [])
        #expect(try workspace(state).variants.map(\.name) == ["stacked"])
        #expect(try workspace(state).activeVariant == 0)
        #expect(state.windows == shown.windows)
        #expect(state.desk.view == .showingAll)
    }

    @Test func `the twins on fixture A change only the workspace named`() throws {
        var state = desk()
        #expect(state.targetDisplay == macBook.id)
        let macBookWorkspace = try workspace(state)
        let onExternal = state.shownID(on: external.id)
        var effects: [Effect] = []

        for event: Event in [
            .createVariant(named: "second", in: onExternal), .nameVariant(0, to: "first", in: onExternal),
            .removeVariant(1, in: onExternal),
        ] {
            effects += run(&state, [event])
        }

        #expect(try workspace(state) == macBookWorkspace)
        #expect(try workspace(state, on: external).variants.map(\.name) == ["first"])
        #expect(!effects.contains { names($0, key(1)) || names($0, key(2)) })
        #expect(effects == [.restore(window: key(3), binding: notes, frame: TwoDisplayDesk.notesFrame)])
    }

    @Test func `the panel's delete alert stays current only while its variant keeps its place and name`() throws {
        let state = try deskWithStacked()
        let id = try workspace(state).id
        func isCurrent(_ state: WorkspaceState) -> Bool {
            state.isVariant(1, named: "stacked", ofWorkspace: id, shownOn: macBook.id)
        }
        #expect(isCurrent(state))

        var deleted = state
        run(&deleted, [.removeVariant(0, in: deleted.shownID(on: macBook.id))])
        var renamed = state
        run(&renamed, [.nameVariant(1, to: "Stacked", in: renamed.shownID(on: macBook.id))])
        var elsewhere = state
        run(&elsewhere, [.createWorkspace(name: "Mail", display: macBook.id)])
        var added = state
        run(&added, [.createVariant(named: "third", in: added.shownID(on: macBook.id))])

        #expect(!isCurrent(deleted))
        #expect(!isCurrent(renamed))
        #expect(try workspace(elsewhere).id != id)
        #expect(!isCurrent(elsewhere))
        #expect(isCurrent(added))
    }
}
