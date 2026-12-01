import KokoCore
import KokoPlatform
import Testing

@MainActor
struct AuditEngineScanStarvationTests {
    @Test(.timeLimit(.minutes(1))) func responsiveWindowsAreAdmittedWhileTheUserKeepsClicking() async throws {
        let display = Display(id: DisplayID(uuid: "panel", index: 0), frame: Frame(x: 0, y: 0, width: 1500, height: 1000), visibleFrame: Frame(x: 0, y: 30, width: 1500, height: 970), isMain: true)
        func app(_ pid: Int32, windowID: UInt32) -> ObservedApp {
            ObservedApp(bundleID: BundleID(rawValue: "audit.\(pid)"), pid: pid, processStart: Double(pid), activationPolicy: .regular, isKoko: false, answer: .answered([
                WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: windowID, frame: Frame(x: 40, y: 60, width: 800, height: 500))
            ]))
        }
        let ws = FakeWindowSystem(apps: [app(501, windowID: 11)])
        let tap = FakeMouseTap()
        let scheduler = FakeScheduler()
        let pointer = PointerService(mouseTap: tap, windowSystem: ws, scheduler: scheduler, isShiftDown: { false })
        let engine = Engine(displayProvider: FakeDisplayProvider(displays: [display]), windowSystem: ws, runtimeStateFile: FakeRuntimeStateFile(), bootSession: BootSessionID(rawValue: 1), trustSource: FakeTrustSource(initial: true), nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [pointer], hud: FakeHUD(), scheduler: scheduler)
        pointer.connect(to: engine)
        engine.start()
        await engine.launching?.value
        while engine.queuedEventCount > 0 { await Task.yield() }
        ws.hungPIDs = [501]
        ws.apps.append(app(502, windowID: 22))
        engine.requestScan()
        for _ in 0..<5 {
            try await Task.sleep(for: .seconds(1))
            tap.send(.down(at: .zero), .up(at: .zero))
            await pointer.handling?.value
        }
        // Five seconds of normal input exceeds the three-second app deadline.
        #expect(engine.state.windows.values.contains { $0.binding.windowID == 22 }, "the responsive app must be admitted even with ongoing mouse activity")
        await engine.scanning?.value
        while engine.queuedEventCount > 0 { await Task.yield() }
        #expect(engine.state.windows.values.contains { $0.binding.windowID == 22 }, "idle control")
        engine.finish()
    }
}
