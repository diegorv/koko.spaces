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

    @Test func `the panel says that a snap here seats the app and a shift-drop removes the seat`() {
        #expect(BuildModePanelModel.seatsLine == "Snapping a window here seats its app; ⇧-drop removes the seat.")
    }

    @Test func `the panel says that ⌘Tab or a Dock click on another workspace's window brings it here`() {
        #expect(
            BuildModePanelModel.bringInLine
                == "⌘Tab or a Dock click on a window from another workspace brings it here.")
    }

    @Test func `the gather line counts the windows of seated apps in hidden workspaces`() throws {
        #expect(BuildModePanelModel.gatherLine(1) == "1 window of a seated app is in a hidden workspace")
        #expect(BuildModePanelModel.gatherLine(3) == "3 windows of seated apps are in hidden workspaces")
        #expect(try #require(BuildModePanelModel(building())).gatherable == 0)
    }

    @Test func `your templates follow the seven built-in ones, and the one the layout equals is marked`() throws {
        var state = building()
        let wide = Template(name: "Wide", zones: [ZoneRect(0, 0, 0.7, 1), ZoneRect(0.7, 0, 0.3, 1)])
        let tall = Template(name: "Tall", zones: [ZoneRect(0, 0, 1, 0.5), ZoneRect(0, 0.5, 1, 0.5)])
        _ = state.handle(.chooseTemplate(tall, on: main))
        expectInvariantsHold(state)

        let model = try #require(BuildModePanelModel(state, userTemplates: [wide, tall]))

        #expect(model.templates.map(\.name) == templateNames + ["Wide", "Tall"])
        #expect(model.current == 8)
        #expect(model.templates.indices.filter(model.isYours) == [7, 8])
        #expect(!model.isYours(9))
    }

    @Test func `Save as template is offered while the build display has zones`() throws {
        var state = building()
        #expect(try #require(BuildModePanelModel(state)).canSaveTemplate)

        let configuration = state.currentConfiguration
        state.workspaces[0].arrangements[configuration]?.zoneLayout = nil

        #expect(try #require(BuildModePanelModel(state)).canSaveTemplate == false)
    }

    @Test
    func
        `while building on the AW2724HF the panel shows its workspace, marks its template and offers Save as template from its zones`()
        throws
    {
        var state = TwoDisplayDesk.focusedOnTheExternal()
        _ = state.handle(.setBuildMode(true))
        let thirds = try #require(BuiltInTemplates.all.firstIndex { $0.name == "Thirds" })
        _ = state.handle(.chooseTemplate(BuiltInTemplates.all[thirds], on: Fixtures.externalID))
        expectInvariantsHold(state)

        let model = try #require(BuildModePanelModel(state))

        #expect(model.workspace == WorkspaceID(rawValue: 2))
        #expect(model.number == 2)
        #expect(model.display == Fixtures.externalID)
        #expect(model.current == thirds)
        #expect(model.canSaveTemplate)

        state.workspaces[1].arrangements[state.currentConfiguration]?.zoneLayout = nil

        #expect(try #require(BuildModePanelModel(state)).canSaveTemplate == false)
    }

    @Test
    func
        `while building on the AW2724HF the panel lists its workspace's variants, marks the active one, offers New below nine and Delete above one`()
        throws
    {
        var state = TwoDisplayDesk.focusedOnTheExternal()
        let external = Fixtures.externalID
        _ = state.handle(.setBuildMode(true))
        expectInvariantsHold(state)

        var model = try #require(BuildModePanelModel(state))
        #expect(model.variants == ["Variant 1"])
        #expect(model.activeVariant == 0)
        #expect(model.canAddVariant)
        #expect(!model.canDeleteVariant)

        _ = state.handle(.addVariant(named: "stacked", on: external))
        _ = state.handle(.chooseVariant(0, on: external))
        expectInvariantsHold(state)
        model = try #require(BuildModePanelModel(state))
        #expect(model.variants == ["Variant 1", "stacked"])
        #expect(model.activeVariant == 0)
        #expect(model.canDeleteVariant)
        #expect(state.workspaces[0].variants.count == 1)

        for number in 3...9 { _ = state.handle(.addVariant(named: "v\(number)", on: external)) }
        model = try #require(BuildModePanelModel(state))
        #expect(model.variants.count == 9)
        #expect(model.activeVariant == 8)
        #expect(!model.canAddVariant)
    }

    @Test func `Delete workspace is offered only while another workspace is left`() throws {
        var state = building()
        #expect(try #require(BuildModePanelModel(state)).canDelete == false)

        _ = state.handle(.newWorkspace)
        _ = state.handle(.rename(WorkspaceID(rawValue: 2), to: "Mail"))
        expectInvariantsHold(state)

        #expect(try #require(BuildModePanelModel(state)).canDelete)
    }

    @Test func `on two displays Delete workspace is offered only once a third workspace is left`() throws {
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA)
        _ = state.handle(.setBuildMode(true))
        expectInvariantsHold(state)
        #expect(try #require(BuildModePanelModel(state)).canDelete == false)

        _ = state.handle(.newWorkspace)
        _ = state.handle(.rename(WorkspaceID(rawValue: 3), to: "Mail"))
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
        state.workspaces[0].arrangements[configuration]?.zoneLayout = ZoneLayout(zones: [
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

    @Test func `the zones list the build display's zones numbered from 1 with their accordion`() throws {
        var state = building()
        let zones = try #require(state.workspaces[0].arrangements[state.currentConfiguration]?.zoneLayout).zones
        _ = state.handle(.setAccordion(.horizontal, zone: zones[1].id, on: main))
        expectInvariantsHold(state)

        let model = try #require(BuildModePanelModel(state))

        #expect(
            model.zones == [
                BuildModePanelModel.ZoneRow(id: zones[0].id, number: 1, accordion: nil),
                BuildModePanelModel.ZoneRow(id: zones[1].id, number: 2, accordion: .horizontal),
            ])
    }

    @Test func `Halves with a marked zone matches no built-in template, and matches a template of yours saved from it`()
        throws
    {
        var state = building()
        let zones = try #require(state.workspaces[0].arrangements[state.currentConfiguration]?.zoneLayout).zones
        _ = state.handle(.setAccordion(.vertical, zone: zones[1].id, on: main))
        expectInvariantsHold(state)
        var settings = UserSettings()

        #expect(try #require(BuildModePanelModel(state)).current == nil)
        let saved = settings.saveTemplate(
            named: "Code stack", zones: state.activeZonesOnBuildDisplay ?? [],
            accordions: state.activeAccordionsOnBuildDisplay)
        #expect(saved)
        let model = try #require(BuildModePanelModel(state, userTemplates: settings.templates))
        #expect(model.current == BuiltInTemplates.all.count)
    }
}
