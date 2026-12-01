import KokoCore
import KokoPlatform
import Testing

/// A window that fills a waiting place in a hidden workspace while koko runs
/// is parked by the scan that saw it (`.scratch/archived/apps-come-back/spec.md`,
/// "Where a filled window goes", step 5, the park guard).
@MainActor
struct EngineFillTests {
    private let trustSource = FakeTrustSource(initial: true)
    private let scheduler = FakeScheduler()

    private static func app(pid: Int32, _ bundleID: String, windowID: UInt32) -> ObservedApp {
        ObservedApp(
            bundleID: BundleID(rawValue: bundleID), pid: pid, processStart: Double(pid) * 10,
            activationPolicy: .regular, isKoko: false,
            answer: .answered([
                WindowCandidate(
                    role: "AXWindow", subrole: "AXStandardWindow", windowID: windowID,
                    frame: Frame(x: 40, y: 60, width: 800, height: 500))
            ]))
    }

    /// Waits until the scan asked for has run and its events are handled.
    private func settleScan(_ engine: Engine) async {
        await engine.scanning?.value
        while engine.queuedEventCount > 0 { await Task.yield() }
        await engine.waitForEffects()
    }

    /// macOS makes the reopened app's window key, so its focus change asks
    /// for a scan that then activates the app: that activation must not
    /// switch to the hidden workspace the fill just parked the window in.
    @Test(.timeLimit(.minutes(1)))
    func `a fill's park is not undone by the same scan's activation of its app`() async throws {
        let windowSystem = FakeWindowSystem(apps: [
            Self.app(pid: 501, "com.apple.Terminal", windowID: 11),
            Self.app(pid: 601, "com.google.Chrome", windowID: 31),
        ])
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: OwnerDisplays.arrangementA), windowSystem: windowSystem,
            runtimeStateFile: FakeRuntimeStateFile(), bootSession: BootSessionID(rawValue: 1),
            trustSource: trustSource, nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [],
            hud: FakeHUD(), scheduler: scheduler, saveSettings: { _, _ in })
        engine.start()
        await engine.launching?.value
        while engine.queuedEventCount > 0 || engine.state.workspaces.isEmpty { await Task.yield() }
        await engine.process(.createWorkspace(name: nil, display: nil))
        await engine.process(.switchToPrevious)
        await engine.waitForEffects()
        let hidden = try #require(
            engine.state.workspaces.first { $0.number != nil && !engine.state.desk.shown.values.contains($0.id) })
        let chrome = try #require(engine.state.windows.values.first { $0.binding.windowID == 31 }?.key)
        await engine.process(.sendWindow(chrome, to: hidden.id))
        await engine.waitForEffects()

        // Chrome quits: its window leaves a waiting place in the hidden workspace.
        windowSystem.apps.removeAll { $0.pid == 601 }
        engine.requestScan()
        await settleScan(engine)
        let place = try #require(engine.state.waitingPlaces.first)
        #expect(place.workspace == hidden.id)
        let shownBefore = engine.state.desk.shown
        let focusedBefore = engine.state.focusedDisplay

        windowSystem.apps.append(Self.app(pid: 701, "com.google.Chrome", windowID: 32))
        windowSystem.frontmostWindow = 32
        engine.requestScan(thenActivate: 701)
        await settleScan(engine)

        let key = try #require(engine.state.windows.values.first { $0.binding.windowID == 32 }?.key)
        let owner = engine.state.workspaces.first { $0.members.values.contains { $0.window == key } }
        #expect(owner?.id == hidden.id)
        #expect(owner?.members[place.member]?.window == key)
        guard case .parked = engine.state.windows[key]?.visibility else {
            Issue.record(
                "the filled window is not parked: \(String(describing: engine.state.windows[key]?.visibility))")
            return
        }
        #expect(engine.state.waitingPlaces.isEmpty)
        #expect(engine.state.desk.shown == shownBefore)
        #expect(engine.state.focusedDisplay == focusedBefore)
        engine.finish()
    }
}
