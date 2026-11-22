import CoreGraphics
import KokoCore
import Testing

/// Display changes between the owner's arrangements (ADR-0010): the desk
/// is keyed by display id, so it follows the main display.
struct OwnerDisplayChangeTests {
    private static let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private static let terminal12 = LiveBinding(pid: 501, processStart: 5_010, windowID: 12)
    private static let notes21 = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)
    private static let notes22 = LiveBinding(pid: 502, processStart: 5_020, windowID: 22)
    private let workspace2 = WorkspaceID(rawValue: 2)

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
    /// 12 in the right half (keys and members 1 and 2). Workspace 2, shown
    /// on the main display in the normal view, holds Notes' windows 21 at its
    /// free frame and 22 in the right half (keys and members 3 and 4).
    private func ownerDesk(on displays: [Display]) throws -> WorkspaceState {
        var state = Fixtures.launchedState(displays: displays, apps: [terminal()])
        try placeInTheRightHalf(&state, workspace: 0, member: MemberID(rawValue: 2))
        _ = state.handle(.newWorkspace)
        _ = state.handle(.observed(observation(displays)))
        try placeInTheRightHalf(&state, workspace: 1, member: MemberID(rawValue: 4))
        _ = state.handle(.setBuildMode(false))
        expectInvariantsHold(state)
        let main = try #require(state.mainDisplay)
        #expect(state.desk.shown == [main.id: workspace2])
        return state
    }

    /// Puts `member` of the workspace at `index` in the right half of the main display.
    private func placeInTheRightHalf(_ state: inout WorkspaceState, workspace index: Int, member: MemberID) throws {
        let main = try #require(state.mainDisplay)
        let configuration = state.currentConfiguration
        let zone = try #require(state.workspaces[index].arrangements[configuration]?.zoneLayouts[main.id]).zones[1]
        state.workspaces[index].arrangements[configuration]?.placements[member] = .zone(id: zone.id, display: main.id)
    }

    /// One display change and the effects MVP 02 gives for it (main at
    /// f63ce5a): keying the desk by display must not change them.
    struct Change: Sendable, CustomTestStringConvertible {
        let name: String
        let from: [Display]
        let to: [Display]
        let effects: [Effect]

        var testDescription: String { name }
    }

    private static let ontoTheExternalDisplay: [Effect] = [
        .restore(
            window: WindowKey(rawValue: 3), binding: notes21,
            frame: Frame(
                x: 130.6122448979592, y: 112.08868144690781, width: 1044.8979591836735, height: 735.12252042007)),
        .restore(
            window: WindowKey(rawValue: 4), binding: notes22, frame: Frame(x: 960, y: 30, width: 960, height: 1050)),
        .park(window: WindowKey(rawValue: 1), binding: terminal11, position: CGPoint(x: 1919, y: 1079)),
        .park(window: WindowKey(rawValue: 2), binding: terminal12, position: CGPoint(x: 1919, y: 1079)),
    ]

    private static let ontoTheMacBook: [Effect] = [
        .restore(
            window: WindowKey(rawValue: 3), binding: notes21,
            frame: Frame(x: 76.5625, y: 90.13333333333333, width: 612.5, height: 489.7142857142857)),
        .restore(
            window: WindowKey(rawValue: 4), binding: notes22, frame: Frame(x: 735, y: 33, width: 735, height: 857)),
        .park(window: WindowKey(rawValue: 1), binding: terminal11, position: CGPoint(x: 1469, y: 889)),
        .park(window: WindowKey(rawValue: 2), binding: terminal12, position: CGPoint(x: 1469, y: 889)),
    ]

    static let changes = [
        Change(name: "lid close", from: Fixtures.arrangementA, to: Fixtures.lidClosed, effects: ontoTheExternalDisplay),
        Change(name: "lid open", from: Fixtures.lidClosed, to: Fixtures.arrangementA, effects: ontoTheMacBook),
        Change(name: "A to B", from: Fixtures.arrangementA, to: Fixtures.arrangementB, effects: ontoTheExternalDisplay),
        Change(name: "B to A", from: Fixtures.arrangementB, to: Fixtures.arrangementA, effects: ontoTheMacBook),
    ]

    @Test(arguments: changes)
    func
        `a change of main display keeps the shown workspace, now under the new main display, and moves the windows as before`(
            change: Change
        ) throws
    {
        var state = try ownerDesk(on: change.from)
        let shown = state.activeWorkspace?.id

        let effects = state.handle(.observed(observation(change.to)))

        expectInvariantsHold(state)
        let main = try #require(state.mainDisplay)
        #expect(state.desk.shown == [main.id: workspace2])
        #expect(state.desk.previous == [main.id: WorkspaceID(rawValue: 1)])
        #expect(state.activeWorkspace?.id == shown)
        #expect(effects == change.effects)
    }

    @Test func `a relaunch from the state saved after a lid close resumes every workspace`() throws {
        var state = try ownerDesk(on: Fixtures.arrangementA)
        _ = state.handle(.observed(observation(Fixtures.lidClosed)))
        let saved = try RuntimeStateCodec.decode(RuntimeStateCodec.encode(state))

        var relaunched = WorkspaceState()
        _ = relaunched.handle(
            .launched(persisted: saved, observation: observation(Fixtures.lidClosed), bootSession: Fixtures.bootSession)
        )

        expectInvariantsHold(relaunched)
        #expect(relaunched.workspaces.map(\.members) == state.workspaces.map(\.members))
        #expect(relaunched.desk.shown == [Fixtures.externalID: workspace2])
    }

    @Test
    func `a relaunch after the lid closed while koko was stopped resumes every workspace on the new main display`()
        throws
    {
        let state = try ownerDesk(on: Fixtures.arrangementA)
        let saved = try RuntimeStateCodec.decode(RuntimeStateCodec.encode(state))

        var relaunched = WorkspaceState()
        _ = relaunched.handle(
            .launched(persisted: saved, observation: observation(Fixtures.lidClosed), bootSession: Fixtures.bootSession)
        )

        expectInvariantsHold(relaunched)
        #expect(relaunched.workspaces.map(\.members) == state.workspaces.map(\.members))
        #expect(relaunched.desk.shown == [Fixtures.externalID: workspace2])
    }
}
