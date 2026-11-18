import KokoCore
import KokoPlatform
import Testing

@MainActor
struct EngineTests {
    private let laptop = Display(
        id: DisplayID(uuid: "37D8832A-2D66-02CA-B9F7-8F30A301B230", index: 0),
        frame: Frame(x: 0, y: 0, width: 1512, height: 982),
        visibleFrame: Frame(x: 0, y: 33, width: 1512, height: 949),
        isMain: true)
    private let monitor = Display(
        id: DisplayID(uuid: "5E3B2C1A-0F9D-4E8B-A7C6-1D2E3F4A5B6C", index: 0),
        frame: Frame(x: 0, y: 0, width: 2560, height: 1440),
        visibleFrame: Frame(x: 0, y: 25, width: 2560, height: 1415),
        isMain: true)
    private let bootSession = BootSessionID(rawValue: 1_763_337_600_000_000)

    private func makeEngine() -> Engine {
        Engine(
            displayProvider: FakeDisplayProvider(displays: [laptop]), bootSession: bootSession,
            trustSource: FakeTrustSource(initial: true), nativeTilingDetector: FakeNativeTilingDetector(initial: false),
            services: [], hud: FakeHUD())
    }

    @Test func `launching sends a first launch with the displays and the boot session`() async {
        let engine = makeEngine()

        engine.launch()
        engine.finish()
        await engine.run()

        var expected = WorkspaceState()
        _ = expected.handle(
            .launched(persisted: nil, observation: Observation(displays: [laptop]), bootSession: bootSession))
        #expect(engine.state == expected)
        #expect(engine.state.invariantViolations() == [])
    }

    @Test func `events sent in order are handled in that order and the published state is the reducer's result`()
        async
    {
        let engine = makeEngine()
        let later = Event.launched(
            persisted: nil, observation: Observation(displays: [monitor]), bootSession: BootSessionID(rawValue: 2))

        engine.launch()
        engine.send(later)
        engine.finish()
        await engine.run()

        var expected = WorkspaceState()
        _ = expected.handle(
            .launched(persisted: nil, observation: Observation(displays: [laptop]), bootSession: bootSession))
        _ = expected.handle(later)
        #expect(engine.state == expected)
        #expect(engine.state.displays == [monitor])
        #expect(engine.state.bootSession == BootSessionID(rawValue: 2))
    }
}
