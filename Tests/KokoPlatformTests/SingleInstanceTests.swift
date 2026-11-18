import KokoCore
import KokoPlatform
import Testing

@MainActor
struct SingleInstanceTests {
    private let file = FakeRuntimeStateFile()

    /// An Engine that would launch at once: trusted from the start.
    private func makeEngine() -> Engine {
        Engine(
            displayProvider: FakeDisplayProvider(displays: []), windowSystem: FakeWindowSystem(),
            runtimeStateFile: file, bootSession: BootSessionID(rawValue: 1),
            trustSource: FakeTrustSource(initial: true),
            nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: FakeHUD(),
            scheduler: FakeScheduler())
    }

    @Test
    func `with another instance running, the running one is asked to show itself, nothing is read and the launch ends`()
    {
        let detector = FakeInstanceDetector(isAnotherRunning: true)
        let engine = makeEngine()

        let isLaunching = SingleInstance.launch(detector: detector) { engine.start() }

        #expect(isLaunching == false)
        #expect(detector.showRequests == 1)
        #expect(engine.launching == nil)
        #expect(file.readCount == 0)
    }

    @Test func `with no other instance the app starts and reads the runtime state`() async {
        let detector = FakeInstanceDetector(isAnotherRunning: false)
        let engine = makeEngine()

        let isLaunching = SingleInstance.launch(detector: detector) { engine.start() }
        await engine.launching?.value
        engine.finish()

        #expect(isLaunching)
        #expect(detector.showRequests == 0)
        #expect(file.readCount == 1)
    }
}
