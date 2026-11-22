import CoreGraphics
import KokoCore
import Testing

/// Display changes between the owner's arrangements (ADR-0010): the desk
/// is keyed by display id, so each display keeps its workspace when another
/// one becomes main.
struct OwnerDisplayChangeTests {
    private static let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private static let terminal12 = LiveBinding(pid: 501, processStart: 5_010, windowID: 12)
    private static let notes21 = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)
    private static let notes22 = LiveBinding(pid: 502, processStart: 5_020, windowID: 22)

    private func terminal() -> ObservedApp {
        Fixtures.app(
            pid: 501, bundleID: "com.apple.Terminal",
            windows: [
                Fixtures.window(11, Frame(x: 40, y: 60, width: 800, height: 500)),
                Fixtures.window(12, Frame(x: 600, y: 200, width: 800, height: 500)),
            ])
    }

    private func notes() -> ObservedApp {
        Fixtures.app(
            pid: 502, bundleID: "com.apple.Notes",
            windows: [
                Fixtures.window(21, Frame(x: 100, y: 100, width: 800, height: 600)),
                Fixtures.window(22, Frame(x: 500, y: 300, width: 600, height: 400)),
            ])
    }

    private func observation(_ displays: [Display]) -> Observation {
        Fixtures.observation(displays: displays, apps: [terminal(), notes()])
    }

    /// Workspace 1, parked, holds Terminal's windows 11 at its free frame and
    /// 12 in the right half (keys and members 1 and 2). The Notes workspace,
    /// made with ⌃⌥⌘N and shown on the main display in the normal view,
    /// holds Notes' windows 21 at its free frame and 22 in the right half
    /// (keys and members 3 and 4). With two displays the other display
    /// shows the empty Workspace 2 the launch gave it, so the Notes
    /// workspace is 3; with the lid closed it is 2.
    private func ownerDesk(on displays: [Display]) throws -> WorkspaceState {
        var state = Fixtures.launchedState(displays: displays, apps: [terminal()])
        try placeInTheRightHalf(&state, workspace: 0, member: MemberID(rawValue: 2))
        _ = state.handle(.newWorkspace)
        let notes = try #require(state.namePrompt)
        _ = state.handle(.observed(observation(displays)))
        let index = try #require(state.workspaces.firstIndex { $0.id == notes })
        try placeInTheRightHalf(&state, workspace: index, member: MemberID(rawValue: 4))
        _ = state.handle(.setBuildMode(false))
        expectInvariantsHold(state)
        #expect(state.mainDisplay.flatMap { state.desk.shown[$0.id] } == notes)
        #expect(notes == WorkspaceID(rawValue: displays.count + 1))
        return state
    }

    /// Which workspace each tracked window belongs to.
    private func memberships(_ state: WorkspaceState) -> [WindowKey: WorkspaceID] {
        var memberships: [WindowKey: WorkspaceID] = [:]
        for workspace in state.workspaces {
            for member in workspace.members.values { member.window.map { memberships[$0] = workspace.id } }
        }
        return memberships
    }

    /// Puts `member` of the workspace at `index` in the right half of the main display.
    private func placeInTheRightHalf(_ state: inout WorkspaceState, workspace index: Int, member: MemberID) throws {
        let main = try #require(state.mainDisplay)
        let configuration = state.currentConfiguration
        let zone = try #require(state.workspaces[index].arrangements[configuration]?.zoneLayouts[main.id]).zones[1]
        state.workspaces[index].arrangements[configuration]?.placements[member] = .zone(id: zone.id, display: main.id)
    }

    /// One display change and the desk it leaves, workspaces by number.
    struct Change: Sendable, CustomTestStringConvertible {
        let name: String
        let from: [Display]
        let to: [Display]
        let shown: [DisplayID: Int]
        let previous: [DisplayID: Int]
        let returning: [DisplayID: Int]

        var testDescription: String { name }
    }

    static let changes = [
        // The AW2724HF's workspace is empty: it takes the MacBook's.
        Change(
            name: "lid close", from: Fixtures.arrangementA, to: Fixtures.lidClosed,
            shown: [Fixtures.externalID: 3], previous: [Fixtures.macBookID: 1, Fixtures.externalID: 2],
            returning: [Fixtures.macBookID: 3]),
        // The MacBook has no returning workspace and no empty hidden one
        // is left: it gets a new one.
        Change(
            name: "lid open", from: Fixtures.lidClosed, to: Fixtures.arrangementA,
            shown: [Fixtures.externalID: 2, Fixtures.macBookID: 3], previous: [Fixtures.externalID: 1],
            returning: [:]),
        Change(
            name: "A to B", from: Fixtures.arrangementA, to: Fixtures.arrangementB,
            shown: [Fixtures.macBookID: 3, Fixtures.externalID: 2], previous: [Fixtures.macBookID: 1],
            returning: [:]),
        Change(
            name: "B to A", from: Fixtures.arrangementB, to: Fixtures.arrangementA,
            shown: [Fixtures.externalID: 3, Fixtures.macBookID: 2], previous: [Fixtures.externalID: 1],
            returning: [:]),
    ]

    private func ids(_ numbers: [DisplayID: Int]) -> [DisplayID: WorkspaceID] {
        numbers.mapValues { WorkspaceID(rawValue: $0) }
    }

    @Test(arguments: changes)
    func
        `a change of main display keeps each display's workspace by display id, restores the Notes workspace where it is shown and parks Terminal's windows`(
            change: Change
        ) throws
    {
        var state = try ownerDesk(on: change.from)
        let before = memberships(state)

        let effects = state.handle(.observed(observation(change.to)))

        expectInvariantsHold(state)
        #expect(state.desk.shown == ids(change.shown))
        #expect(state.desk.previous == ids(change.previous))
        #expect(state.desk.returning == ids(change.returning))
        #expect(memberships(state) == before)
        let notes = try #require(before[WindowKey(rawValue: 3)])
        let notesDisplay = try #require(change.to.first { state.desk.shown[$0.id] == notes })
        var restored: [Int] = []
        var parked: [Int] = []
        for effect in effects {
            switch effect {
            case .restore(let key, _, let frame):
                restored.append(key.rawValue)
                #expect(notesDisplay.visibleFrame.rect.contains(frame.center), "\(key) at \(frame)")
            case .park(let key, _, _): parked.append(key.rawValue)
            case .focus, .activateKoko, .announce: Issue.record("unexpected \(effect)")
            }
        }
        #expect(restored == [3, 4])
        #expect(parked == [1, 2])
    }

    @Test
    func
        `the other display's empty workspace is its returning workspace while it is unplugged and comes back on replug`()
        throws
    {
        var state = try ownerDesk(on: Fixtures.arrangementA)
        let notes = try #require(state.desk.shown[Fixtures.macBookID])
        let external = Fixtures.externalID
        let workspace2 = WorkspaceID(rawValue: 2)
        #expect(state.desk.shown == [Fixtures.macBookID: notes, external: workspace2])
        let before = memberships(state)

        _ = state.handle(.observed(observation([Fixtures.arrangementA[0]])))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [Fixtures.macBookID: notes])
        #expect(state.desk.returning == [external: workspace2])
        #expect(memberships(state) == before)

        _ = state.handle(.observed(observation(Fixtures.arrangementA)))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [Fixtures.macBookID: notes, external: workspace2])
        #expect(state.desk.returning == [:])
        #expect(memberships(state) == before)
    }

    @Test func `a relaunch from the state saved after a lid close resumes every workspace`() throws {
        var state = try ownerDesk(on: Fixtures.arrangementA)
        let notes = try #require(state.desk.shown[Fixtures.macBookID])
        _ = state.handle(.observed(observation(Fixtures.lidClosed)))
        let saved = try RuntimeStateCodec.decode(RuntimeStateCodec.encode(state))

        var relaunched = WorkspaceState()
        _ = relaunched.handle(
            .launched(persisted: saved, observation: observation(Fixtures.lidClosed), bootSession: Fixtures.bootSession)
        )

        expectInvariantsHold(relaunched)
        #expect(relaunched.workspaces.map(\.members) == state.workspaces.map(\.members))
        #expect(relaunched.desk.shown == [Fixtures.externalID: notes])
    }

    @Test
    func `a relaunch after the lid closed while koko was stopped resumes every workspace on the new main display`()
        throws
    {
        let state = try ownerDesk(on: Fixtures.arrangementA)
        let notes = try #require(state.desk.shown[Fixtures.macBookID])
        let saved = try RuntimeStateCodec.decode(RuntimeStateCodec.encode(state))

        var relaunched = WorkspaceState()
        _ = relaunched.handle(
            .launched(persisted: saved, observation: observation(Fixtures.lidClosed), bootSession: Fixtures.bootSession)
        )

        expectInvariantsHold(relaunched)
        #expect(relaunched.workspaces.map(\.members) == state.workspaces.map(\.members))
        #expect(relaunched.desk.shown == [Fixtures.externalID: notes])
    }
}
