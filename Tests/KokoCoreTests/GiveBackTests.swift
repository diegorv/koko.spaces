import Foundation
import KokoCore
import Testing

/// A window that filled a place and is gone while its process runs, inside
/// that process's restore burst, gives the place back; a window of the same
/// process that joined elsewhere in the burst then moves into it once
/// (`.scratch/apps-come-back/spec.md`, "Give-back", "The fill gate").
struct GiveBackTests {
    private let chromeID = "com.google.Chrome"
    private var chrome: BundleID { BundleID(rawValue: chromeID) }
    private let main = Fixtures.mainDisplay
    /// The halves of the main display's visible frame.
    private let leftHalf = Frame(x: 0, y: 33, width: 756, height: 949)
    private let rightHalf = Frame(x: 756, y: 33, width: 756, height: 949)
    /// The size of `leftHalf`, at another position.
    private let placeSized = Frame(x: 300, y: 33, width: 756, height: 949)
    /// Chrome's profile picker.
    private let pickerFrame = Frame(x: 244, y: 80, width: 1024, height: 822)
    private let quitTime = Duration.seconds(100)

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }
    private func member(_ rawValue: Int) -> MemberID { MemberID(rawValue: rawValue) }
    private func workspace(_ rawValue: Int) -> WorkspaceID { WorkspaceID(rawValue: rawValue) }
    private func at(_ seconds: Int) -> Duration { .seconds(seconds) }

    /// Chrome as pid `pid`, its start `pid × 10`.
    private func chromeApp(_ windows: [WindowCandidate], pid: Int32 = 701) -> ObservedApp {
        Fixtures.app(pid: pid, bundleID: chromeID, windows: windows, name: "Chrome")
    }

    private func observe(_ state: inout WorkspaceState, _ apps: [ObservedApp], at time: Duration) -> [Effect] {
        let effects = state.handle(.observed(Fixtures.observation(apps: apps, time: time)))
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

    private func windowKey(of windowID: UInt32, in state: WorkspaceState) throws -> WindowKey {
        try #require(state.windows.values.first { $0.binding.windowID == windowID }?.key)
    }

    /// A window's workspace and member id.
    private struct Membership: Equatable {
        let workspace: WorkspaceID
        let member: MemberID

        init(_ workspace: WorkspaceID, _ member: MemberID) {
            self.workspace = workspace
            self.member = member
        }
    }

    /// The workspace that has the window `windowID` as a member, and its member id.
    private func membership(of windowID: UInt32, in state: WorkspaceState) -> Membership? {
        guard let key = state.windows.values.first(where: { $0.binding.windowID == windowID })?.key else {
            return nil
        }
        for workspace in state.workspaces {
            if let member = workspace.members.values.first(where: { $0.window == key }) {
                return Membership(workspace.id, member.id)
            }
        }
        return nil
    }

    private func arrangement(_ state: WorkspaceState, _ id: WorkspaceID) -> Arrangement? {
        state.workspaces.first { $0.id == id }?.arrangements[state.currentConfiguration]
    }

    /// The tracked window `windowID` as the next observation lists it: at
    /// its shown frame, or at its park point on the main display.
    private func seen(_ windowID: UInt32, in state: WorkspaceState) throws -> WindowCandidate {
        let window = try #require(state.windows.values.first { $0.binding.windowID == windowID })
        switch window.visibility {
        case .shown(let frame):
            return Fixtures.window(windowID, frame)
        case .parked(let lastShown):
            let point = ParkingGeometry.parkPoint(
                in: main.visibleFrame, of: main.frame,
                corner: ParkingGeometry.corner(for: main.frame, among: [main.frame]), app: chrome,
                width: lastShown.width)
            return Fixtures.window(
                windowID, Frame(x: point.x, y: point.y, width: lastShown.width, height: lastShown.height))
        }
    }

    // MARK: - The desk

    /// Workspaces 1, 2 and 3 (ids 1, 2, 3) on the main display, workspace
    /// `shown` shown. Workspace `chromeIn` lays out Halves (zones 1 and 2,
    /// seating `seats`) and holds Chrome's windows: window 61 (key and
    /// member 1) in zone 1 and window 62 (key and member 2) in zone 2, each
    /// of the pid `windows` gives it, shown when `chromeIn` is shown and
    /// parked otherwise.
    private func desk(
        _ windows: [(id: UInt32, pid: Int32)] = [(61, 601)], in chromeIn: Int = 1, shown: Int = 1,
        seats: [ZoneID: [BundleID]] = [:]
    ) -> WorkspaceState {
        let configuration = DisplayConfigurationID(displays: [main.id])
        let halves = ZoneLayout(zones: [
            Zone(id: ZoneID(rawValue: 1), rect: ZoneRect(0, 0, 0.5, 1)),
            Zone(id: ZoneID(rawValue: 2), rect: ZoneRect(0.5, 0, 0.5, 1)),
        ])
        var members: [MemberID: Member] = [:]
        var placements: [MemberID: Placement] = [:]
        var tracked: [WindowKey: TrackedWindow] = [:]
        for window in windows {
            let id = Int(window.id) - 60
            members[member(id)] = Member(id: member(id), app: chrome, window: key(id), fingerprint: nil)
            placements[member(id)] = .zone(id: ZoneID(rawValue: id), display: main.id)
            let frame = id == 1 ? leftHalf : rightHalf
            tracked[key(id)] = TrackedWindow(
                key: key(id),
                binding: LiveBinding(pid: window.pid, processStart: Double(window.pid) * 10, windowID: window.id),
                fingerprint: Fingerprint(app: chrome, title: "Docs \(id)"), display: main.id,
                visibility: chromeIn == shown ? .shown(frame: frame) : .parked(lastShown: frame), isLeftAlone: false)
        }
        var state = WorkspaceState()
        state.bootSession = Fixtures.bootSession
        state.displays = [main]
        state.workspaces = (1...3).map { number in
            let isChrome = number == chromeIn
            return Workspace(
                id: workspace(number), number: number, name: "Workspace \(number)",
                members: isChrome ? members : [:],
                arrangements: [
                    configuration: Arrangement(
                        zoneLayout: isChrome ? halves : nil, placements: isChrome ? placements : [:],
                        seats: isChrome ? seats : [:])
                ])
        }
        state.desk = Desk(shown: [main.id: workspace(shown)], view: .normal)
        state.windows = tracked
        for _ in 1...3 { _ = state.nextIDs.mintWorkspaceID() }
        for _ in windows {
            _ = state.nextIDs.mintMemberID()
            _ = state.nextIDs.mintWindowKey()
        }
        _ = state.nextIDs.mintZoneID()
        _ = state.nextIDs.mintZoneID()
        expectInvariantsHold(state)
        return state
    }

    /// `desk(…)` after Chrome 601 quit, seen at `quitTime`.
    private func quit(
        _ windows: [(id: UInt32, pid: Int32)] = [(61, 601)], in chromeIn: Int = 1, shown: Int = 1,
        seats: [ZoneID: [BundleID]] = [:]
    ) throws -> WorkspaceState {
        var state = desk(windows, in: chromeIn, shown: shown, seats: seats)
        let others = windows.filter { $0.pid != 601 }
        let running = Dictionary(grouping: others, by: \.pid).map { pid, windows in
            chromeApp(windows.map { Fixtures.window($0.id, rightHalf) }, pid: pid)
        }
        _ = observe(&state, running, at: quitTime)
        try #require(state.waitingPlaces.contains { $0.pid == 601 })
        return state
    }

    // MARK: - Give-back

    @Test func `a lone first window that fills the only place and is gone 2 s later gives the place back as it was`()
        throws
    {
        var state = try quit()
        let place = try #require(state.waitingPlaces.first)
        let validUntil = try #require(state.placeClock.validUntil[member(1)])
        let remembered = try #require(arrangement(state, workspace(1))?.remembered)
        #expect(remembered[member(1)] != nil)

        _ = observe(&state, [chromeApp([Fixtures.window(71, pickerFrame)])], at: at(101))
        #expect(membership(of: 71, in: state) == Membership(workspace(1), member(1)))
        run(&state, .activated(pid: 701, focusedWindow: 71))
        #expect(state.focusHistory.contains(member(1)))

        _ = observe(&state, [chromeApp([])], at: at(103))

        #expect(state.waitingPlaces == [place])
        #expect(state.waitingPlaces.first?.isProvisional == false)
        #expect(state.placeClock.validUntil == [member(1): validUntil])
        #expect(state.placeClock.closedAt.isEmpty)
        #expect(state.placeClock.filled.isEmpty)
        #expect(arrangement(state, workspace(1))?.remembered == remembered)
        #expect(arrangement(state, workspace(1))?.placements[member(1)] == nil)
        #expect(state.windows.isEmpty)
        #expect(state.workspaces.allSatisfy { $0.members.isEmpty && $0.lastFocused == nil })
        #expect(!state.focusHistory.contains(member(1)))
    }

    @Test func `after the give-back a window of the same new process fills the place, its zone included`() throws {
        var state = try quit()
        _ = observe(&state, [chromeApp([Fixtures.window(71, pickerFrame)])], at: at(101))
        _ = observe(&state, [chromeApp([])], at: at(103))

        let effects = observe(&state, [chromeApp([Fixtures.window(72, placeSized)])], at: at(105))

        let restored = try windowKey(of: 72, in: state)
        #expect(membership(of: 72, in: state) == Membership(workspace(1), member(1)))
        #expect(
            arrangement(state, workspace(1))?.placements[member(1)] == .zone(id: ZoneID(rawValue: 1), display: main.id))
        #expect(state.windows[restored]?.visibility == .shown(frame: leftHalf))
        #expect(state.waitingPlaces.isEmpty)
        #expect(announces(effects) == ["Chrome → Workspace 1"])
    }

    /// TextEdit's Open panel and ⌘N, as in `SeatsTests`' launch panel, but
    /// inside the place's validity: the panel fills the place first.
    @Test(arguments: [true, false])
    func `a seated app's launch panel that fills the place and closes leaves the document window in the place`(
        inOneScan: Bool
    ) throws {
        let panelFrame = Frame(x: 600, y: 200, width: 800, height: 500)
        let documentFrame = Frame(x: 146, y: 71, width: 586, height: 488)
        var state = try quit(seats: [ZoneID(rawValue: 1): [chrome]])
        _ = observe(&state, [chromeApp([Fixtures.window(71, panelFrame)])], at: at(101))
        #expect(membership(of: 71, in: state)?.member == member(1))
        if !inOneScan { _ = observe(&state, [chromeApp([])], at: at(102)) }

        let effects = observe(&state, [chromeApp([Fixtures.window(72, documentFrame)])], at: at(103))

        let document = try windowKey(of: 72, in: state)
        #expect(state.windows.keys.sorted { $0.rawValue < $1.rawValue } == [document])
        #expect(membership(of: 72, in: state) == Membership(workspace(1), member(1)))
        #expect(
            arrangement(state, workspace(1))?.placements[member(1)] == .zone(id: ZoneID(rawValue: 1), display: main.id))
        #expect(state.windows[document]?.visibility == .shown(frame: leftHalf))
        let binding = try #require(state.windows[document]).binding
        #expect(effects.contains(.restore(window: document, binding: binding, frame: leftHalf)))
        #expect(state.waitingPlaces.isEmpty)
    }

    @Test func `a window filled at koko's launch and gone inside its process's burst gives the place back`() throws {
        let persisted = desk()
        var state = WorkspaceState()
        let launchTime = at(1_000)
        run(
            &state,
            .launched(
                persisted: persisted,
                observation: Fixtures.observation(
                    apps: [chromeApp([Fixtures.window(71, pickerFrame)])], time: launchTime),
                bootSession: BootSessionID(rawValue: 1_763_424_000_000_000)))
        #expect(membership(of: 71, in: state)?.member == member(1))

        _ = observe(&state, [chromeApp([])], at: launchTime + .seconds(2))

        let place = try #require(state.waitingPlaces.first)
        #expect(state.waitingPlaces.count == 1)
        #expect(place.member == member(1))
        #expect(place.pid == 601)
        #expect(place.processStart == 6_010)
        #expect(place.frame == leftHalf)
        #expect(place.title == "Docs 1")
        #expect(!place.isProvisional)
        #expect(state.placeClock.validUntil[member(1)] == launchTime + .seconds(600))
        #expect(state.windows.isEmpty)
    }

    // MARK: - Capture, not give-back

    @Test func `a filled window sent to another workspace and gone while its process runs leaves a provisional place`()
        throws
    {
        var state = try quit()
        _ = observe(&state, [chromeApp([Fixtures.window(71, pickerFrame)])], at: at(101))
        run(&state, .sendWindow(try windowKey(of: 71, in: state), to: workspace(2)))
        #expect(membership(of: 71, in: state)?.workspace == workspace(2))

        _ = observe(&state, [chromeApp([])], at: at(103))

        let place = try #require(state.waitingPlaces.first)
        #expect(state.waitingPlaces.count == 1)
        #expect(place.isProvisional)
        #expect(place.workspace == workspace(2))
        #expect(place.pid == 701)
    }

    @Test
    func `a window filled before a koko relaunch and gone after it while its process runs leaves a provisional place`()
        throws
    {
        var running = try quit()
        _ = observe(&running, [chromeApp([Fixtures.window(71, pickerFrame)])], at: at(101))
        let picker = try seen(71, in: running)
        let persisted = try RuntimeStateCodec.decode(RuntimeStateCodec.encode(running))
        var state = WorkspaceState()
        run(
            &state,
            .launched(
                persisted: persisted, observation: Fixtures.observation(apps: [chromeApp([picker])], time: .zero),
                bootSession: Fixtures.bootSession))
        #expect(membership(of: 71, in: state)?.member == member(1))

        _ = observe(&state, [chromeApp([])], at: at(2))

        let place = try #require(state.waitingPlaces.first)
        #expect(state.waitingPlaces.count == 1)
        #expect(place.isProvisional)
        #expect(place.pid == 701)
    }

    @Test func `a filled window whose process ended leaves a waiting place of that process`() throws {
        var state = try quit()
        _ = observe(&state, [chromeApp([Fixtures.window(71, pickerFrame)])], at: at(101))

        _ = observe(&state, [], at: at(103))

        let place = try #require(state.waitingPlaces.first)
        #expect(state.waitingPlaces.count == 1)
        #expect(!place.isProvisional)
        #expect(place.pid == 701)
        #expect(state.placeClock.validUntil[place.member] == at(703))
    }

    // MARK: - The burst stays open while a filled window lives

    @Test(arguments: [(61, true), (66, false)])
    func `a filled window gone at 55 s keeps the burst open until 65 s`(arrival: Int, fills: Bool) throws {
        var state = try quit()
        _ = observe(&state, [chromeApp([Fixtures.window(71, pickerFrame)])], at: at(101))
        _ = observe(&state, [chromeApp([])], at: at(156))
        #expect(state.waitingPlaces.map(\.pid) == [601])

        _ = observe(&state, [chromeApp([Fixtures.window(72, placeSized)])], at: at(101 + arrival))

        #expect((membership(of: 72, in: state)?.member == member(1)) == fills)
        #expect(state.waitingPlaces.isEmpty == fills)
    }

    @Test func `a filled window holds the burst open only until its place's validity passes`() throws {
        // Chrome 601's window quits at 100 s, valid until 700 s, and Chrome
        // 701's window fills it in the same observation; Chrome 602's window
        // quits at 400 s, valid until 1 000 s.
        var state = desk([(61, 601), (62, 602)])
        _ = observe(
            &state,
            [chromeApp([Fixtures.window(62, rightHalf)], pid: 602), chromeApp([Fixtures.window(71, pickerFrame)])],
            at: quitTime)
        #expect(membership(of: 71, in: state)?.member == member(1))
        var picker = try seen(71, in: state)
        _ = observe(&state, [chromeApp([picker])], at: at(400))
        #expect(state.waitingPlaces.map(\.member) == [member(2)])
        picker = try seen(71, in: state)

        _ = observe(&state, [chromeApp([picker, Fixtures.window(73, placeSized)])], at: at(701))

        #expect(state.waitingPlaces.map(\.member) == [member(2)])
        #expect(membership(of: 73, in: state)?.workspace == workspace(1))
        #expect(membership(of: 73, in: state)?.member != member(2))

        _ = observe(&state, [chromeApp([try seen(73, in: state)])], at: at(800))

        let place = try #require(state.waitingPlaces.first { $0.member == member(1) })
        #expect(place.isProvisional)
        #expect(place.pid == 701)

        // Its departure came after its validity, so it does not reopen the burst.
        _ = observe(&state, [chromeApp([try seen(73, in: state), Fixtures.window(74, rightHalf)])], at: at(805))

        #expect(state.waitingPlaces.contains { $0.member == member(2) && !$0.isProvisional })
        #expect(membership(of: 74, in: state)?.member != member(2))
    }

    @Test func `while a filled picker lives, past 60 s, a new window of its process fills a second place`() throws {
        var state = try quit([(61, 601), (62, 601)])
        _ = observe(&state, [chromeApp([Fixtures.window(71, pickerFrame)])], at: at(101))
        #expect(membership(of: 71, in: state)?.member == member(1))

        _ = observe(
            &state,
            [chromeApp([try seen(71, in: state), Fixtures.window(72, Frame(x: 50, y: 50, width: 500, height: 400))])],
            at: at(171))

        #expect(membership(of: 72, in: state)?.member == member(2))
        #expect(state.waitingPlaces.isEmpty)
    }

    // MARK: - The profile picker and the extended give-back

    /// Chrome quit with window 61 in zone 1 of hidden workspace 3, a quiet
    /// rule Chrome → `ruleTo` (workspace 1 by default, hidden too, workspace
    /// 2 shown), Chrome 701 seen at 101 s with no window, and its 1024 × 822
    /// picker (window 71) filling the place at 102 s, parked.
    private func pickerFilled(_ windows: [(id: UInt32, pid: Int32)] = [(61, 601)], ruleTo: Int = 1) throws
        -> WorkspaceState
    {
        var state = try quit(windows, in: 3, shown: 2)
        run(&state, .appRulesChanged(rules: [AppRule(app: chrome, workspace: ruleTo, switch: false)]))
        _ = observe(&state, [chromeApp([])], at: at(101))
        _ = observe(&state, [chromeApp([Fixtures.window(71, pickerFrame)])], at: at(102))
        #expect(membership(of: 71, in: state) == Membership(workspace(3), member(1)))
        let picker = try windowKey(of: 71, in: state)
        #expect(state.windows[picker]?.visibility == .parked(lastShown: pickerFrame))
        return state
    }

    @Test func `the restored window that a living picker left to the rule moves into the place the picker gives back`()
        throws
    {
        var state = try pickerFilled()
        _ = observe(&state, [chromeApp([try seen(71, in: state)])], at: at(191))

        _ = observe(&state, [chromeApp([try seen(71, in: state), Fixtures.window(72, placeSized)])], at: at(192))
        #expect(membership(of: 72, in: state)?.workspace == workspace(1))
        #expect(membership(of: 72, in: state)?.member != member(1))
        let restored = try windowKey(of: 72, in: state)
        #expect(state.windows[restored]?.visibility == .parked(lastShown: placeSized))

        let effects = observe(&state, [chromeApp([try seen(72, in: state)])], at: at(193))

        #expect(membership(of: 72, in: state) == Membership(workspace(3), member(1)))
        #expect(try windowKey(of: 72, in: state) == restored)
        #expect(
            arrangement(state, workspace(3))?.placements[member(1)] == .zone(id: ZoneID(rawValue: 1), display: main.id))
        #expect(state.windows[restored]?.visibility == .parked(lastShown: placeSized))
        #expect(state.workspaces[0].members.isEmpty)
        #expect(arrangement(state, workspace(1))?.placements.isEmpty == true)
        #expect(state.waitingPlaces.isEmpty)
        #expect(announces(effects) == ["Chrome → Workspace 3 (hidden)"])
        #expect(effects.allSatisfy { if case .focus = $0 { false } else { true } })
        #expect(state.desk.shown == [main.id: workspace(2)])

        // Past every arrival's gap: the moved window still holds the burst
        // open, so its departure gives the place back again.
        _ = observe(&state, [chromeApp([])], at: at(400))

        #expect(state.waitingPlaces.map(\.pid) == [601])
        #expect(state.waitingPlaces.first?.isProvisional == false)
    }

    @Test func `a picker that goes as the restored window arrives leaves the place to it, with no move`() throws {
        var state = try pickerFilled()
        _ = observe(&state, [chromeApp([try seen(71, in: state)])], at: at(191))

        let effects = observe(&state, [chromeApp([Fixtures.window(72, placeSized)])], at: at(192))

        #expect(membership(of: 72, in: state) == Membership(workspace(3), member(1)))
        #expect(state.workspaces[0].members.isEmpty)
        #expect(state.waitingPlaces.isEmpty)
        #expect(announces(effects) == ["Chrome → Workspace 3 (hidden)"])
    }

    @Test func `with two windows of the process that joined, the frame match moves before the size match`() throws {
        var state = try pickerFilled()
        _ = observe(&state, [chromeApp([try seen(71, in: state), Fixtures.window(72, placeSized)])], at: at(103))
        _ = observe(
            &state,
            [chromeApp([try seen(71, in: state), try seen(72, in: state), Fixtures.window(73, leftHalf)])],
            at: at(104))
        let sizeMatch = try #require(membership(of: 72, in: state))

        _ = observe(&state, [chromeApp([try seen(72, in: state), try seen(73, in: state)])], at: at(105))

        #expect(membership(of: 73, in: state) == Membership(workspace(3), member(1)))
        #expect(membership(of: 72, in: state) == sizeMatch)
        #expect(state.waitingPlaces.isEmpty)
    }

    /// After `pickerFilled`, `prepare` sets up the window that the returned
    /// place must not take, the picker goes at 110 s, and the place is
    /// waiting again with that window still where it was.
    private func expectNoMove(
        of windowID: UInt32, pid: Int32 = 701, in state: inout WorkspaceState,
        sourceLocation: SourceLocation = #_sourceLocation
    ) throws {
        let before = try #require(membership(of: windowID, in: state), sourceLocation: sourceLocation)
        let others = state.windows.values.filter { $0.binding.windowID != 71 }
        var apps: [Int32: [WindowCandidate]] = [701: []]
        for window in others {
            apps[window.binding.pid, default: []].append(try seen(window.binding.windowID, in: state))
        }

        _ = observe(&state, apps.map { chromeApp($0.value, pid: $0.key) }, at: at(110))

        #expect(state.waitingPlaces.map(\.member) == [member(1)], sourceLocation: sourceLocation)
        #expect(state.waitingPlaces.first?.pid == 601, sourceLocation: sourceLocation)
        #expect(membership(of: windowID, in: state) == before, sourceLocation: sourceLocation)
    }

    @Test func `a window of another process of the app does not move into the returned place`() throws {
        var state = try pickerFilled()
        _ = observe(
            &state,
            [chromeApp([try seen(71, in: state)]), chromeApp([Fixtures.window(81, placeSized)], pid: 801)],
            at: at(103))
        #expect(membership(of: 81, in: state)?.workspace == workspace(1))

        try expectNoMove(of: 81, in: &state)
    }

    /// Chrome restored its window 31 pt narrower than the zone it left
    /// (1889 × 939 for 1920 × 939, the owner's reboot on 2026-12-01).
    @Test func `a restored window whose size differs from the place's still moves into the returned place`() throws {
        var state = try pickerFilled()
        let narrower = Frame(x: 0, y: 33, width: 725, height: 949)
        _ = observe(&state, [chromeApp([try seen(71, in: state), Fixtures.window(72, narrower)])], at: at(103))
        #expect(membership(of: 72, in: state)?.workspace == workspace(1))

        let effects = observe(&state, [chromeApp([try seen(72, in: state)])], at: at(105))

        #expect(membership(of: 72, in: state) == Membership(workspace(3), member(1)))
        #expect(
            arrangement(state, workspace(3))?.placements[member(1)] == .zone(id: ZoneID(rawValue: 1), display: main.id))
        #expect(state.waitingPlaces.isEmpty)
        #expect(announces(effects) == ["Chrome → Workspace 3 (hidden)"])
    }

    /// The owner closes a restored window minutes after a ⌘N: the burst is
    /// still held open by the filled window, so the close gives the place
    /// back, but the ⌘N window is not the one the place waited for.
    @Test func `a window that joined minutes before the give-back and matches nothing stays where it is`() throws {
        var state = try quit(in: 3, shown: 2)
        _ = observe(&state, [chromeApp([Fixtures.window(71, placeSized)])], at: at(101))
        #expect(membership(of: 71, in: state) == Membership(workspace(3), member(1)))
        let elsewhere = Frame(x: 100, y: 100, width: 600, height: 400)
        _ = observe(&state, [chromeApp([try seen(71, in: state), Fixtures.window(72, elsewhere)])], at: at(400))
        let joined = try #require(membership(of: 72, in: state))
        #expect(joined.workspace == workspace(2))

        let effects = observe(&state, [chromeApp([try seen(72, in: state)])], at: at(500))

        #expect(membership(of: 72, in: state) == joined)
        #expect(state.windows[try windowKey(of: 72, in: state)]?.visibility == .shown(frame: elsewhere))
        #expect(state.waitingPlaces.map(\.member) == [member(1)])
        #expect(announces(effects).isEmpty)
    }

    @Test(arguments: [(113, true), (114, false)])
    func `a window that matches nothing moves into the returned place only up to 10 s after it arrived`(
        goneAt: Int, moves: Bool
    ) throws {
        var state = try pickerFilled()
        let elsewhere = Frame(x: 100, y: 100, width: 600, height: 400)
        _ = observe(&state, [chromeApp([try seen(71, in: state), Fixtures.window(72, elsewhere)])], at: at(103))
        let joined = try #require(membership(of: 72, in: state))

        _ = observe(&state, [chromeApp([try seen(72, in: state)])], at: at(goneAt))

        #expect(membership(of: 72, in: state) == (moves ? Membership(workspace(3), member(1)) : joined))
        #expect(state.waitingPlaces.isEmpty == moves)
    }

    @Test func `with a 3 s gap a window that matches nothing and arrived 4 s before the give-back stays`() throws {
        var state = try pickerFilled()
        run(&state, .setWaitingPlaceSettings(WaitingPlaceSettings(restoreBurstGapSeconds: 3)))
        let elsewhere = Frame(x: 100, y: 100, width: 600, height: 400)
        _ = observe(&state, [chromeApp([try seen(71, in: state), Fixtures.window(72, elsewhere)])], at: at(103))
        let joined = try #require(membership(of: 72, in: state))

        _ = observe(&state, [chromeApp([try seen(72, in: state)])], at: at(107))

        #expect(membership(of: 72, in: state) == joined)
        #expect(state.waitingPlaces.map(\.member) == [member(1)])
    }

    @Test func `of two windows of the process that joined, the size match moves before the one that matches nothing`()
        throws
    {
        var state = try pickerFilled()
        let elsewhere = Frame(x: 100, y: 100, width: 600, height: 400)
        _ = observe(&state, [chromeApp([try seen(71, in: state), Fixtures.window(72, elsewhere)])], at: at(103))
        _ = observe(
            &state,
            [chromeApp([try seen(71, in: state), try seen(72, in: state), Fixtures.window(73, placeSized)])],
            at: at(104))
        let unmatched = try #require(membership(of: 72, in: state))

        _ = observe(&state, [chromeApp([try seen(72, in: state), try seen(73, in: state)])], at: at(105))

        #expect(membership(of: 73, in: state) == Membership(workspace(3), member(1)))
        #expect(membership(of: 72, in: state) == unmatched)
    }

    @Test func `a window the owner sent to another workspace since it joined does not move into the returned place`()
        throws
    {
        var state = try pickerFilled()
        _ = observe(&state, [chromeApp([try seen(71, in: state), Fixtures.window(72, placeSized)])], at: at(103))
        run(&state, .sendWindow(try windowKey(of: 72, in: state), to: workspace(2)))
        #expect(membership(of: 72, in: state)?.workspace == workspace(2))

        try expectNoMove(of: 72, in: &state)
    }

    /// The rule sends Chrome to the places' own workspace, so only the
    /// once-only rule keeps the moved window out of the second place, whose
    /// size it matches.
    @Test func `a window that already moved once does not move into a second returned place`() throws {
        var state = try pickerFilled([(61, 601), (62, 601)], ruleTo: 3)
        _ = observe(
            &state, [chromeApp([try seen(71, in: state), Fixtures.window(73, pickerFrame)])], at: at(103))
        #expect(membership(of: 73, in: state) == Membership(workspace(3), member(2)))
        _ = observe(
            &state,
            [chromeApp([try seen(71, in: state), try seen(73, in: state), Fixtures.window(72, placeSized)])],
            at: at(104))
        _ = observe(&state, [chromeApp([try seen(73, in: state), try seen(72, in: state)])], at: at(105))
        #expect(membership(of: 72, in: state) == Membership(workspace(3), member(1)))

        _ = observe(&state, [chromeApp([try seen(72, in: state)])], at: at(106))

        #expect(membership(of: 72, in: state) == Membership(workspace(3), member(1)))
        #expect(state.waitingPlaces.map(\.member) == [member(2)])
    }

    @Test func `a window that joined before its process's burst does not move into the returned place`() throws {
        // At a first launch no burst starts: Chrome 701's window 81 joins
        // before its burst, which starts when its picker arrives.
        let docsFrame = Frame(x: 40, y: 60, width: 800, height: 500)
        let earlyFrame = Frame(x: 400, y: 200, width: 800, height: 500)
        var state = Fixtures.launchedState(apps: [
            chromeApp([Fixtures.window(61, docsFrame)], pid: 601), chromeApp([Fixtures.window(81, earlyFrame)]),
        ])
        _ = observe(&state, [chromeApp([Fixtures.window(81, earlyFrame)])], at: quitTime)
        #expect(state.waitingPlaces.map(\.member) == [member(1)])
        _ = observe(
            &state, [chromeApp([Fixtures.window(81, earlyFrame), Fixtures.window(71, pickerFrame)])], at: at(101))
        #expect(membership(of: 71, in: state)?.member == member(1))

        _ = observe(&state, [chromeApp([Fixtures.window(81, earlyFrame)])], at: at(103))

        #expect(state.waitingPlaces.map(\.member) == [member(1)])
        #expect(membership(of: 81, in: state)?.member == member(2))
    }

    @Test func `a window does not move into a returned place whose validity has passed`() throws {
        // The place is valid until 700 s; the picker fills it at 650 s and
        // holds the burst until then, and goes at 705 s, inside the burst.
        var state = try quit(in: 3, shown: 2)
        run(&state, .appRulesChanged(rules: [AppRule(app: chrome, workspace: 1, switch: false)]))
        _ = observe(&state, [chromeApp([])], at: at(649))
        _ = observe(&state, [chromeApp([Fixtures.window(71, pickerFrame)])], at: at(650))
        #expect(membership(of: 71, in: state) == Membership(workspace(3), member(1)))
        _ = observe(&state, [chromeApp([try seen(71, in: state), Fixtures.window(72, placeSized)])], at: at(698))
        let joined = try #require(membership(of: 72, in: state))
        #expect(joined.workspace == workspace(1))

        let effects = observe(&state, [chromeApp([try seen(72, in: state)])], at: at(705))

        #expect(membership(of: 72, in: state) == joined)
        #expect(announces(effects).allSatisfy { !$0.contains("Chrome →") })
    }

    @Test func `the joined windows kept for a move are only those of an open burst still tracked`() throws {
        var state = desk()
        let process = RestoreBursts.Key(pid: 601, processStart: 6_010)
        let elsewhere = Frame(x: 200, y: 200, width: 600, height: 400)
        _ = observe(
            &state, [chromeApp([Fixtures.window(61, leftHalf), Fixtures.window(81, elsewhere)], pid: 601)], at: at(100))
        #expect(state.restoreBursts.joined[process]?.keys.contains(try windowKey(of: 81, in: state)) == true)

        _ = observe(&state, [chromeApp([Fixtures.window(61, leftHalf)], pid: 601)], at: at(105))
        _ = observe(&state, [chromeApp([Fixtures.window(61, leftHalf)], pid: 601)], at: at(106))
        #expect(state.restoreBursts.joined[process] == nil)

        _ = observe(
            &state, [chromeApp([Fixtures.window(61, leftHalf), Fixtures.window(82, elsewhere)], pid: 601)], at: at(200))
        _ = observe(
            &state, [chromeApp([Fixtures.window(61, leftHalf), Fixtures.window(82, elsewhere)], pid: 601)], at: at(201))
        #expect(membership(of: 82, in: state) != nil)
        #expect(state.restoreBursts.joined[process] == nil)
    }

    // MARK: - Transient

    @Test func `the copy of the places filled in this run is not encoded and is no runtime state change`() throws {
        var state = try quit()
        _ = observe(&state, [chromeApp([Fixtures.window(71, pickerFrame)])], at: at(101))
        #expect(!state.placeClock.filled.isEmpty)
        var without = state
        without.placeClock.filled = [:]

        #expect(state.runtimeStateChange(to: without) == .none)
        #expect(without.runtimeStateChange(to: state) == .none)
        let json = String(decoding: try RuntimeStateCodec.encode(state), as: UTF8.self)
        #expect(!json.contains("filled"))
        #expect(try RuntimeStateCodec.decode(RuntimeStateCodec.encode(state)).placeClock.filled.isEmpty)
    }
}
