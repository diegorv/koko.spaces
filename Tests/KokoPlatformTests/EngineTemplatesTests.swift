import KokoCore
import KokoPlatform
import Testing

/// Save as template…: the name prompt, the settings it changes and the file it writes.
@MainActor
struct EngineTemplatesTests {
    private let laptop = Display(
        id: DisplayID(uuid: "37D8832A-2D66-02CA-B9F7-8F30A301B230", index: 0),
        frame: Frame(x: 0, y: 0, width: 1512, height: 982),
        visibleFrame: Frame(x: 0, y: 33, width: 1512, height: 949),
        isMain: true)
    private let halves = [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)]

    /// The settings each save was handed, in order.
    @MainActor
    private final class SavedSettings {
        var all: [UserSettings] = []
    }

    /// An Engine trusted from the start, launched with `settings`, its saves
    /// recorded in `saved`; in build mode when `isBuilding`.
    private func launchedEngine(
        settings: UserSettings = UserSettings(), saved: SavedSettings, isBuilding: Bool = true
    ) async -> Engine {
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: [laptop]), windowSystem: FakeWindowSystem(),
            runtimeStateFile: FakeRuntimeStateFile(), bootSession: BootSessionID(rawValue: 1),
            trustSource: FakeTrustSource(initial: true), nativeTilingDetector: FakeNativeTilingDetector(initial: false),
            services: [], hud: FakeHUD(), scheduler: FakeScheduler(), settings: settings,
            saveSettings: { saved.all.append($0) })
        engine.watchTrustAndTiling()
        await engine.launching?.value
        if isBuilding { engine.send(.setBuildMode(true)) }
        engine.finish()
        await engine.run()
        return engine
    }

    private func prompt(of engine: Engine) -> NamePromptModel? {
        NamePromptModel(engine.state, renaming: engine.renaming, isNamingTemplate: engine.isNamingTemplate)
    }

    @Test
    func `saving keeps the zones under the typed name after the other settings, writes them and closes the prompt`()
        async
    {
        let saved = SavedSettings()
        let engine = await launchedEngine(settings: UserSettings(barTopInset: 54), saved: saved)

        engine.openSaveTemplate()
        #expect(prompt(of: engine)?.kind == .saveTemplate)
        engine.confirmSaveTemplate(named: " Mine ")
        await engine.settingsWriting?.value

        let expected = UserSettings(barTopInset: 54, templates: [Template(name: "Mine", zones: halves)])
        #expect(engine.settings == expected)
        #expect(saved.all == [expected])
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
}
