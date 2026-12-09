import CoreGraphics
import Foundation
import KokoCore
import KokoPlatform
import Testing

/// Save as template…, renaming and overwriting one of yours: the name
/// prompt, the settings they change and the file they write.
@MainActor
struct EngineTemplatesTests {
    private let laptop = Display(
        id: DisplayID(uuid: "37D8832A-2D66-02CA-B9F7-8F30A301B230", index: 0),
        frame: Frame(x: 0, y: 0, width: 1512, height: 982),
        visibleFrame: Frame(x: 0, y: 33, width: 1512, height: 949),
        isMain: true)
    private let halves = [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)]
    /// The variants copy the launch on the laptop writes: Workspace 1's one variant, in Halves.
    private var launchVariants: [Int: [VariantDefinition]] {
        [1: [VariantDefinition(name: "Variant 1", zones: halves)]]
    }

    /// The settings each save was handed, and the fields it was to write, in order.
    @MainActor
    private final class SavedSettings {
        let runtime = FakeRuntimeStateFile()

        func durableReceipt() throws -> UUID {
            let bytes = try #require(runtime.contents)
            return try #require(RuntimeStateCodec.variantMirrorIntent(in: bytes)?.id)
        }

        var all: [UserSettings] = []
        var fields: [Set<SettingsField>] = []
    }

    /// An Engine trusted from the start, launched on `displays` with
    /// `settings`, its saves recorded in `saved`; in build mode when
    /// `isBuilding`, after a click on the bare desktop at `focusing` makes
    /// that display the focused one. The launch's write of the variants
    /// copy is not recorded.
    private func launchedEngine(
        settings: UserSettings = UserSettings(), saved: SavedSettings, isBuilding: Bool = true,
        displays: [Display]? = nil, focusing: CGPoint? = nil
    ) async -> Engine {
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: displays ?? [laptop]), windowSystem: FakeWindowSystem(),
            runtimeStateFile: saved.runtime, bootSession: BootSessionID(rawValue: 1),
            trustSource: FakeTrustSource(initial: true), nativeTilingDetector: FakeNativeTilingDetector(initial: false),
            services: [], hud: FakeHUD(), scheduler: FakeScheduler(), settings: settings,
            saveSettings: { settings, fields in
                saved.all.append(settings)
                saved.fields.append(fields)
            })
        engine.watchTrustAndTiling()
        await engine.launching?.value
        if let focusing { engine.send(.pointer(.down(location: focusing, window: nil))) }
        if isBuilding { engine.send(.setBuildMode(true)) }
        engine.finish()
        await engine.run()
        await engine.settingsWriting?.value
        #expect(saved.fields.allSatisfy { $0 == [.variants] })
        saved.all = []
        saved.fields = []
        return engine
    }

    @Test func `a template with a zone off the unit square is never offered`() async {
        let saved = SavedSettings()
        let offScreen = Template(name: "Off screen", zones: [ZoneRect(5, 0, 0.5, 1)])
        let halves = Template(name: "Halves again", zones: [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)])
        let flat = Template(name: "Flat", zones: [ZoneRect(0, 0, 1, 0)])
        let engine = await launchedEngine(
            settings: UserSettings(templates: [offScreen, halves, flat]), saved: saved)

        #expect(engine.templates.map(\.name) == BuiltInTemplates.all.map(\.name) + ["Halves again"])
        #expect(engine.userTemplates.map(\.name) == ["Halves again"])
        // The bad ones stay in the settings, which koko never rewrites for them.
        #expect(engine.settings.templates.map(\.name) == ["Off screen", "Halves again", "Flat"])
        let panel = BuildModePanelModel(engine.state, userTemplates: engine.userTemplates)
        #expect(panel?.templates.map(\.name) == BuiltInTemplates.all.map(\.name) + ["Halves again"])
    }

    private func prompt(of engine: Engine) -> NamePromptModel? {
        NamePromptModel(
            engine.state, renaming: engine.renaming, isNamingTemplate: engine.isNamingTemplate,
            renamingTemplate: engine.renamingTemplate)
    }

    @Test
    func `saving keeps the zones under the typed name after the other settings, writes them and closes the prompt`()
        async throws
    {
        let saved = SavedSettings()
        let engine = await launchedEngine(settings: UserSettings(barTopInset: 54), saved: saved)

        let receipt = try saved.durableReceipt()
        engine.openSaveTemplate()
        #expect(prompt(of: engine)?.kind == .saveTemplate)
        engine.confirmSaveTemplate(named: " Mine ")
        await engine.settingsWriting?.value

        var expected = UserSettings(
            barTopInset: 54, templates: [Template(name: "Mine", zones: halves)], variants: launchVariants)
        expected.variantMirrorReceipt = receipt
        #expect(engine.settings == expected)
        #expect(saved.all == [expected])
        #expect(saved.fields == [[.templates]])
        #expect(!engine.isNamingTemplate)
        #expect(prompt(of: engine) == nil)
        let panel = BuildModePanelModel(engine.state, userTemplates: engine.settings.templates)
        #expect(panel?.templates.last?.name == "Mine")
    }

    @Test(arguments: ["", "  ", "halves", "Mine"])
    func `a blank or taken name keeps the prompt open and writes nothing`(name: String) async {
        let saved = SavedSettings()
        let mine = Template(name: "Mine", zones: [ZoneRect(0, 0, 1, 1)])
        let engine = await launchedEngine(settings: UserSettings(templates: [mine]), saved: saved)

        engine.openSaveTemplate()
        engine.confirmSaveTemplate(named: name)
        await engine.settingsWriting?.value

        #expect(engine.settings.templates == [mine])
        #expect(saved.all.isEmpty)
        #expect(engine.isNamingTemplate)
    }

    @Test func `Cancel closes the prompt and saves nothing`() async {
        let saved = SavedSettings()
        let engine = await launchedEngine(saved: saved)

        engine.openSaveTemplate()
        engine.cancelSaveTemplate()
        engine.confirmSaveTemplate(named: "Mine")
        await engine.settingsWriting?.value

        #expect(!engine.isNamingTemplate)
        #expect(engine.settings.templates.isEmpty)
        #expect(saved.all.isEmpty)
    }

    @Test func `outside build mode Save as template opens nothing`() async {
        let engine = await launchedEngine(saved: SavedSettings(), isBuilding: false)

        engine.openSaveTemplate()

        #expect(!engine.isNamingTemplate)
        #expect(prompt(of: engine) == nil)
    }

    @Test(arguments: [Event.setBuildMode(false), .switchTo(WorkspaceID(rawValue: 1))])
    func `leaving build mode closes the template prompt, and confirming then saves nothing`(event: Event) async {
        let saved = SavedSettings()
        let engine = await launchedEngine(saved: saved)

        engine.openSaveTemplate()
        await engine.process(event)
        engine.confirmSaveTemplate(named: "Mine")
        await engine.settingsWriting?.value

        #expect(!engine.isNamingTemplate)
        #expect(prompt(of: engine) == nil)
        #expect(saved.all.isEmpty)
    }

    /// Build mode on the MacBook of fixture A: `koko new` on the AW2724HF
    /// switches only that display, so build mode and the prompt stay; a
    /// switch on the MacBook then ends build mode and closes it.
    @Test(arguments: ["template", "variant"])
    func `the template and variant prompts close only when build mode ends, not on a switch of another display`(
        kind: String
    ) async {
        let engine = await launchedEngine(saved: SavedSettings(), displays: OwnerDisplays.arrangementA)
        let macBook = OwnerDisplays.macBookID
        #expect(engine.state.desk.buildDisplay == macBook)
        let isOpen = { kind == "template" ? engine.isNamingTemplate : engine.isNamingVariant }
        if kind == "template" { engine.openSaveTemplate() } else { engine.openNewVariant() }
        #expect(isOpen())

        await engine.process(.createWorkspace(name: nil, display: OwnerDisplays.externalID))

        #expect(engine.state.desk.shown[OwnerDisplays.externalID] == WorkspaceID(rawValue: 3))
        #expect(engine.state.desk.buildDisplay == macBook)
        #expect(isOpen())

        await engine.process(.switchTo(WorkspaceID(rawValue: 2), display: macBook))

        #expect(engine.state.desk.view == .normal)
        #expect(!isOpen())
    }

    @Test func `Rename closes the template prompt, and Save as template closes the rename prompt`() async {
        let engine = await launchedEngine(saved: SavedSettings())

        engine.openSaveTemplate()
        engine.openRename()
        #expect(!engine.isNamingTemplate)
        #expect(prompt(of: engine)?.kind == .rename)

        engine.openSaveTemplate()
        #expect(engine.renaming == nil)
        #expect(prompt(of: engine)?.kind == .saveTemplate)
    }

    @Test func `renaming one of yours keeps its zones under the typed name, writes the settings and closes the prompt`()
        async throws
    {
        let saved = SavedSettings()
        let mine = Template(name: "Mine", zones: [ZoneRect(0, 0, 1, 1)])
        let engine = await launchedEngine(settings: UserSettings(barTopInset: 54, templates: [mine]), saved: saved)

        let receipt = try saved.durableReceipt()
        engine.openRenameTemplate(named: "Mine")
        #expect(prompt(of: engine)?.kind == .renameTemplate)
        #expect(prompt(of: engine)?.text == "Mine")
        engine.confirmRenameTemplate(to: " Focus ")
        await engine.settingsWriting?.value

        var expected = UserSettings(
            barTopInset: 54, templates: [Template(name: "Focus", zones: mine.zones)], variants: launchVariants)
        expected.variantMirrorReceipt = receipt
        #expect(engine.settings == expected)
        #expect(saved.all == [expected])
        #expect(saved.fields == [[.templates]])
        #expect(engine.renamingTemplate == nil)
        #expect(prompt(of: engine) == nil)
    }

    @Test(arguments: ["", "  ", "halves", "Other"])
    func `renaming to a blank or taken name keeps the prompt open and writes nothing`(name: String) async {
        let saved = SavedSettings()
        let yours = [Template(name: "Mine", zones: [ZoneRect(0, 0, 1, 1)]), Template(name: "Other", zones: halves)]
        let engine = await launchedEngine(settings: UserSettings(templates: yours), saved: saved)

        engine.openRenameTemplate(named: "Mine")
        engine.confirmRenameTemplate(to: name)
        await engine.settingsWriting?.value

        #expect(engine.settings.templates == yours)
        #expect(saved.all.isEmpty)
        #expect(engine.renamingTemplate == "Mine")
    }

    @Test func `Cancel closes the template's rename prompt and renames nothing`() async {
        let saved = SavedSettings()
        let mine = Template(name: "Mine", zones: [ZoneRect(0, 0, 1, 1)])
        let engine = await launchedEngine(settings: UserSettings(templates: [mine]), saved: saved)

        engine.openRenameTemplate(named: "Mine")
        engine.cancelRenameTemplate()
        engine.confirmRenameTemplate(to: "Focus")
        await engine.settingsWriting?.value

        #expect(prompt(of: engine) == nil)
        #expect(engine.settings.templates == [mine])
        #expect(saved.all.isEmpty)
    }

    @Test func `a template's name in another case opens the rename prompt with its own name`() async {
        let mine = Template(name: "Mine", zones: [ZoneRect(0, 0, 1, 1)])
        let engine = await launchedEngine(settings: UserSettings(templates: [mine]), saved: SavedSettings())

        engine.openRenameTemplate(named: "mine")

        #expect(engine.renamingTemplate == "Mine")
        #expect(prompt(of: engine)?.text == "Mine")
    }

    @Test
    func `with the build display on the AW2724HF, Save and Overwrite write the zones of the workspace shown there`()
        async throws
    {
        let saved = SavedSettings()
        let mine = Template(name: "Mine", zones: [ZoneRect(0, 0, 1, 1)])
        let external = OwnerDisplays.externalID
        let engine = await launchedEngine(
            settings: UserSettings(templates: [mine]), saved: saved, displays: OwnerDisplays.arrangementA,
            focusing: CGPoint(x: 1500, y: -100))
        #expect(engine.state.desk.buildDisplay == external)
        let tall = [ZoneRect(0, 0, 1, 0.5), ZoneRect(0, 0.5, 1, 0.5)]
        await engine.process(.chooseTemplate(Template(name: "Tall", zones: tall), on: external))
        #expect(
            engine.state.shownWorkspace(on: OwnerDisplays.macBookID)?.arrangements[engine.state.currentConfiguration]?
                .zoneLayout?.zones.map(\.rect) == halves)

        let receipt = try saved.durableReceipt()
        engine.openSaveTemplate()
        #expect(prompt(of: engine)?.display == external)
        engine.confirmSaveTemplate(named: "Tall here")
        await engine.settingsWriting?.value
        engine.overwriteTemplate(named: "Mine")
        await engine.settingsWriting?.value

        var expected = UserSettings(
            templates: [Template(name: "Mine", zones: tall), Template(name: "Tall here", zones: tall)],
            variants: [
                1: [VariantDefinition(name: "Variant 1", zones: halves)],
                2: [VariantDefinition(name: "Variant 1", zones: tall)],
            ])
        expected.variantMirrorReceipt = receipt
        #expect(engine.settings == expected)
        #expect(saved.all.last == expected)
    }

    @Test(arguments: [("Halves", true), ("Nope", true), ("Mine", false)])
    func `a built-in template, an unknown one, or any outside build mode gets no rename prompt`(
        name: String, isBuilding: Bool
    ) async {
        let mine = Template(name: "Mine", zones: [ZoneRect(0, 0, 1, 1)])
        let engine = await launchedEngine(
            settings: UserSettings(templates: [mine]), saved: SavedSettings(), isBuilding: isBuilding)

        engine.openRenameTemplate(named: name)

        #expect(engine.renamingTemplate == nil)
        #expect(prompt(of: engine) == nil)
    }

    @Test func `Save and Overwrite write the accordion marks of the build display's layout`() async throws {
        let saved = SavedSettings()
        let engine = await launchedEngine(saved: saved)
        let zones = try #require(
            engine.state.workspaces.first?.arrangements[engine.state.currentConfiguration]?.zoneLayout
        ).zones
        await engine.process(.setAccordion(.vertical, zone: zones[1].id, on: laptop.id))

        engine.openSaveTemplate()
        engine.confirmSaveTemplate(named: "Code stack")
        await engine.settingsWriting?.value

        let vertical = TemplateAccordion(zone: 2, direction: .vertical)
        #expect(engine.settings.templates == [Template(name: "Code stack", zones: halves, accordions: [vertical])])
        #expect(saved.all.last?.templates == engine.settings.templates)

        await engine.process(.setAccordion(.horizontal, zone: zones[0].id, on: laptop.id))
        engine.overwriteTemplate(named: "Code stack")
        await engine.settingsWriting?.value

        let both = [TemplateAccordion(zone: 1, direction: .horizontal), vertical]
        #expect(engine.settings.templates == [Template(name: "Code stack", zones: halves, accordions: both)])
        #expect(saved.all.last?.templates == engine.settings.templates)
        #expect(saved.fields.last == [.templates])
    }

    @Test func `overwriting one of yours keeps its name and place with the zones on the main display, and writes them`()
        async throws
    {
        let saved = SavedSettings()
        let yours = [Template(name: "Mine", zones: [ZoneRect(0, 0, 1, 1)]), Template(name: "Other", zones: halves)]
        let engine = await launchedEngine(settings: UserSettings(templates: yours), saved: saved)
        let tall = [ZoneRect(0, 0, 1, 0.5), ZoneRect(0, 0.5, 1, 0.5)]
        await engine.process(.chooseTemplate(Template(name: "Tall", zones: tall), on: laptop.id))

        let receipt = try saved.durableReceipt()
        engine.overwriteTemplate(named: "Mine")
        await engine.settingsWriting?.value

        var expected = UserSettings(
            templates: [Template(name: "Mine", zones: tall), yours[1]],
            variants: [1: [VariantDefinition(name: "Variant 1", zones: tall)]])
        expected.variantMirrorReceipt = receipt
        #expect(engine.settings == expected)
        // The template choice wrote the variants copy first.
        #expect(saved.all.last == expected)
        #expect(saved.fields == [[.variants], [.templates]])
        let panel = BuildModePanelModel(engine.state, userTemplates: engine.settings.templates)
        #expect(panel?.current == BuiltInTemplates.all.count)
    }

    @Test(arguments: [("Halves", true), ("Nope", true), ("Mine", false)])
    func `a built-in template, an unknown one, or any outside build mode is not overwritten`(
        name: String, isBuilding: Bool
    ) async {
        let saved = SavedSettings()
        let mine = Template(name: "Mine", zones: [ZoneRect(0, 0, 1, 1)])
        let engine = await launchedEngine(
            settings: UserSettings(templates: [mine]), saved: saved, isBuilding: isBuilding)

        engine.overwriteTemplate(named: name)
        await engine.settingsWriting?.value

        #expect(engine.settings.templates == [mine])
        #expect(saved.all.isEmpty)
    }

    @Test(arguments: [Event.setBuildMode(false), .switchTo(WorkspaceID(rawValue: 1))])
    func `leaving build mode closes the template's rename prompt, and confirming then renames nothing`(
        event: Event
    ) async {
        let saved = SavedSettings()
        let mine = Template(name: "Mine", zones: [ZoneRect(0, 0, 1, 1)])
        let engine = await launchedEngine(settings: UserSettings(templates: [mine]), saved: saved)

        engine.openRenameTemplate(named: "Mine")
        await engine.process(event)
        engine.confirmRenameTemplate(to: "Focus")
        await engine.settingsWriting?.value

        #expect(engine.renamingTemplate == nil)
        #expect(prompt(of: engine) == nil)
        #expect(saved.all.isEmpty)
    }

    @Test func `Rename and Save as template close the template's rename prompt, and it closes theirs`() async {
        let mine = Template(name: "Mine", zones: [ZoneRect(0, 0, 1, 1)])
        let engine = await launchedEngine(settings: UserSettings(templates: [mine]), saved: SavedSettings())

        engine.openRenameTemplate(named: "Mine")
        engine.openRename()
        #expect(engine.renamingTemplate == nil)
        #expect(prompt(of: engine)?.kind == .rename)

        engine.openRenameTemplate(named: "Mine")
        #expect(engine.renaming == nil)
        #expect(prompt(of: engine)?.kind == .renameTemplate)

        engine.openSaveTemplate()
        #expect(engine.renamingTemplate == nil)
        #expect(prompt(of: engine)?.kind == .saveTemplate)

        engine.openRenameTemplate(named: "Mine")
        #expect(!engine.isNamingTemplate)
        #expect(prompt(of: engine)?.kind == .renameTemplate)
    }
}
