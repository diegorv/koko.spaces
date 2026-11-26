import CoreGraphics
import KokoCore
import Testing

/// A variant change and seats: each window the new variant does not
/// remember goes to its app's seat, and only an explicit gather
/// (`koko variant --gather`, the panel's Gather) takes a seated app's
/// window from a hidden workspace.
struct GatherTests {
    private let chromeFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let otherFrame = Frame(x: 600, y: 200, width: 800, height: 500)
    private let notesFrame = Frame(x: 100, y: 100, width: 600, height: 400)
    private let terminalFrame = Frame(x: 200, y: 150, width: 700, height: 450)
    /// The halves of the main display's visible frame.
    private let leftHalf = Frame(x: 0, y: 33, width: 756, height: 949)
    private let rightHalf = Frame(x: 756, y: 33, width: 756, height: 949)
    /// One point inside the bottom-right corner of the main display's visible frame.
    private let parkPoint = CGPoint(x: 1511, y: 981)
    private let main = Fixtures.mainDisplay.id
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)

    private let chrome = BundleID(rawValue: "com.google.Chrome")
    private let spotify = BundleID(rawValue: "com.spotify.client")

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }
    private func member(_ rawValue: Int) -> MemberID { MemberID(rawValue: rawValue) }
    private func binding(_ pid: Int32, _ windowID: UInt32) -> LiveBinding {
        LiveBinding(pid: pid, processStart: Double(pid) * 10, windowID: windowID)
    }

    private func chromeApp(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 601, bundleID: chrome.rawValue, windows: windows)
    }

    private func spotifyApp(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 801, bundleID: spotify.rawValue, windows: windows)
    }

    private func parked(_ frame: Frame) -> Frame {
        Frame(x: parkPoint.x, y: parkPoint.y, width: frame.width, height: frame.height)
    }

    private func arrangement(_ state: WorkspaceState, of workspace: WorkspaceID) -> Arrangement? {
        state.workspaces.first { $0.id == workspace }?.arrangements[state.currentConfiguration]
    }

    private func zones(_ state: WorkspaceState) throws -> [ZoneID] {
        try #require(arrangement(state, of: workspace1)?.zoneLayout).zones.map(\.id)
    }

    private func members(of workspace: WorkspaceID, in state: WorkspaceState) -> Set<MemberID> {
        Set(state.workspaces.first { $0.id == workspace }?.members.keys.map { $0 } ?? [])
    }

    private func names(_ effects: [Effect], _ window: WindowKey) -> Bool {
        effects.contains {
            switch $0 {
            case .restore(let key, _, _), .park(let key, _, _), .focus(let key, _): key == window
            case .activateKoko, .announce: false
            }
        }
    }

    private func observe(_ state: inout WorkspaceState, _ apps: [ObservedApp]) {
        _ = state.handle(.observed(Fixtures.observation(apps: apps)))
        expectInvariantsHold(state)
    }

    /// Adds workspace 2, empty and hidden, with workspace 1 shown again.
    private func addWorkspace2(_ state: inout WorkspaceState) {
        _ = state.handle(.newWorkspace)
        if let prompt = state.namePrompt { _ = state.handle(.rename(prompt, to: "")) }
        _ = state.handle(.setBuildMode(false))
        _ = state.handle(.switchTo(workspace1))
        expectInvariantsHold(state)
    }

    /// Focuses window `windowID` of `pid` and sends it to workspace 2.
    private func send(_ state: inout WorkspaceState, pid: Int32, window windowID: UInt32) {
        _ = state.handle(.activated(pid: pid, focusedWindow: windowID))
        _ = state.handle(.sendFrontWindow(toNumber: 2))
        expectInvariantsHold(state)
    }

    /// Workspace 1 in Halves with Chrome's window 61 (key and member 1)
    /// free, and Spotify's window 81 (key and member 2) sent to workspace 2,
    /// which is hidden; then build mode on the main display with "B", a copy
    /// of "Variant 1", added and active. "Variant 1" seats `seats`, by zone
    /// index.
    private func desk(seats: [Int: [BundleID]]) throws -> WorkspaceState {
        var state = Fixtures.launchedState(apps: [
            chromeApp([Fixtures.window(61, chromeFrame)]), spotifyApp([Fixtures.window(81, notesFrame)]),
        ])
        addWorkspace2(&state)
        send(&state, pid: 801, window: 81)
        _ = state.handle(.setBuildMode(true))
        _ = state.handle(.addVariant(named: "B", on: main))
        let zones = try zones(state)
        state.workspaces[0].variants[0].arrangements[state.currentConfiguration]?.seats = Dictionary(
            uniqueKeysWithValues: seats.map { (zones[$0.key], $0.value) })
        expectInvariantsHold(state)
        return state
    }

    @Test
    func
        `a variant change puts each window the new variant does not remember in its app's seat, and a remembered window keeps its zone`()
        throws
    {
        var state = Fixtures.launchedState(apps: [
            chromeApp([Fixtures.window(61, chromeFrame)]),
            Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, notesFrame)]),
        ])
        let (left, right) = (try zones(state)[0], try zones(state)[1])
        for (pid, window, zone): (Int32, UInt32, Int) in [(601, 61, 1), (502, 21, 2)] {
            _ = state.handle(.activated(pid: pid, focusedWindow: window))
            _ = state.handle(.putFrontWindowInZone(zone, seats: true))
        }
        _ = state.handle(.setBuildMode(true))
        _ = state.handle(.addVariant(named: "B", on: main))
        // In "B": Chrome's window 62 (key 3) opens in Chrome's seat, is put
        // in the right half, which seats Chrome there, and closes.
        let notes = Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, rightHalf)])
        observe(&state, [chromeApp([Fixtures.window(61, leftHalf), Fixtures.window(62, otherFrame)]), notes])
        _ = state.handle(.activated(pid: 601, focusedWindow: 62))
        _ = state.handle(.putFrontWindowInZone(2))
        observe(&state, [chromeApp([Fixtures.window(61, leftHalf)]), notes])
        #expect(arrangement(state, of: workspace1)?.seats == [right: [BundleID(rawValue: "com.apple.Notes"), chrome]])
        // Back in "Variant 1": Chrome's window 63 (key 4) opens in its seat
        // there, the left half, and Terminal's window 11 (key 5) opens free.
        _ = state.handle(.chooseVariant(0, on: main))
        observe(
            &state,
            [
                chromeApp([Fixtures.window(61, leftHalf), Fixtures.window(63, otherFrame)]), notes,
                Fixtures.app(pid: 501, windows: [Fixtures.window(11, terminalFrame)]),
            ])
        #expect(arrangement(state, of: workspace1)?.placements[member(4)] == .zone(id: left, display: main))

        let effects = state.handle(.chooseVariant(1, on: main))

        expectInvariantsHold(state)
        let placements = try #require(arrangement(state, of: workspace1)?.placements)
        #expect(placements[member(1)] == .zone(id: left, display: main))
        #expect(placements[member(2)] == .zone(id: right, display: main))
        #expect(placements[member(4)] == .zone(id: right, display: main))
        #expect(placements[member(5)] == .free(frame: terminalFrame, display: main))
        #expect(effects.contains(.restore(window: key(4), binding: binding(601, 63), frame: rightHalf)))
    }

    @Test
    func
        `a variant change alone gathers nothing; the gather then takes a seated app's parked window from a hidden workspace into its zone`()
        throws
    {
        var state = try desk(seats: [0: [spotify]])
        #expect(members(of: workspace2, in: state) == [member(2)])

        let chosen = state.handle(.chooseVariant(0, on: main))

        expectInvariantsHold(state)
        #expect(chosen == [.restore(window: key(1), binding: binding(601, 61), frame: chromeFrame)])
        #expect(members(of: workspace2, in: state) == [member(2)])

        let effects = state.handle(.gather(on: main))

        expectInvariantsHold(state)
        let left = try zones(state)[0]
        #expect(effects == [.restore(window: key(2), binding: binding(801, 81), frame: leftHalf)])
        #expect(members(of: workspace1, in: state) == [member(1), member(2)])
        #expect(members(of: workspace2, in: state) == [])
        #expect(arrangement(state, of: workspace1)?.placements[member(2)] == .zone(id: left, display: main))
        #expect(state.windows[key(2)]?.visibility == .shown(frame: leftHalf))
    }

    @Test(arguments: [AccordionDirection.horizontal, .vertical], [false, true])
    func `gather restores every member using the completed accordion in key order`(
        direction: AccordionDirection, occupied: Bool
    ) throws {
        let notes = BundleID(rawValue: "com.apple.Notes")
        var apps = [chromeApp([Fixtures.window(61, chromeFrame)]), spotifyApp([Fixtures.window(81, notesFrame)])]
        if occupied {
            apps.append(Fixtures.app(pid: 901, bundleID: notes.rawValue, windows: [Fixtures.window(91, otherFrame)]))
        }
        var state = Fixtures.launchedState(apps: apps)
        addWorkspace2(&state)
        send(&state, pid: 601, window: 61)
        send(&state, pid: 801, window: 81)
        _ = state.handle(.setBuildMode(true))
        let zone = try zones(state)[0]
        _ = state.handle(.setAccordion(direction, zone: zone, on: main))
        _ = state.handle(.setAccordionPadding(20))
        if occupied {
            _ = state.handle(.activated(pid: 901, focusedWindow: 91))
            _ = state.handle(.putFrontWindowInZone(1))
        }
        // Visit key 2 before key 1. An existing member has key 3 and must also move.
        for app in [spotify, chrome] { _ = state.handle(.seatApp(app, zone: 1, variant: 0, in: workspace1)) }
        let effects = state.handle(.gather(on: main))
        let count = occupied ? 3 : 2
        #expect(effects.count == count)
        for (index, id) in [binding(601, 61), binding(801, 81), binding(901, 91)].prefix(count).enumerated() {
            let offset = Double(index * 20)
            let inset = Double((count - 1) * 20)
            let frame =
                direction == .horizontal
                ? Frame(x: offset, y: 33, width: 756 - inset, height: 949)
                : Frame(x: 0, y: 33 + offset, width: 756, height: 949 - inset)
            #expect(effects.contains(.restore(window: key(index + 1), binding: id, frame: frame)))
            #expect(state.windows[key(index + 1)]?.visibility == .shown(frame: frame))
        }
        expectInvariantsHold(state)
        #expect(state.handle(.gather(on: main)).isEmpty)
    }

    @Test func `a gathered member keeps its source variant and display placements for a return`() throws {
        var state = try desk(seats: [0: [spotify]])
        let id = member(2)
        let configuration = state.currentConfiguration
        let disconnected = DisplayConfigurationID(displays: Fixtures.arrangementA.map(\.id))
        let original = try #require(state.workspaces[1].arrangements[configuration])
        let activePlacement = try #require(original.placements[id])
        let alternate = Placement.free(frame: otherFrame, display: main)
        var remembered = original
        remembered.placements[id] = alternate
        state.workspaces[1].variants.append(
            Variant(name: "Other", arrangements: [configuration: remembered, disconnected: original]))
        _ = state.handle(.chooseVariant(0, on: main))
        _ = state.handle(.gather(on: main))
        let source = state.workspaces[1]
        #expect(source.members[id] == nil)
        #expect(source.arrangements[configuration]?.remembered[id] == activePlacement)
        #expect(source.variants[1].arrangements[configuration]?.remembered[id] == alternate)
        #expect(source.variants[1].arrangements[disconnected]?.remembered[id] == activePlacement)
        _ = state.handle(.sendWindow(key(2), to: workspace2))
        #expect(state.workspaces[1].variants[1].arrangements[configuration]?.placements[id] == alternate)
        #expect(state.workspaces[1].variants[1].arrangements[disconnected]?.placements[id] == activePlacement)
        expectInvariantsHold(state)
    }

    @Test func `a gather keeps the seats of both workspaces, the hidden one it takes the window from too`() throws {
        var state = try desk(seats: [0: [spotify]])
        let zones2 = try #require(arrangement(state, of: workspace2)?.zoneLayout).zones.map(\.id)
        state.workspaces[1].arrangements[state.currentConfiguration]?.seats = [zones2[1]: [spotify]]
        expectInvariantsHold(state)
        _ = state.handle(.chooseVariant(0, on: main))

        _ = state.handle(.gather(on: main))

        expectInvariantsHold(state)
        #expect(members(of: workspace1, in: state) == [member(1), member(2)])
        #expect(arrangement(state, of: workspace1)?.seats == [try zones(state)[0]: [spotify]])
        #expect(arrangement(state, of: workspace2)?.seats == [zones2[1]: [spotify]])
    }

    @Test
    func
        `a seat event on an inactive variant, then applying it and gathering, takes the app's parked window from a hidden workspace`()
        throws
    {
        var state = try desk(seats: [:])

        #expect(state.handle(.seatApp(spotify, zone: 1, variant: 0, in: state.shownID(on: main))) == [])
        #expect(members(of: workspace2, in: state) == [member(2)])
        _ = state.handle(.chooseVariant(0, on: main))
        #expect(members(of: workspace2, in: state) == [member(2)])

        let effects = state.handle(.gather(on: main))

        expectInvariantsHold(state)
        let left = try zones(state)[0]
        #expect(effects == [.restore(window: key(2), binding: binding(801, 81), frame: leftHalf)])
        #expect(members(of: workspace1, in: state) == [member(1), member(2)])
        #expect(members(of: workspace2, in: state) == [])
        #expect(arrangement(state, of: workspace1)?.placements[member(2)] == .zone(id: left, display: main))
    }

    @Test func `gather never takes a window from the workspace another display shows`() throws {
        let spotifyFrame = Frame(x: 300, y: 300, width: 600, height: 400)
        var state = Fixtures.launchedState(
            displays: Fixtures.arrangementA,
            apps: TwoDisplayDesk.apps + [spotifyApp([Fixtures.window(81, spotifyFrame)])])
        let external = TwoDisplayDesk.external.id
        let aw = try #require(state.desk.shown[external])
        let index = try #require(state.workspaces.firstIndex { $0.id == aw })
        let macBookWorkspace = try #require(state.desk.shown[TwoDisplayDesk.macBook.id])
        TwoDisplayDesk.focus(external, in: &state)
        _ = state.handle(.setBuildMode(true))
        _ = state.handle(.addVariant(named: "B", on: external))
        let zone = try #require(state.workspaces[index].arrangements[state.currentConfiguration]?.zoneLayout).zones[0]
        state.workspaces[index].arrangements[state.currentConfiguration]?.seats = [zone.id: [spotify]]
        expectInvariantsHold(state)
        _ = state.handle(.chooseVariant(1, on: external))

        let effects = state.handle(.gather(on: external))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(!names(effects, key(3)))
        #expect(members(of: macBookWorkspace, in: state).contains(member(3)))
        #expect(state.windows[key(3)]?.visibility == .shown(frame: spotifyFrame))
    }

    @Test
    func
        `gather takes one window per app, the lowest window key, skips windows left alone, and none when the workspace already has a window of that app`()
        throws
    {
        var state = Fixtures.launchedState(apps: [
            chromeApp([Fixtures.window(61, chromeFrame), Fixtures.window(62, otherFrame)]),
            spotifyApp([
                Fixtures.window(81, notesFrame), Fixtures.window(82, notesFrame), Fixtures.window(83, notesFrame),
            ]),
        ])
        addWorkspace2(&state)
        for (pid, window): (Int32, UInt32) in [(601, 62), (801, 81), (801, 82), (801, 83)] {
            send(&state, pid: pid, window: window)
        }
        observe(
            &state,
            [
                chromeApp([Fixtures.window(61, chromeFrame), Fixtures.window(62, parked(otherFrame))]),
                spotifyApp([
                    Fixtures.window(81, parked(notesFrame), isMinimized: true),
                    Fixtures.window(82, parked(notesFrame)), Fixtures.window(83, parked(notesFrame)),
                ]),
            ])
        #expect(state.windows[key(3)]?.isLeftAlone == true)
        _ = state.handle(.setBuildMode(true))
        _ = state.handle(.addVariant(named: "B", on: main))
        let zones = try zones(state)
        state.workspaces[0].variants[0].arrangements[state.currentConfiguration]?.seats = [
            zones[0]: [spotify], zones[1]: [chrome],
        ]
        expectInvariantsHold(state)
        _ = state.handle(.chooseVariant(0, on: main))

        let effects = state.handle(.gather(on: main))

        expectInvariantsHold(state)
        #expect(members(of: workspace1, in: state) == [member(1), member(4)])
        #expect(members(of: workspace2, in: state) == [member(2), member(3), member(5)])
        #expect(effects.contains(.restore(window: key(4), binding: binding(801, 82), frame: leftHalf)))
        #expect(!names(effects, key(2)))
        #expect(!names(effects, key(3)))
        #expect(!names(effects, key(5)))
    }

    @Test
    func
        `re-applying the current variant after a gather changes no state and gathers nothing, and a second gather finds nothing`()
        throws
    {
        var state = try desk(seats: [0: [spotify]])
        _ = state.handle(.chooseVariant(0, on: main))
        _ = state.handle(.gather(on: main))
        let gathered = state

        let effects = state.handle(.chooseVariant(0, on: main))

        expectInvariantsHold(state)
        #expect(state == gathered)
        #expect(
            effects == [
                .restore(window: key(1), binding: binding(601, 61), frame: chromeFrame),
                .restore(window: key(2), binding: binding(801, 81), frame: leftHalf),
            ])
        #expect(state.handle(.gather(on: main)) == [])
        #expect(state == gathered)
    }

    /// Every way a variant becomes active outside a relaunch, from "B" to
    /// "Variant 1", which seats Spotify: the panel, ⌃⌥⌘L, `koko variant`, and
    /// the panel's and the CLI's delete of the active variant.
    static let variantChanges: [Event] = [
        .chooseVariant(0, on: Fixtures.mainDisplay.id), .cycleVariant, .applyVariant(0, to: WorkspaceID(rawValue: 1)),
        .deleteVariant(1, on: Fixtures.mainDisplay.id), .removeVariant(1, in: WorkspaceID(rawValue: 1)),
    ]

    @Test(arguments: variantChanges)
    func `no variant change gathers: a seated app's parked window stays in its hidden workspace`(event: Event) throws {
        var state = try desk(seats: [0: [spotify]])

        let effects = state.handle(event)

        expectInvariantsHold(state)
        #expect(state.workspaces[0].activeVariant == 0)
        #expect(state.workspaces[0].arrangements[state.currentConfiguration]?.seats[try zones(state)[0]] == [spotify])
        #expect(members(of: workspace1, in: state) == [member(1)])
        #expect(members(of: workspace2, in: state) == [member(2)])
        #expect(!names(effects, key(2)))
    }

    @Test func `a gather during show all or on a display that shows no workspace changes nothing`() throws {
        var state = try desk(seats: [0: [spotify]])
        _ = state.handle(.chooseVariant(0, on: main))
        _ = state.handle(.setBuildMode(false))
        let before = state

        #expect(state.handle(.gather(on: DisplayID(uuid: "00000000-0000-0000-0000-000000000000", index: 0))) == [])
        #expect(state == before)
        _ = state.handle(.showAll)
        let showingAll = state
        #expect(state.handle(.gather(on: main)) == [])
        #expect(state == showingAll)
    }

    @Test func `the build panel counts the windows a gather would take, and none once they are gathered`() throws {
        var state = try desk(seats: [0: [spotify]])
        #expect(try #require(BuildModePanelModel(state)).gatherable == 0)

        _ = state.handle(.chooseVariant(0, on: main))

        #expect(try #require(BuildModePanelModel(state)).gatherable == 1)
        #expect(members(of: workspace2, in: state) == [member(2)])

        _ = state.handle(.gather(on: main))

        #expect(try #require(BuildModePanelModel(state)).gatherable == 0)
    }

    @Test func `a relaunch that returns a workspace to its first variant seats its windows but gathers nothing`()
        throws
    {
        var persisted = try desk(seats: [0: [spotify], 1: [chrome]])
        observe(
            &persisted,
            [
                chromeApp([Fixtures.window(61, chromeFrame), Fixtures.window(62, otherFrame)]),
                spotifyApp([Fixtures.window(81, parked(notesFrame))]),
            ])
        _ = persisted.handle(.setBuildMode(false))
        expectInvariantsHold(persisted)
        #expect(persisted.workspaces[0].activeVariant == 1)
        var state = WorkspaceState()

        let effects = state.handle(
            .launched(
                persisted: persisted,
                observation: Fixtures.observation(apps: [
                    chromeApp([Fixtures.window(61, chromeFrame), Fixtures.window(62, otherFrame)]),
                    spotifyApp([Fixtures.window(81, parked(notesFrame))]),
                ]), bootSession: Fixtures.bootSession))

        expectInvariantsHold(state)
        #expect(state.workspaces[0].activeVariant == 0)
        #expect(members(of: workspace2, in: state) == [member(2)])
        #expect(!names(effects, key(2)))
        let right = try zones(state)[1]
        #expect(arrangement(state, of: workspace1)?.placements[member(3)] == .zone(id: right, display: main))
        #expect(effects.contains(.restore(window: key(3), binding: binding(601, 62), frame: rightHalf)))
    }

    @Test func `a window first seen at a relaunch that returns a workspace to its first variant goes to its seat`()
        throws
    {
        var persisted = try desk(seats: [1: [chrome]])
        _ = persisted.handle(.setBuildMode(false))
        expectInvariantsHold(persisted)
        #expect(persisted.workspaces[0].activeVariant == 1)
        var state = WorkspaceState()

        let effects = state.handle(
            .launched(
                persisted: persisted,
                observation: Fixtures.observation(apps: [
                    chromeApp([Fixtures.window(61, chromeFrame), Fixtures.window(63, otherFrame)]),
                    spotifyApp([Fixtures.window(81, parked(notesFrame))]),
                ]), bootSession: Fixtures.bootSession))

        expectInvariantsHold(state)
        #expect(state.workspaces[0].activeVariant == 0)
        let newcomer = try #require(state.workspaces[0].members.values.first { $0.window != nil && $0.id != member(1) })
        let right = try zones(state)[1]
        #expect(arrangement(state, of: workspace1)?.placements[newcomer.id] == .zone(id: right, display: main))
        #expect(
            effects.contains(
                .restore(window: try #require(newcomer.window), binding: binding(601, 63), frame: rightHalf)))
    }
}
