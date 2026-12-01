import KokoCore
import KokoPlatform
import Testing

@MainActor
struct AuditVariantConfirmationTests {
    @Test func aQueuedDeletionCannotChangeWhichVariantThePanelDeletes() async throws {
        let frame = Frame(x: 0, y: 0, width: 1512, height: 982)
        let screen = Display(id: DisplayID(uuid: "37D8832A-2D66-02CA-B9F7-8F30A301B230", index: 0),
                             frame: frame, visibleFrame: frame, isMain: true)
        let engine = Engine(displayProvider: FakeDisplayProvider(displays: [screen]), windowSystem: FakeWindowSystem(apps: []),
                            runtimeStateFile: FakeRuntimeStateFile(), bootSession: BootSessionID(rawValue: 1),
                            trustSource: FakeTrustSource(initial: true), nativeTilingDetector: FakeNativeTilingDetector(initial: false),
                            services: [], hud: FakeHUD(), scheduler: FakeScheduler())
        let loop = Task { await engine.run() }
        engine.watchTrustAndTiling()
        await engine.launching?.value
        engine.send(.setBuildMode(true))
        engine.send(.addVariant(named: "Personal", on: screen.id))
        engine.send(.addVariant(named: "Production", on: screen.id))
        _ = await engine.read { _, _ in true }

        let workspace = try #require(engine.state.shownWorkspace(on: screen.id))
        let askedIndex = 1
        let askedName = workspace.variants[askedIndex].name
        #expect(askedName == "Personal")

        // CLI variant-delete's resolved event is ahead of the panel action.
        engine.send(.removeVariant(0, in: workspace.id))
        if engine.state.isVariant(askedIndex, named: askedName, ofWorkspace: workspace.id, shownOn: screen.id) {
            engine.send(.deleteVariant(askedIndex, on: screen.id))
        }
        _ = await engine.read { _, _ in true }
        let survivors = engine.state.shownWorkspace(on: screen.id)?.variants.map(\.name)
        engine.finish()
        await loop.value
        #expect(survivors?.contains("Production") == true)
    }
}
