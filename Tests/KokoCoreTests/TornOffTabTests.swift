import CoreGraphics
import KokoCore
import Testing

/// A window first seen with the left mouse button down is a tab torn out of
/// a browser: it never fills a waiting place, even inside its process's
/// restore burst and once the button is up, and routes as any new window
/// (`.scratch/archived/apps-come-back/spec.md`, "The fill gate").
struct TornOffTabTests {
    private let chromeID = "com.google.Chrome"
    private let placeFrame = Frame(x: 40, y: 60, width: 600, height: 400)
    /// Where a window on the main display is parked.
    private let parkPoint = CGPoint(x: 1511, y: 981)

    private func member(_ rawValue: Int) -> MemberID { MemberID(rawValue: rawValue) }
    private func workspace(_ rawValue: Int) -> WorkspaceID { WorkspaceID(rawValue: rawValue) }

    /// Chrome as pid `pid`, its start `pid × 10`.
    private func chromeApp(_ windows: [WindowCandidate], pid: Int32 = 701) -> ObservedApp {
        Fixtures.app(pid: pid, bundleID: chromeID, windows: windows, name: "Chrome")
    }

    private func observe(
        _ state: inout WorkspaceState, _ apps: [ObservedApp], at seconds: Int, isLeftMouseDown: Bool = false
    ) -> [Effect] {
        var observation = Fixtures.observation(apps: apps, time: .seconds(seconds))
        observation.isLeftMouseDown = isLeftMouseDown
        let effects = state.handle(.observed(observation))
        expectInvariantsHold(state)
        return effects
    }

    /// Chrome 601's window 61 (member 1) free in workspace 1 on the main
    /// display, after Chrome quit at time 0: one waiting place. With
    /// `onWorkspace2`, workspace 2 is shown and workspace 1 hidden.
    private func quitChrome(onWorkspace2: Bool = false) throws -> WorkspaceState {
        var state = Fixtures.launchedState(apps: [chromeApp([Fixtures.window(61, placeFrame)], pid: 601)])
        expectInvariantsHold(state)
        if onWorkspace2 {
            _ = state.handle(.newWorkspace)
            expectInvariantsHold(state)
            _ = state.handle(.switchTo(workspace(2)))
            expectInvariantsHold(state)
            try #require(state.namePrompt == nil)
        }
        _ = observe(&state, [], at: 0)
        try #require(state.waitingPlaces.map(\.member) == [member(1)])
        return state
    }

    /// The workspace that has the window `windowID` as a member, and its member id.
    private func membership(of windowID: UInt32, in state: WorkspaceState) -> (WorkspaceID, MemberID)? {
        guard let key = state.windows.values.first(where: { $0.binding.windowID == windowID })?.key else {
            return nil
        }
        for workspace in state.workspaces {
            if let member = workspace.members.values.first(where: { $0.window == key }) {
                return (workspace.id, member.id)
            }
        }
        return nil
    }

    @Test func `a tab torn off inside the burst never fills and joins where it was dropped once the button is up`()
        throws
    {
        var state = try quitChrome()
        let dragged = Frame(x: 300, y: 200, width: 600, height: 400)
        _ = observe(&state, [chromeApp([Fixtures.window(91, placeFrame)])], at: 3, isLeftMouseDown: true)
        #expect(membership(of: 91, in: state) == nil)

        _ = observe(&state, [chromeApp([Fixtures.window(91, dragged)])], at: 4)

        let joined = try #require(membership(of: 91, in: state))
        #expect(joined.0 == workspace(1))
        #expect(joined.1 != member(1))
        #expect(state.waitingPlaces.map(\.member) == [member(1)])

        _ = observe(&state, [chromeApp([Fixtures.window(91, dragged)])], at: 5)
        #expect(state.waitingPlaces.map(\.member) == [member(1)])
    }

    @Test func `a tab torn off at a park point inside the burst never fills and is rescued once the button is up`()
        throws
    {
        var state = try quitChrome()
        let atParkPoint = Frame(x: parkPoint.x, y: parkPoint.y, width: 600, height: 400)
        _ = observe(&state, [chromeApp([Fixtures.window(91, atParkPoint)])], at: 3, isLeftMouseDown: true)

        let effects = observe(&state, [chromeApp([Fixtures.window(91, atParkPoint)])], at: 4)

        let joined = try #require(membership(of: 91, in: state))
        #expect(joined.1 != member(1))
        let key = try #require(state.windows.values.first { $0.binding.windowID == 91 }?.key)
        #expect(
            effects.contains(
                .restore(
                    window: key, binding: LiveBinding(pid: 701, processStart: 7_010, windowID: 91),
                    frame: Frame(x: 456, y: 307.5, width: 600, height: 400))))
        #expect(state.waitingPlaces.map(\.member) == [member(1)])
    }

    @Test func `a stray first seen unmanaged with the button down never fills once it is managed, and is rescued`()
        throws
    {
        var state = try quitChrome()
        let atParkPoint = Frame(x: parkPoint.x, y: parkPoint.y, width: 600, height: 400)
        var settling = Fixtures.window(91, atParkPoint)
        settling.subrole = "AXUnknown"
        _ = observe(&state, [chromeApp([settling])], at: 3, isLeftMouseDown: true)

        let effects = observe(&state, [chromeApp([Fixtures.window(91, atParkPoint)])], at: 4)

        let joined = try #require(membership(of: 91, in: state))
        #expect(joined.1 != member(1))
        let key = try #require(state.windows.values.first { $0.binding.windowID == 91 }?.key)
        #expect(
            effects.contains(
                .restore(
                    window: key, binding: LiveBinding(pid: 701, processStart: 7_010, windowID: 91),
                    frame: Frame(x: 456, y: 307.5, width: 600, height: 400))))
        #expect(state.waitingPlaces.map(\.member) == [member(1)])
    }

    @Test func `a tab first seen unmanaged with the button down never fills once it is managed`() throws {
        var state = try quitChrome()
        var settling = Fixtures.window(91, placeFrame)
        settling.subrole = "AXUnknown"
        _ = observe(&state, [chromeApp([settling])], at: 3, isLeftMouseDown: true)

        _ = observe(&state, [chromeApp([Fixtures.window(91, placeFrame)])], at: 4)

        #expect(membership(of: 91, in: state)?.1 != member(1))
        #expect(state.waitingPlaces.map(\.member) == [member(1)])
    }

    @Test func `a torn-off tab of a ruled app follows its rule, and a window first seen with the button up fills`()
        throws
    {
        var state = try quitChrome(onWorkspace2: true)
        _ = state.handle(.appRulesChanged(rules: [AppRule(app: BundleID(rawValue: chromeID), workspace: 1)]))
        expectInvariantsHold(state)
        _ = observe(&state, [chromeApp([Fixtures.window(91, placeFrame)])], at: 3, isLeftMouseDown: true)

        _ = observe(
            &state, [chromeApp([Fixtures.window(91, placeFrame), Fixtures.window(92, placeFrame)])], at: 4)

        #expect(membership(of: 91, in: state)?.0 == workspace(1))
        #expect(membership(of: 91, in: state)?.1 != member(1))
        #expect(membership(of: 92, in: state)?.0 == workspace(1))
        #expect(membership(of: 92, in: state)?.1 == member(1))
        #expect(state.waitingPlaces.isEmpty)
    }

    @Test func `the first sighting is recorded with the button and goes once its window is no longer listed`()
        throws
    {
        var state = try quitChrome()
        let torn = RestoreBursts.Sighting(pid: 701, windowID: 91)
        let other = RestoreBursts.Sighting(pid: 701, windowID: 92)
        _ = observe(&state, [chromeApp([Fixtures.window(91, placeFrame)])], at: 3, isLeftMouseDown: true)
        #expect(state.firstSightings[torn] == true)

        _ = observe(
            &state, [chromeApp([Fixtures.window(91, placeFrame), Fixtures.window(92, placeFrame)])], at: 4)
        #expect(state.firstSightings[torn] == true)
        #expect(state.firstSightings[other] == false)

        _ = observe(&state, [chromeApp([Fixtures.window(92, placeFrame)])], at: 5)
        #expect(state.firstSightings[torn] == nil)
        #expect(state.firstSightings[other] == false)
    }

    @Test func `a state that differs only by its first sightings writes nothing`() throws {
        let state = try quitChrome()
        var seen = state
        seen.firstSightings = [RestoreBursts.Sighting(pid: 701, windowID: 91): true]

        #expect(state.runtimeStateChange(to: seen) == .none)
        #expect(seen.runtimeStateChange(to: state) == .none)
    }
}
