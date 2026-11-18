import KokoCore
import Testing

struct FirstLaunchTests {

    @Test func `a first launch on one display creates Workspace 1 with Halves on the main display`() throws {
        var state = WorkspaceState()
        let effects = state.handle(Fixtures.firstLaunch())

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.workspaces.count == 1)
        let workspace = try #require(state.workspaces.first)
        #expect(workspace.number == 1)
        #expect(workspace.name == "Workspace 1")
        #expect(workspace.members.isEmpty)
        #expect(state.desk == Desk(active: workspace.id, previous: nil, view: .normal))

        let configuration = DisplayConfigurationID(displays: [Fixtures.mainDisplay.id])
        #expect(state.currentConfiguration == configuration)
        #expect(Array(workspace.arrangements.keys) == [configuration])
        let arrangement = try #require(workspace.arrangements[configuration])
        #expect(Array(arrangement.zoneLayouts.keys) == [Fixtures.mainDisplay.id])
        let halves = try #require(BuiltInTemplates.all.first { $0.name == "Halves" })
        #expect(arrangement.zoneLayouts[Fixtures.mainDisplay.id]?.zones.map(\.rect) == halves.zones)
        #expect(arrangement.placements.isEmpty)
    }

    @Test func `a first launch records the boot session and is not a clean shutdown`() {
        let state = Fixtures.launchedState()

        expectInvariantsHold(state)
        #expect(state.bootSession == Fixtures.bootSession)
        #expect(state.cleanShutdown == false)
        #expect(state.windows.isEmpty)
        #expect(state.displays == [Fixtures.mainDisplay])
    }

    @Test func `the main display comes first among the displays the state keeps`() {
        let state = Fixtures.launchedState(displays: [Fixtures.sideDisplay, Fixtures.mainDisplay])

        expectInvariantsHold(state)
        #expect(state.displays == [Fixtures.mainDisplay, Fixtures.sideDisplay])
        let configuration = DisplayConfigurationID(displays: [Fixtures.mainDisplay.id, Fixtures.sideDisplay.id])
        #expect(state.workspaces.first?.arrangements[configuration]?.zoneLayouts.keys.first == Fixtures.mainDisplay.id)
    }

    @Test func `every zone copied into Workspace 1 gets its own id`() throws {
        let state = Fixtures.launchedState()
        let layout = try #require(
            state.workspaces.first?.arrangements[state.currentConfiguration]?.zoneLayouts[Fixtures.mainDisplay.id])

        #expect(Set(layout.zones.map(\.id)).count == layout.zones.count)
    }

    @Test func `changing the zone layout copied into a workspace leaves the built-in template unchanged`() throws {
        var state = Fixtures.launchedState()
        let halvesBefore = try #require(BuiltInTemplates.all.first { $0.name == "Halves" })
        let configuration = state.currentConfiguration
        let main = Fixtures.mainDisplay.id

        state.workspaces[0].arrangements[configuration]?.zoneLayouts[main]?.zones[0].rect.w = 0.3
        state.workspaces[0].arrangements[configuration]?.zoneLayouts[main]?.zones.removeLast()

        #expect(state.workspaces[0].arrangements[configuration]?.zoneLayouts[main]?.zones.map(\.rect.w) == [0.3])
        #expect(BuiltInTemplates.all.first { $0.name == "Halves" } == halvesBefore)
        #expect(halvesBefore.zones.map(\.w) == [0.5, 0.5])
        let relaunched = Fixtures.launchedState()
        #expect(
            relaunched.workspaces[0].arrangements[configuration]?.zoneLayouts[main]?.zones.map(\.rect)
                == halvesBefore.zones)
    }
}
