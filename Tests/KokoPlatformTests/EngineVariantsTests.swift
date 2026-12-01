import CoreGraphics
import KokoCore
import KokoPlatform
import Testing

/// The variants on the Engine's side: the settings.json copy it sends at
/// launch and writes after each change, and the New variant… and Rename…
/// prompts.
@MainActor
struct EngineVariantsTests {
    private let laptop = Display(
        id: DisplayID(uuid: "37D8832A-2D66-02CA-B9F7-8F30A301B230", index: 0),
        frame: Frame(x: 0, y: 0, width: 1512, height: 982),
        visibleFrame: Frame(x: 0, y: 33, width: 1512, height: 949),
        isMain: true)
    private let halves = [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)]
    private let full = [ZoneRect(0, 0, 1, 1)]

    /// The settings each save was handed and the fields it was to write, and every event handled, in order.
    @MainActor
    private final class Record {
        var settings: [UserSettings] = []
        var fields: [Set<SettingsField>] = []
        var events: [Event] = []
        /// The Engine's event loop, running for the whole test.
        var loop: Task<Void, Never>?
    }

    /// Terminal's window 11 on the laptop.
    private var windowSystem: FakeWindowSystem {
        FakeWindowSystem(apps: [
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: 501, processStart: 5_010,
                activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(
                        role: "AXWindow", subrole: "AXStandardWindow", windowID: 11,
                        frame: Frame(x: 40, y: 60, width: 600, height: 400))
                ]))
        ])
    }

    private func makeEngine(settings: UserSettings, record: Record, trusted: Bool = true) -> Engine {
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: [laptop]), windowSystem: windowSystem,
            runtimeStateFile: FakeRuntimeStateFile(), bootSession: BootSessionID(rawValue: 1),
            trustSource: FakeTrustSource(initial: trusted),
            nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: FakeHUD(),
            scheduler: FakeScheduler(), settings: settings,
            saveSettings: { settings, fields in
                record.settings.append(settings)
                record.fields.append(fields)
            })
        engine.didHandle = { event, _ in record.events.append(event) }
        return engine
    }

    /// An Engine launched on the laptop with `settings`, its loop running,
    /// building there when `isBuilding`.
    private func launchedEngine(
        settings: UserSettings = UserSettings(), record: Record, isBuilding: Bool = true
    ) async -> Engine {
        let engine = makeEngine(settings: settings, record: record)
        record.loop = Task { await engine.run() }
        engine.watchTrustAndTiling()
        await engine.launching?.value
        if isBuilding { engine.send(.setBuildMode(true)) }
        await settle(engine)
        return engine
    }

    /// Waits until the loop has handled every event sent and the settings
    /// writes they started are done.
    private func settle(_ engine: Engine) async {
        while engine.queuedEventCount > 0 { await Task.yield() }
        await engine.settingsWriting?.value
    }

    /// Sends `event` and waits for it to be handled.
    private func send(_ engine: Engine, _ event: Event) async {
        engine.send(event)
        await settle(engine)
    }

    /// Ends the loop.
    private func stop(_ engine: Engine, _ record: Record) async {
        engine.finish()
        await record.loop?.value
    }

    private func prompt(of engine: Engine) -> NamePromptModel? {
        NamePromptModel(
            engine.state, renaming: engine.renaming, isNamingTemplate: engine.isNamingTemplate,
            renamingTemplate: engine.renamingTemplate, isNamingVariant: engine.isNamingVariant,
            renamingVariant: engine.renamingVariant)
    }

    // MARK: The settings.json copy

    @Test(.timeLimit(.minutes(1))) func `the launch sends the settings' variants and writes the first launch's copy`()
        async throws
    {
        let record = Record()
        let variants = [1: [VariantDefinition(name: "stacked", zones: full)]]

        let engine = await launchedEngine(
            settings: UserSettings(variants: variants, pointerFollowsDisplay: false), record: record,
            isBuilding: false)

        // The settings' accordion padding, waiting place times and
        // pointerFollowsDisplay go first, so the launch lays out, captures
        // and keeps them.
        #expect(record.events.first == .setAccordionPadding(AccordionPadding.defaultPoints))
        #expect(record.events.dropFirst().first == .setWaitingPlaceSettings(WaitingPlaceSettings()))
        #expect(record.events.dropFirst(2).first == .setPointerFollowsDisplay(false))
        guard case .launched(_, _, _, let sent)? = record.events.dropFirst(3).first else {
            Issue.record("no launch")
            return
        }
        #expect(sent == variants)
        #expect(!engine.state.pointerFollowsDisplay)
        #expect(engine.state.workspaces.first?.variants.map(\.name) == ["stacked"])
        // The entry matches the state the launch made, so nothing is written.
        #expect(record.fields == [])

        let fresh = Record()
        let first = await launchedEngine(record: fresh, isBuilding: false)
        #expect(fresh.fields == [[.variants]])
        #expect(fresh.settings.last?.variants == [1: [VariantDefinition(name: "Variant 1", zones: halves)]])
        #expect(first.settings.variants == [1: [VariantDefinition(name: "Variant 1", zones: halves)]])
        await stop(engine, record)
        await stop(first, fresh)
    }

    @Test(.timeLimit(.minutes(1))) func `nothing is written before the launch`() async {
        let record = Record()
        let engine = makeEngine(settings: UserSettings(), record: record, trusted: false)
        record.loop = Task { await engine.run() }

        await send(engine, .cycleVariant)
        await send(engine, .setBuildMode(true))

        #expect(record.fields == [])
        #expect(!engine.state.isLaunched)
        await stop(engine, record)
    }

    @Test(.timeLimit(.minutes(1)))
    func `New, Rename and Delete, a template choice and a divider move each write exactly the variants`()
        async throws
    {
        let record = Record()
        let engine = await launchedEngine(record: record)
        record.settings = []
        record.fields = []

        engine.openNewVariant()
        engine.confirmNewVariant(named: "stacked")
        await settle(engine)
        #expect(record.fields == [[.variants]])
        #expect(
            record.settings.last?.variants == [
                1: [
                    VariantDefinition(name: "Variant 1", zones: halves),
                    VariantDefinition(name: "stacked", zones: halves),
                ]
            ])

        await send(
            engine, .chooseTemplate(try #require(BuiltInTemplates.all.first { $0.name == "Full" }), on: laptop.id))
        #expect(record.fields.count == 2)
        #expect(record.settings.last?.variants[1]?.last == VariantDefinition(name: "stacked", zones: full))

        engine.openRenameVariant(1)
        engine.confirmRenameVariant(to: "one zone")
        await settle(engine)
        #expect(record.fields.count == 3)
        #expect(record.settings.last?.variants[1]?.map(\.name) == ["Variant 1", "one zone"])

        await send(engine, .deleteVariant(1, on: laptop.id))
        #expect(record.fields.count == 4)
        #expect(record.settings.last?.variants == [1: [VariantDefinition(name: "Variant 1", zones: halves)]])

        // A divider move: Terminal snapped to the left half, which seats
        // nothing and writes nothing, then seated there with `--seat`, which
        // writes the variants, then resized to 60 percent.
        await send(engine, .setBuildMode(false))
        await send(engine, .activated(pid: 501, focusedWindow: 11))
        await send(engine, .putFrontWindowInZone(1))
        #expect(record.fields.count == 4)
        await send(engine, .putFrontWindowInZone(1, seats: true))
        #expect(record.fields.count == 5)
        #expect(
            record.settings.last?.variants[1]?.first?.seats == [
                VariantSeat(zone: 1, apps: [BundleID(rawValue: "com.apple.Terminal")])
            ])
        let start = Frame(x: 0, y: 33, width: 756, height: 949)
        let wider = Frame(x: 0, y: 33, width: 907.2, height: 949)
        let corner = CGPoint(x: wider.x + wider.width - 1, y: wider.y + wider.height - 1)
        let listed = WindowListEntry(windowID: 11, pid: 501, layer: 0, bounds: start)
        await send(engine, .pointer(.down(location: CGPoint(x: 755, y: 500), window: listed)))
        await send(engine, .pointer(.dragged(location: corner, frame: wider)))
        await send(engine, .pointer(.up(location: corner, frame: wider)))
        #expect(record.fields.count == 6)
        #expect(record.fields.allSatisfy { $0 == [.variants] })
        let zones = try #require(record.settings.last?.variants[1]?.first?.zones)
        #expect(abs(zones[0].w - 0.6) < 1e-9)
        await stop(engine, record)
    }

    @Test(.timeLimit(.minutes(1))) func `an event that changes no definition writes nothing`() async {
        let record = Record()
        let engine = await launchedEngine(record: record)
        let before = record.fields

        await send(engine, .setBuildMode(false))
        await send(engine, .cycleVariant)
        await send(engine, .activated(pid: 501, focusedWindow: 11))

        #expect(record.fields == before)
        await stop(engine, record)
    }

    // MARK: The prompts

    @Test(.timeLimit(.minutes(1)))
    func `New variant… is pre-filled with the lowest free name and adds the variant on confirm`() async throws {
        let record = Record()
        let engine = await launchedEngine(record: record)

        engine.openNewVariant()

        #expect(prompt(of: engine)?.kind == .newVariant)
        #expect(prompt(of: engine)?.text == "Variant 2")
        engine.confirmNewVariant(named: " stacked ")
        await settle(engine)
        #expect(!engine.isNamingVariant)
        #expect(engine.state.workspaces.first?.variants.map(\.name) == ["Variant 1", "stacked"])
        await stop(engine, record)
    }

    @Test(.timeLimit(.minutes(1)), arguments: ["", "   ", "variant 1"])
    func `a refused variant name keeps the prompt open and sends nothing`(name: String) async {
        let record = Record()
        let engine = await launchedEngine(record: record)
        let handled = record.events.count

        engine.openNewVariant()
        engine.confirmNewVariant(named: name)
        await settle(engine)
        #expect(engine.isNamingVariant)
        #expect(record.events.count == handled)

        engine.cancelNewVariant()
        engine.openRenameVariant(0)
        await send(engine, .addVariant(named: "other", on: laptop.id))
        engine.openRenameVariant(0)
        let renamed = record.events.count
        engine.confirmRenameVariant(to: name == "variant 1" ? "OTHER" : name)
        await settle(engine)
        #expect(engine.renamingVariant == 0)
        #expect(record.events.count == renamed)
        await stop(engine, record)
    }

    @Test(.timeLimit(.minutes(1))) func `a variant's own name in another case renames it`() async {
        let record = Record()
        let engine = await launchedEngine(record: record)

        engine.openRenameVariant(0)
        #expect(prompt(of: engine)?.kind == .renameVariant)
        #expect(prompt(of: engine)?.text == "Variant 1")
        engine.confirmRenameVariant(to: "VARIANT 1")
        await settle(engine)

        #expect(engine.renamingVariant == nil)
        #expect(engine.state.workspaces.first?.variants.map(\.name) == ["VARIANT 1"])
        await stop(engine, record)
    }

    @Test(.timeLimit(.minutes(1)), arguments: [Event.setBuildMode(false), .toggleBuildMode])
    func `leaving build mode closes the variant prompts`(event: Event) async {
        let record = Record()
        let engine = await launchedEngine(record: record)
        engine.openNewVariant()
        #expect(engine.isNamingVariant)
        await send(engine, event)
        #expect(!engine.isNamingVariant)

        await send(engine, .setBuildMode(true))
        engine.openRenameVariant(0)
        #expect(engine.renamingVariant == 0)
        await send(engine, event)
        #expect(engine.renamingVariant == nil)
        await stop(engine, record)
    }

    @Test(.timeLimit(.minutes(1))) func `a change to the variant list closes the variant's rename prompt`() async {
        let record = Record()
        let engine = await launchedEngine(record: record)
        await send(engine, .addVariant(named: "stacked", on: laptop.id))
        engine.openRenameVariant(1)
        #expect(engine.renamingVariant == 1)

        // The panel stays clickable while the prompt is open; "stacked" is now at index 0.
        await send(engine, .deleteVariant(0, on: laptop.id))

        #expect(engine.renamingVariant == nil)
        await stop(engine, record)
    }

    @Test(.timeLimit(.minutes(1))) func `opening a variant prompt closes the other prompts, and they close it`() async {
        let record = Record()
        let engine = await launchedEngine(record: record)

        engine.openSaveTemplate()
        engine.openNewVariant()
        #expect(!engine.isNamingTemplate)
        engine.openRenameVariant(0)
        #expect(!engine.isNamingVariant)
        engine.openSaveTemplate()
        #expect(engine.renamingVariant == nil)
        #expect(engine.isNamingTemplate)
        await stop(engine, record)
    }

    @Test(.timeLimit(.minutes(1))) func `the variant prompts do not open outside build mode or past nine variants`()
        async
    {
        let record = Record()
        let engine = await launchedEngine(record: record, isBuilding: false)

        engine.openNewVariant()
        engine.openRenameVariant(0)
        #expect(!engine.isNamingVariant)
        #expect(engine.renamingVariant == nil)

        await send(engine, .setBuildMode(true))
        for number in 2...9 { await send(engine, .addVariant(named: "Variant \(number)", on: laptop.id)) }
        engine.openNewVariant()
        #expect(!engine.isNamingVariant)
        await stop(engine, record)
    }

    // MARK: Restore Default Hotkeys and Restore Defaults

    @Test(.timeLimit(.minutes(1)))
    func `restoring the default hotkeys and appearance keeps the variants and does not write them`() async {
        let record = Record()
        let engine = await launchedEngine(record: record)
        let variants = engine.settings.variants

        engine.restoreDefaultHotkeys()
        engine.restoreDefaultAppearance()
        await engine.settingsWriting?.value

        #expect(engine.settings.variants == variants)
        #expect(record.fields.suffix(2) == [[.hotkeys], [.focusBorderWidth, .accordionPadding]])
        await stop(engine, record)
    }
}
