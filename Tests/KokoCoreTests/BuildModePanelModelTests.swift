import KokoCore
import Testing

struct BuildModePanelModelTests {
    private let main = Fixtures.mainDisplay.id
    private let templateNames = ["Full", "Halves", "Thirds", "60 / 40", "40 / 60", "Quarters", "Priority"]

    /// Workspace 1 renamed "Code", being built.
    private func building() -> WorkspaceState {
        var state = Fixtures.launchedState()
        _ = state.handle(.rename(WorkspaceID(rawValue: 1), to: "Code"))
        _ = state.handle(.setBuildMode(true))
        expectInvariantsHold(state)
        return state
    }

    @Test func `it shows the name, the number and the seven templates in order, with Halves marked`() throws {
        let model = try #require(BuildModePanelModel(building()))

        #expect(model.workspace == WorkspaceID(rawValue: 1))
        #expect(model.name == "Code")
        #expect(model.number == 1)
        #expect(model.display == main)
        #expect(model.templates == BuiltInTemplates.all)
        #expect(model.templates.map(\.name) == templateNames)
        #expect(model.current == 1)
    }

    @Test func `Delete workspace is offered only while another workspace is left`() throws {
        var state = building()
        #expect(try #require(BuildModePanelModel(state)).canDelete == false)

        _ = state.handle(.newWorkspace)
        _ = state.handle(.rename(WorkspaceID(rawValue: 2), to: "Mail"))
        expectInvariantsHold(state)

        #expect(try #require(BuildModePanelModel(state)).canDelete)
    }

    @Test func `choosing Thirds marks Thirds`() throws {
        var state = building()
        _ = state.handle(.chooseTemplate(BuiltInTemplates.all[2], on: main))
        expectInvariantsHold(state)

        #expect(BuildModePanelModel(state)?.current == 2)
    }

    @Test func `a zone layout that equals no template marks none`() throws {
        var state = building()
        let configuration = state.currentConfiguration
        state.workspaces[0].arrangements[configuration]?.zoneLayouts[main] = ZoneLayout(zones: [
            Zone(id: ZoneID(rawValue: 50), rect: ZoneRect(0, 0, 0.5, 1)),
            Zone(id: ZoneID(rawValue: 51), rect: ZoneRect(0.5, 0, 0.25, 1)),
        ])

        #expect(BuildModePanelModel(state)?.current == nil)
        #expect(BuildModePanelModel(state)?.templates.count == 7)
    }

    @Test func `outside build mode there is no panel`() {
        var state = building()
        _ = state.handle(.setBuildMode(false))

        #expect(BuildModePanelModel(state) == nil)
        #expect(BuildModePanelModel(WorkspaceState()) == nil)
    }

    @Test func `the panel waits for the name prompt and shows once the name is confirmed`() {
        var state = Fixtures.launchedState()
        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)
        #expect(BuildModePanelModel(state) == nil)

        _ = state.handle(.rename(WorkspaceID(rawValue: 2), to: "Code"))

        expectInvariantsHold(state)
        #expect(BuildModePanelModel(state)?.name == "Code")
    }
}
