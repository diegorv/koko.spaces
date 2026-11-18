import KokoCore
import KokoPlatform
import Testing

@MainActor
struct EngineTrustTests {
    private let trustSource = FakeTrustSource(initial: false)
    private let tilingDetector = FakeNativeTilingDetector(initial: false)
    private let observers = FakeService()
    private let hotkeys = FakeService()
    private let hud = FakeHUD()

    private func makeEngine() -> Engine {
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: []), windowSystem: FakeWindowSystem(),
            runtimeStateFile: FakeRuntimeStateFile(),
            bootSession: BootSessionID(rawValue: 1), trustSource: trustSource, nativeTilingDetector: tilingDetector,
            services: [observers, hotkeys], hud: hud, scheduler: FakeScheduler())
        engine.watchTrustAndTiling()
        return engine
    }

    @Test func `no service starts while untrusted`() {
        let engine = makeEngine()
        trustSource.report(false)

        #expect(engine.trust == .untrusted)
        #expect(observers.calls == [])
        #expect(hotkeys.calls == [])
        #expect(hud.announcements == [])
    }

    @Test func `services start exactly once on the grant edge`() {
        let engine = makeEngine()

        trustSource.report(true)
        trustSource.report(true)

        #expect(engine.trust == .trusted)
        #expect(observers.calls == [.start])
        #expect(hotkeys.calls == [.start])
    }

    @Test func `services stop on revocation and start again on a second grant`() {
        let engine = makeEngine()

        trustSource.report(true)
        trustSource.report(false)
        #expect(engine.trust == .revoked)
        #expect(observers.calls == [.start, .stop])
        #expect(hud.announcements == [Engine.grantTip])

        trustSource.report(false)
        trustSource.report(true)
        #expect(engine.trust == .trusted)
        #expect(observers.calls == [.start, .stop, .start])
        #expect(hotkeys.calls == [.start, .stop, .start])
        #expect(hud.announcements == [Engine.grantTip, Engine.grantTip])
    }

    @Test func `the grant edge produces exactly one announcement with the tip's exact text`() {
        let engine = makeEngine()

        trustSource.report(true)
        trustSource.report(true)

        #expect(engine.trust == .trusted)
        #expect(hud.announcements == ["Drag a window to see zones. Hold ⇧ to place it freely."])
    }

    @Test func `launching already trusted starts the services without the tip`() {
        trustSource.initial = true
        let engine = makeEngine()

        #expect(engine.trust == .trusted)
        #expect(observers.calls == [.start])
        #expect(hud.announcements == [])
    }

    @Test func `the native-tiling state follows the detector`() {
        tilingDetector.initial = true
        let engine = makeEngine()
        #expect(engine.isNativeTilingOn)

        tilingDetector.report(false)
        #expect(!engine.isNativeTilingOn)
    }
}
