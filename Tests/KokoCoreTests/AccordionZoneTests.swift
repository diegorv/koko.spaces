import CoreGraphics
import Foundation
import KokoCore
import Testing

/// Accordion zones: the mark build mode sets, the accordion pass that lays
/// out a stack whenever it changes, and the padding.
struct AccordionZoneTests {
    private let macBook = Fixtures.macBookID
    private let external = Fixtures.externalID
    private var macBookVisible: Frame { Fixtures.arrangementA[0].visibleFrame }
    private var externalVisible: Frame { Fixtures.arrangementA[1].visibleFrame }
    /// Zone 1 and zone 2 of Halves in the MacBook's visible frame.
    private let leftHalf = Frame(x: 0, y: 33, width: 735, height: 857)
    private let rightHalf = Frame(x: 735, y: 33, width: 735, height: 857)

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }
    private func terminal(_ windowID: UInt32) -> LiveBinding {
        LiveBinding(pid: 501, processStart: 5_010, windowID: windowID)
    }
    private let herdr31 = LiveBinding(pid: 503, processStart: 5_030, windowID: 31)

    /// Zone 2 of Halves with `count` windows offset vertically by `padding`.
    private func stacked(_ index: Int, of count: Int, padding: Double = 30) -> Frame {
        let step = Double(count - 1) * padding
        return Frame(x: 735, y: 33 + Double(index) * padding, width: 735, height: 857 - step)
    }

    // MARK: - The desk

    /// Fixture A, Halves on the MacBook: Terminal's windows 11, 12 and 13
    /// (keys 1 to 3) and Herdr's window 31 (key 4), all on the MacBook. 31 is
    /// dropped on zone 1 and 11 and 12 on zone 2; 13 stays free, unless
    /// `third` drops it on zone 2 too.
    private func desk(third: Bool = false) throws -> WorkspaceState {
        var state = Fixtures.launchedState(
            displays: Fixtures.arrangementA,
            apps: [
                Fixtures.app(
                    pid: 501,
                    windows: [
                        Fixtures.window(11, Frame(x: 40, y: 60, width: 600, height: 400)),
                        Fixtures.window(12, Frame(x: 100, y: 100, width: 600, height: 400)),
                        Fixtures.window(13, Frame(x: 160, y: 140, width: 600, height: 400)),
                    ]),
                Fixtures.app(
                    pid: 503, bundleID: "com.herdr",
                    windows: [Fixtures.window(31, Frame(x: 200, y: 500, width: 500, height: 300))]),
            ])
        drop(&state, 31, pid: 503, to: CGPoint(x: 300, y: 400))
        drop(&state, 11, to: CGPoint(x: 1_100, y: 400))
        drop(&state, 12, to: CGPoint(x: 1_100, y: 400))
        if third { drop(&state, 13, to: CGPoint(x: 1_100, y: 400)) }
        #expect(state.windows[key(4)]?.visibility == .shown(frame: leftHalf))
        #expect(state.windows[key(1)]?.visibility == .shown(frame: rightHalf))
        return state
    }

    /// `desk(third:)` with zone 2 marked vertical in build mode, then build mode left.
    private func markedDesk(third: Bool = false) throws -> WorkspaceState {
        var state = try desk(third: third)
        _ = state.handle(.setBuildMode(true))
        _ = state.handle(.setAccordion(.vertical, zone: try zones(state)[1].id, on: macBook))
        _ = state.handle(.setBuildMode(false))
        expectInvariantsHold(state)
        return state
    }

    /// Drags window `windowID` of `pid` by its title bar from where the state
    /// shows it until the cursor is at `cursor`, and drops it there.
    @discardableResult
    private func drop(
        _ state: inout WorkspaceState, _ windowID: UInt32, pid: Int32 = 501, to cursor: CGPoint, shift: Bool = false
    ) -> [Effect] {
        guard let window = state.windows.values.first(where: { $0.binding.windowID == windowID }),
            case .shown(let frame) = window.visibility
        else {
            Issue.record("window \(windowID) is not shown")
            return []
        }
        let titleBar = CGPoint(x: frame.x + 50, y: frame.y + 10)
        _ = state.handle(
            .pointer(.down(location: titleBar, window: Fixtures.listed(windowID, pid: pid, bounds: frame))))
        let dropped = Frame(
            x: frame.x + cursor.x - titleBar.x, y: frame.y + cursor.y - titleBar.y, width: frame.width,
            height: frame.height)
        _ = state.handle(.pointer(.dragged(location: cursor, frame: dropped)))
        if shift { _ = state.handle(.pointer(.shiftChanged(isShiftDown: true))) }
        let effects = state.handle(.pointer(.up(location: cursor, frame: dropped)))
        expectInvariantsHold(state)
        return effects
    }

    /// The tracked windows as an observation sees them, at the frames the
    /// state shows them at, but for `without`; `minimized` ones minimized.
    private func observation(
        of state: WorkspaceState, displays: [Display] = Fixtures.arrangementA, without: Set<UInt32> = [],
        minimized: Set<UInt32> = [], frames: [UInt32: Frame] = [:], isLeftMouseDown: Bool = false
    ) -> Observation {
        var byPID: [Int32: (bundle: String, windows: [WindowCandidate])] = [:]
        for window in state.windows.values.sorted(by: { $0.key.rawValue < $1.key.rawValue }) {
            let id = window.binding.windowID
            guard !without.contains(id) else { continue }
            let shown =
                switch window.visibility {
                case .shown(let frame): frame
                case .parked(let lastShown): lastShown
                }
            let candidate = Fixtures.window(id, frames[id] ?? shown, isMinimized: minimized.contains(id))
            byPID[window.binding.pid, default: (window.fingerprint.app.rawValue, [])].windows.append(candidate)
        }
        let apps = byPID.keys.sorted().map { pid in
            Fixtures.app(pid: pid, bundleID: byPID[pid]?.bundle ?? "", windows: byPID[pid]?.windows ?? [])
        }
        var observation = Fixtures.observation(displays: displays, apps: apps)
        observation.isLeftMouseDown = isLeftMouseDown
        return observation
    }

    private func zones(_ state: WorkspaceState, on display: DisplayID? = nil) throws -> [Zone] {
        try #require(
            state.shownWorkspace(on: display ?? macBook)?.arrangements[state.currentConfiguration]?.zoneLayout
        ).zones
    }

    /// Each window the effects restore, with its frame.
    private func restores(_ effects: [Effect]) -> [WindowKey: Frame] {
        var restores: [WindowKey: Frame] = [:]
        for case .restore(let window, _, let frame) in effects { restores[window] = frame }
        return restores
    }

    /// True when no restore comes after a focus or koko's activation.
    private func restoresComeFirst(_ effects: [Effect]) -> Bool {
        let firstOther = effects.firstIndex {
            if case .restore = $0 { false } else { true }
        }
        let lastRestore = effects.lastIndex {
            if case .restore = $0 { true } else { false }
        }
        guard let firstOther, let lastRestore else { return true }
        return lastRestore < firstOther
    }

    // MARK: - The mark

    @Test
    func
        `marking zone 2 vertical in build mode lays its two windows out by window key in the MacBook's visible frame and leaves zone 1 alone`()
        throws
    {
        var state = try desk()
        _ = state.handle(.setBuildMode(true))
        let zone2 = try zones(state)[1].id

        let effects = state.handle(.setAccordion(.vertical, zone: zone2, on: macBook))

        expectInvariantsHold(state)
        #expect(try zones(state)[1].accordion == .vertical)
        #expect(try zones(state)[0].accordion == nil)
        #expect(
            effects == [
                .restore(window: key(1), binding: terminal(11), frame: stacked(0, of: 2)),
                .restore(window: key(2), binding: terminal(12), frame: stacked(1, of: 2)),
            ])
        #expect(stacked(0, of: 2) == Frame(x: 735, y: 33, width: 735, height: 827))
        #expect(macBookVisible.rect.contains(stacked(1, of: 2).rect))
        #expect(state.windows[key(2)]?.visibility == .shown(frame: stacked(1, of: 2)))

        let before = state
        #expect(state.handle(.setAccordion(.vertical, zone: zone2, on: macBook)) == [])
        #expect(state == before)

        let cleared = state.handle(.setAccordion(nil, zone: zone2, on: macBook))

        expectInvariantsHold(state)
        #expect(try zones(state)[1].accordion == nil)
        #expect(
            cleared == [
                .restore(window: key(1), binding: terminal(11), frame: rightHalf),
                .restore(window: key(2), binding: terminal(12), frame: rightHalf),
            ])
    }

    @Test func `outside build mode, on another display than the build display or for an unknown zone, nothing changes`()
        throws
    {
        var outside = try desk()
        let zone2 = try zones(outside)[1].id
        let outsideBefore = outside
        #expect(outside.handle(.setAccordion(.vertical, zone: zone2, on: macBook)) == [])
        #expect(outside == outsideBefore)

        var building = try desk()
        _ = building.handle(.setBuildMode(true))
        #expect(building.desk.buildDisplay == macBook)
        let externalZone = try zones(building, on: external)[0].id
        let buildingBefore = building
        #expect(building.handle(.setAccordion(.vertical, zone: externalZone, on: external)) == [])
        #expect(building.handle(.setAccordion(.vertical, zone: externalZone, on: macBook)) == [])
        #expect(building.handle(.setAccordion(.horizontal, zone: ZoneID(rawValue: 999), on: macBook)) == [])
        #expect(building == buildingBefore)
    }

    // MARK: - Joining and focus

    @Test func `a third window dropped on the accordion zone lays out all three at their window-key places`() throws {
        var state = try markedDesk()

        let effects = drop(&state, 13, to: CGPoint(x: 1_100, y: 400))

        #expect(
            effects == [
                .restore(window: key(3), binding: terminal(13), frame: stacked(2, of: 3)),
                .restore(window: key(1), binding: terminal(11), frame: stacked(0, of: 3)),
                .restore(window: key(2), binding: terminal(12), frame: stacked(1, of: 3)),
            ])
        #expect(state.windows[key(1)]?.visibility == .shown(frame: stacked(0, of: 3)))
        #expect(restoresComeFirst(effects))
    }

    @Test func `focus only raises: an activation, a frontmost observation and ⌃⌥⌘C move no window`() throws {
        var state = try markedDesk()
        let frames = state.windows.mapValues(\.visibility)

        let activated = state.handle(.activated(pid: 501, focusedWindow: 11))
        expectInvariantsHold(state)
        var frontmost = observation(of: state)
        frontmost.frontmostPID = 501
        frontmost.frontmostWindow = 11
        let observed = state.handle(.observed(frontmost))
        expectInvariantsHold(state)
        let cycled = state.handle(.cycleZone)
        expectInvariantsHold(state)

        #expect(restores(activated).isEmpty)
        #expect(restores(observed).isEmpty)
        #expect(cycled == [.focus(window: key(2), binding: terminal(12))])
        #expect(state.windows.mapValues(\.visibility) == frames)
    }

    // MARK: - Windows admitted together

    /// Fixture A with no app window: zone 2 of Halves on the MacBook marked
    /// `direction` (unmarked for nil) and Terminal seated there, build mode left.
    private func seatedTerminalDesk(_ direction: AccordionDirection?) throws -> WorkspaceState {
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA)
        _ = state.handle(.setBuildMode(true))
        _ = state.handle(.setAccordion(direction, zone: try zones(state)[1].id, on: macBook))
        _ = state.handle(
            .seatApp(BundleID(rawValue: "com.apple.Terminal"), zone: 2, variant: 0, in: state.shownID(on: macBook)))
        _ = state.handle(.setBuildMode(false))
        expectInvariantsHold(state)
        #expect(state.windows.isEmpty)
        #expect(macBookVisible == Frame(x: 0, y: 33, width: 1_470, height: 857))
        return state
    }

    /// An observation of Terminal's windows `frames` by window id, in that order, on fixture A.
    private func terminalObservation(_ frames: [(UInt32, Frame)]) -> Observation {
        Fixtures.observation(
            displays: Fixtures.arrangementA,
            apps: [Fixtures.app(pid: 501, windows: frames.map { Fixtures.window($0.0, $0.1) })])
    }

    private let opening11 = Frame(x: 100, y: 100, width: 500, height: 350)
    private let opening12 = Frame(x: 150, y: 150, width: 500, height: 350)

    @Test(arguments: [
        (
            AccordionDirection.vertical, Frame(x: 735, y: 33, width: 735, height: 827),
            Frame(x: 735, y: 63, width: 735, height: 827)
        ),
        (
            AccordionDirection.horizontal, Frame(x: 735, y: 33, width: 705, height: 857),
            Frame(x: 765, y: 33, width: 705, height: 857)
        ),
    ])
    func `two windows of a seated app admitted in one observation both take their places in the completed stack`(
        direction: AccordionDirection, first: Frame, second: Frame
    ) throws {
        var state = try seatedTerminalDesk(direction)
        let zone2 = try zones(state)[1].id

        let effects = state.handle(.observed(terminalObservation([(11, opening11), (12, opening12)])))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .restore(window: key(1), binding: terminal(11), frame: first),
                .restore(window: key(2), binding: terminal(12), frame: second),
            ])
        #expect(state.windows[key(1)]?.visibility == .shown(frame: first))
        #expect(state.windows[key(2)]?.visibility == .shown(frame: second))
        #expect(state.windows[key(1)]?.unansweredRestore == first)
        #expect(state.windows[key(2)]?.unansweredRestore == second)
        let placements = try #require(state.shownWorkspace(on: macBook)?.arrangements[state.currentConfiguration])
            .placements.values
        #expect(placements.filter { $0 == .zone(id: zone2, display: macBook) }.count == 2)

        let landed = state.handle(.observed(observation(of: state)))

        expectInvariantsHold(state)
        #expect(restores(landed).isEmpty)
        #expect(state.windows[key(1)]?.visibility == .shown(frame: first))
        #expect(state.windows[key(2)]?.visibility == .shown(frame: second))
    }

    @Test func `two windows admitted in separate observations end where two admitted together do`() throws {
        var batched = try seatedTerminalDesk(.vertical)
        _ = batched.handle(.observed(terminalObservation([(11, opening11), (12, opening12)])))
        var separate = try seatedTerminalDesk(.vertical)

        let alone = separate.handle(.observed(terminalObservation([(11, opening11)])))

        expectInvariantsHold(separate)
        #expect(alone == [.restore(window: key(1), binding: terminal(11), frame: rightHalf)])

        let joined = separate.handle(.observed(terminalObservation([(11, rightHalf), (12, opening12)])))

        expectInvariantsHold(separate)
        #expect(restores(joined) == [key(1): stacked(0, of: 2), key(2): stacked(1, of: 2)])
        #expect(separate.windows.mapValues(\.visibility) == batched.windows.mapValues(\.visibility))
    }

    @Test func `two windows admitted together in an unmarked zone both fill it`() throws {
        var state = try seatedTerminalDesk(nil)

        let effects = state.handle(.observed(terminalObservation([(11, opening11), (12, opening12)])))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .restore(window: key(1), binding: terminal(11), frame: rightHalf),
                .restore(window: key(2), binding: terminal(12), frame: rightHalf),
            ])
    }

    // MARK: - Leaving

    @Test func `a window closing leaves the other two laid out at count 2`() throws {
        var state = try markedDesk(third: true)

        let effects = state.handle(.observed(observation(of: state, without: [13])))

        expectInvariantsHold(state)
        #expect(restores(effects) == [key(1): stacked(0, of: 2), key(2): stacked(1, of: 2)])
    }

    @Test func `a window sent away with ⌃⌥⌘⇧ and a digit leaves the other two laid out before the focus`() throws {
        var state = try markedDesk(third: true)
        _ = state.handle(.activated(pid: 501, focusedWindow: 13))

        let effects = state.handle(.sendFrontWindow(toNumber: 2))

        expectInvariantsHold(state)
        #expect(state.shownWorkspace(on: external)?.members.values.contains { $0.window == key(3) } == true)
        #expect(restores(effects)[key(1)] == stacked(0, of: 2))
        #expect(restores(effects)[key(2)] == stacked(1, of: 2))
        #expect(restoresComeFirst(effects))
    }

    @Test func `a window dropped free with ⇧ leaves the other two laid out at count 2`() throws {
        var state = try markedDesk(third: true)

        let effects = drop(&state, 13, to: CGPoint(x: 900, y: 150), shift: true)

        guard
            case .free? = state.shownWorkspace(on: macBook)?.arrangements[state.currentConfiguration]?.placements[
                MemberID(rawValue: 3)]
        else {
            Issue.record("window 13 is not free")
            return
        }
        #expect(restores(effects)[key(1)] == stacked(0, of: 2))
        #expect(restores(effects)[key(2)] == stacked(1, of: 2))
    }

    @Test func `a minimized window leaves the stack and takes its place again when it comes back`() throws {
        var state = try markedDesk(third: true)

        let minimized = state.handle(.observed(observation(of: state, minimized: [13])))

        expectInvariantsHold(state)
        #expect(state.windows[key(3)]?.isLeftAlone == true)
        #expect(restores(minimized) == [key(1): stacked(0, of: 2), key(2): stacked(1, of: 2)])

        let back = state.handle(.observed(observation(of: state, frames: [13: stacked(2, of: 3)])))

        expectInvariantsHold(state)
        #expect(state.windows[key(3)]?.isLeftAlone == false)
        #expect(restores(back) == [key(1): stacked(0, of: 3), key(2): stacked(1, of: 3), key(3): stacked(2, of: 3)])
    }

    @Test func `a sibling closing during a drag of another window of the stack leaves the held window to its drop`()
        throws
    {
        var state = try markedDesk(third: true)
        let start = stacked(0, of: 3)
        let titleBar = CGPoint(x: start.x + 50, y: start.y + 10)
        _ = state.handle(.pointer(.down(location: titleBar, window: Fixtures.listed(11, pid: 501, bounds: start))))
        let moved = Frame(x: start.x - 200, y: start.y + 100, width: start.width, height: start.height)
        _ = state.handle(
            .pointer(.dragged(location: CGPoint(x: titleBar.x - 200, y: titleBar.y + 100), frame: moved)))
        #expect(state.drag.grab?.window == key(1))

        let effects = state.handle(
            .observed(observation(of: state, without: [13], frames: [11: moved], isLeftMouseDown: true)))

        expectInvariantsHold(state)
        #expect(restores(effects) == [key(2): stacked(1, of: 2)])
    }

    // MARK: - Displays

    /// Fixture A with an empty Workspace 1 on the MacBook and Notes' windows
    /// 21 and 22 (keys 1 and 2) in zone 1 of Full, marked horizontal, in
    /// Workspace 2 on the AW2724HF, which a new workspace then hides.
    private func hiddenHorizontalStack() throws -> WorkspaceState {
        var state = Fixtures.launchedState(
            displays: Fixtures.arrangementA,
            apps: [
                Fixtures.app(
                    pid: 502, bundleID: "com.apple.Notes",
                    windows: [
                        Fixtures.window(21, Frame(x: -142, y: -950, width: 960, height: 630)),
                        Fixtures.window(22, Frame(x: -100, y: -900, width: 960, height: 630)),
                    ])
            ])
        TwoDisplayDesk.focus(external, in: &state)
        _ = state.handle(.setBuildMode(true))
        let full = try #require(BuiltInTemplates.all.first { $0.name == "Full" })
        _ = state.handle(.chooseTemplate(full, on: external))
        _ = state.handle(.activated(pid: 502, focusedWindow: 21))
        _ = state.handle(.putFrontWindowInZone(1))
        _ = state.handle(.activated(pid: 502, focusedWindow: 22))
        _ = state.handle(.putFrontWindowInZone(1))
        let marked = state.handle(.setAccordion(.horizontal, zone: try zones(state, on: external)[0].id, on: external))
        #expect(restores(marked).count == 2)
        _ = state.handle(.setBuildMode(false))
        _ = state.handle(.newWorkspace)
        let spare = try #require(state.namePrompt)
        _ = state.handle(.rename(spare, to: "Spare"))
        _ = state.handle(.setBuildMode(false))
        expectInvariantsHold(state)
        #expect(state.windows.values.allSatisfy { if case .parked = $0.visibility { true } else { false } })
        return state
    }

    @Test
    func
        `a hidden accordion stack switched onto the AW2724HF is laid out there, and after an unplug on the MacBook once the button is up`()
        throws
    {
        var state = try hiddenHorizontalStack()
        let notes = { (windowID: UInt32) in LiveBinding(pid: 502, processStart: 5_020, windowID: windowID) }
        let onTheExternal = [
            Frame(x: externalVisible.x, y: externalVisible.y, width: 1_890, height: externalVisible.height),
            Frame(x: externalVisible.x + 30, y: externalVisible.y, width: 1_890, height: externalVisible.height),
        ]

        let switched = state.handle(.switchToNumber(2, display: external))

        expectInvariantsHold(state)
        #expect(restores(switched) == [key(1): onTheExternal[0], key(2): onTheExternal[1]])
        #expect(restoresComeFirst(switched))
        #expect(switched.contains(.focus(window: key(2), binding: notes(22))))

        let macBookOnly = [Fixtures.arrangementA[0]]
        let landed: [UInt32: Frame] = [
            21: Frame(x: 100, y: 100, width: 960, height: 630), 22: Frame(x: 130, y: 100, width: 960, height: 630),
        ]
        let unplugged = state.handle(
            .observed(observation(of: state, displays: macBookOnly, frames: landed, isLeftMouseDown: true)))

        #expect(restores(unplugged).isEmpty)
        #expect(state.isDeskReassertPending)

        let settled = state.handle(.observed(observation(of: state, displays: macBookOnly, frames: landed)))

        expectInvariantsHold(state)
        let onTheMacBook = [
            Frame(x: 0, y: 33, width: 1_440, height: 857), Frame(x: 30, y: 33, width: 1_440, height: 857),
        ]
        #expect(restores(settled) == [key(1): onTheMacBook[0], key(2): onTheMacBook[1]])
    }

    // MARK: - Templates and variants

    @Test func `choosing Halves replaces the marks and restores the windows to plain zone frames`() throws {
        var state = try markedDesk()
        _ = state.handle(.setBuildMode(true))
        let halves = try #require(BuiltInTemplates.all.first { $0.name == "Halves" })

        let effects = state.handle(.chooseTemplate(halves, on: macBook))

        expectInvariantsHold(state)
        #expect(try zones(state).map(\.accordion) == [nil, nil])
        #expect(restores(effects) == [key(1): rightHalf, key(2): rightHalf, key(4): leftHalf])
    }

    @Test func `choosing a template of yours with a vertical zone 2 marks it and lays its windows out`() throws {
        var state = try desk()
        _ = state.handle(.setBuildMode(true))
        let codeStack = Template(
            name: "Code stack", zones: [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)],
            accordions: [TemplateAccordion(zone: 2, direction: .vertical)])

        let effects = state.handle(.chooseTemplate(codeStack, on: macBook))

        expectInvariantsHold(state)
        #expect(try zones(state).map(\.accordion) == [nil, .vertical])
        #expect(restores(effects) == [key(1): stacked(0, of: 2), key(2): stacked(1, of: 2), key(4): leftHalf])
    }

    @Test func `a variant keeps the mark: ⌃⌥⌘L to a variant without it and back restores the mark and the frames`()
        throws
    {
        var state = try markedDesk()
        _ = state.handle(.setBuildMode(true))
        _ = state.handle(.addVariant(named: "plain", on: macBook))
        let zone2 = try zones(state)[1].id
        _ = state.handle(.setAccordion(nil, zone: zone2, on: macBook))
        _ = state.handle(.setBuildMode(false))
        #expect(state.workspaces[0].activeVariant == 1)
        #expect(try zones(state)[1].accordion == nil)

        let back = state.handle(.cycleVariant)

        expectInvariantsHold(state)
        #expect(state.workspaces[0].activeVariant == 0)
        #expect(try zones(state)[1].accordion == .vertical)
        #expect(restores(back)[key(1)] == stacked(0, of: 2))
        #expect(restores(back)[key(2)] == stacked(1, of: 2))

        let plain = state.handle(.cycleVariant)

        expectInvariantsHold(state)
        #expect(restores(plain)[key(1)] == rightHalf)
        #expect(restores(plain)[key(2)] == rightHalf)
    }

    @Test func `the variant definitions list a variant's marks, and a hand-edited mark is applied at launch`() throws {
        let state = try markedDesk()
        let definitions = state.variantDefinitions

        #expect(definitions[1]?.first?.accordions == [TemplateAccordion(zone: 2, direction: .vertical)])

        let persisted = try RuntimeStateCodec.decode(RuntimeStateCodec.encode(state))
        var edited = definitions
        edited[1]?[0].accordions = [TemplateAccordion(zone: 1, direction: .horizontal)]
        var relaunched = WorkspaceState()
        _ = relaunched.handle(
            .launched(
                persisted: persisted, observation: observation(of: state), bootSession: Fixtures.bootSession,
                variants: edited))

        expectInvariantsHold(relaunched)
        #expect(try zones(relaunched).map(\.accordion) == [.horizontal, nil])
    }

    // MARK: - The padding

    @Test func `a new padding after the launch lays out every shown accordion stack again and nothing else`() throws {
        var state = try markedDesk()

        let effects = state.handle(.setAccordionPadding(20))

        expectInvariantsHold(state)
        #expect(state.accordionPadding == 20)
        #expect(
            effects == [
                .restore(window: key(1), binding: terminal(11), frame: stacked(0, of: 2, padding: 20)),
                .restore(window: key(2), binding: terminal(12), frame: stacked(1, of: 2, padding: 20)),
            ])
    }

    @Test(arguments: [-1, Double.infinity, -Double.infinity, Double.nan])
    func `a negative or non-finite padding changes nothing`(points: Double) throws {
        var state = try markedDesk()
        let before = state

        #expect(state.handle(.setAccordionPadding(points)) == [])
        #expect(state == before)
    }

    @Test func `a padding sent before the launch is kept through a first launch and a relaunch`() throws {
        var state = WorkspaceState()

        #expect(state.handle(.setAccordionPadding(20)) == [])
        #expect(state.accordionPadding == 20)
        _ = state.handle(Fixtures.firstLaunch(displays: Fixtures.arrangementA))
        #expect(state.isLaunched)
        #expect(state.accordionPadding == 20)

        let persisted = try RuntimeStateCodec.decode(RuntimeStateCodec.encode(state))
        #expect(persisted.accordionPadding == AccordionPadding.defaultPoints)
        var relaunched = WorkspaceState()
        _ = relaunched.handle(.setAccordionPadding(20))
        _ = relaunched.handle(
            .launched(
                persisted: persisted, observation: Observation(displays: Fixtures.arrangementA, apps: []),
                bootSession: Fixtures.bootSession))
        #expect(relaunched.accordionPadding == 20)
    }

    @Test func `a relaunch keeps the vertical mark and restores the stack to its accordion frames`() throws {
        let state = try markedDesk()
        let persisted = try RuntimeStateCodec.decode(RuntimeStateCodec.encode(state))
        var relaunched = WorkspaceState()
        _ = relaunched.handle(.setAccordionPadding(AccordionPadding.defaultPoints))

        let effects = relaunched.handle(
            .launched(persisted: persisted, observation: observation(of: state), bootSession: Fixtures.bootSession))

        expectInvariantsHold(relaunched)
        #expect(try zones(relaunched)[1].accordion == .vertical)
        #expect(restores(effects)[key(1)] == stacked(0, of: 2))
        #expect(restores(effects)[key(2)] == stacked(1, of: 2))
        #expect(restores(effects)[key(4)] == nil)
        #expect(restoresComeFirst(effects))
    }
}
