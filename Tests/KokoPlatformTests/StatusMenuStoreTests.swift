import CoreGraphics
import KokoCore
import KokoPlatform
import Observation
import Testing

@MainActor
struct StatusMenuStoreTests {
    private let laptop = Display(
        id: DisplayID(uuid: "37D8832A-2D66-02CA-B9F7-8F30A301B230", index: 0),
        frame: Frame(x: 0, y: 0, width: 1512, height: 982),
        visibleFrame: Frame(x: 0, y: 33, width: 1512, height: 949),
        isMain: true)
    private static let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let windowSystem = FakeWindowSystem(apps: [
        ObservedApp(
            bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: 501, processStart: 5_010,
            activationPolicy: .regular, isKoko: false,
            answer: .answered([
                WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 11, frame: terminalFrame)
            ]))
    ])

    /// Set from `withObservationTracking`'s onChange, which may run on any thread.
    private final class Flag: @unchecked Sendable {
        var isRaised = false
    }

    /// A launched Engine whose event loop runs until `finish`, so events
    /// sent later are handled while the test watches.
    private func runningEngine() async -> (Engine, Task<Void, Never>) {
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: [laptop]), windowSystem: windowSystem,
            runtimeStateFile: FakeRuntimeStateFile(), bootSession: BootSessionID(rawValue: 1),
            trustSource: FakeTrustSource(initial: true), nativeTilingDetector: FakeNativeTilingDetector(initial: false),
            services: [], hud: FakeHUD(), scheduler: FakeScheduler())
        engine.watchTrustAndTiling()
        await engine.launching?.value
        let running = Task { await engine.run() }
        await waitUntil { engine.state.isLaunched }
        return (engine, running)
    }

    private func store(of engine: Engine) -> StatusMenuStore {
        StatusMenuStore { StatusMenuModel(state: engine.state, trust: engine.trust, isNativeTilingOn: false) }
    }

    /// Lets the main actor run other tasks until `condition` holds.
    private func waitUntil(_ condition: () -> Bool) async {
        while !condition() { await Task.yield() }
    }

    @Test func `a mouse-down that changes only what the menu does not show leaves the menu alone`() async {
        let (engine, running) = await runningEngine()
        let menu = store(of: engine)
        let invalidated = Flag()
        withObservationTracking {
            _ = menu.model
        } onChange: {
            invalidated.isRaised = true
        }

        // The session mouse tap sees every click, the menu's own too: one over
        // Terminal's window arms a drag, which the menu does not show.
        let terminal = WindowListEntry(windowID: 11, pid: 501, layer: 0, bounds: Self.terminalFrame)
        engine.send(.pointer(.down(location: CGPoint(x: 100, y: 100), window: terminal)))
        await waitUntil { engine.state.drag != .idle }
        engine.finish()
        await running.value

        #expect(!invalidated.isRaised)
    }

    @Test func `the menu follows a change it shows`() async {
        let (engine, running) = await runningEngine()
        let menu = store(of: engine)
        let before = menu.model

        engine.choose(.newWorkspace)
        await waitUntil { menu.model != before }
        engine.finish()
        await running.value

        #expect(menu.model == StatusMenuModel(state: engine.state, trust: engine.trust, isNativeTilingOn: false))
    }
}
