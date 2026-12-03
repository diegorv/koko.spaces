import CoreGraphics
import KokoCore
import KokoPlatform
import Testing

@MainActor
struct DebugProbesTests {
    private let trustSource = FakeTrustSource(initial: true)
    private let scheduler = FakeScheduler()
    private let hud = FakeHUD()
    private let hotkeys = FakeHotkeyRegistry()
    private let mouseTap = FakeMouseTap()
    private let shiftKey = FakeShiftKey()
    /// One managed Terminal window, 11, at (40, 60) on the laptop's display.
    private let windowSystem = FakeWindowSystem(apps: [
        ObservedApp(
            bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: 501, processStart: 5_010,
            activationPolicy: .regular, isKoko: false,
            answer: .answered([
                WindowCandidate(
                    role: "AXWindow", subrole: "AXStandardWindow", windowID: 11,
                    frame: Frame(x: 40, y: 60, width: 800, height: 500), title: "~")
            ]))
    ])

    /// The probes over an Engine that has launched (when trusted) and handled its launch.
    private func makeProbes() async -> DebugProbes {
        let laptop = Display(
            id: DisplayID(uuid: "37D8832A-2D66-02CA-B9F7-8F30A301B230", index: 0),
            frame: Frame(x: 0, y: 0, width: 1512, height: 982),
            visibleFrame: Frame(x: 0, y: 33, width: 1512, height: 949),
            isMain: true)
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: [laptop]), windowSystem: windowSystem,
            runtimeStateFile: FakeRuntimeStateFile(),
            bootSession: BootSessionID(rawValue: 1), trustSource: trustSource,
            nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: hud,
            scheduler: scheduler)
        engine.watchTrustAndTiling()
        await engine.launching?.value
        engine.finish()
        await engine.run()
        return DebugProbes(engine: engine, hotkeys: hotkeys, mouseTap: mouseTap) { [shiftKey] in shiftKey.isDown }
    }

    @Test func `the hotkey probe registers ⌃⌥⌘1 and Esc and unregisters both after exactly 10 s`() async {
        let probes = await makeProbes()

        probes.registerHotkeys()
        #expect(hotkeys.calls == [.register(.controlOptionCommand1), .register(.escape)])

        scheduler.advance(by: .seconds(10) - .milliseconds(1))
        #expect(hotkeys.registered == [.controlOptionCommand1, .escape])

        scheduler.advance(by: .milliseconds(1))
        #expect(
            hotkeys.calls == [
                .register(.controlOptionCommand1), .register(.escape), .unregister(.controlOptionCommand1),
                .unregister(.escape),
            ])
        #expect(hotkeys.registered == [])
    }

    @Test func `a pressed hotkey shows its HUD text until the probe ends`() async {
        let probes = await makeProbes()

        probes.registerHotkeys()
        hotkeys.press(.controlOptionCommand1)
        hotkeys.press(.escape)
        scheduler.advance(by: .seconds(10))
        hotkeys.press(.escape)

        #expect(hud.announcements == ["⌃⌥⌘1 pressed", "Esc pressed"])
    }

    @Test func `a refused hotkey shows its status code and the other one still registers`() async {
        hotkeys.refusals = [.controlOptionCommand1: -9878]
        let probes = await makeProbes()

        probes.registerHotkeys()
        hotkeys.press(.escape)
        scheduler.advance(by: .seconds(10))

        #expect(hud.announcements == ["⌃⌥⌘1 not registered (status -9878)", "Esc pressed"])
        #expect(
            hotkeys.calls == [.register(.controlOptionCommand1), .register(.escape), .unregister(.escape)])
    }

    @Test func `the mouse probe counts downs and drags, notes ⇧ during a drag, and stops after 10 s`() async {
        let probes = await makeProbes()

        probes.listenToTheMouse()
        mouseTap.send(.down(at: .zero), .dragged(to: .zero))
        shiftKey.isDown = true
        mouseTap.send(.dragged(to: .zero), .up(at: .zero))
        shiftKey.isDown = false
        mouseTap.send(.down(at: .zero), .up(at: .zero))
        scheduler.advance(by: .seconds(10) - .milliseconds(1))
        #expect(mouseTap.isListening)
        #expect(hud.announcements == [])

        scheduler.advance(by: .milliseconds(1))
        #expect(mouseTap.calls == [.start, .stop])
        #expect(hud.announcements == ["Mouse: 2 downs, 2 drags, ⇧ seen"])
    }

    @Test func `⇧ held only outside a drag is not seen`() async {
        let probes = await makeProbes()

        probes.listenToTheMouse()
        shiftKey.isDown = true
        mouseTap.send(.down(at: .zero))
        shiftKey.isDown = false
        mouseTap.send(.dragged(to: .zero), .up(at: .zero))
        scheduler.advance(by: .seconds(10))

        #expect(hud.announcements == ["Mouse: 1 downs, 1 drags, ⇧ not seen"])
    }

    @Test func `a mouse tap the system refuses is reported at once`() async {
        mouseTap.refusesToStart = true
        let probes = await makeProbes()

        probes.listenToTheMouse()
        scheduler.advance(by: .seconds(10))

        #expect(hud.announcements == ["Mouse tap not created"])
        #expect(mouseTap.calls == [.start])
    }

    @Test func `the move probe writes the front window's position 20 pt to the right, then back`() async throws {
        windowSystem.frontmostWindow = 11
        let probes = await makeProbes()
        let window = try #require(probes.engine.state.windows.values.first)

        probes.moveTheFrontWindow()
        await probes.moving?.value

        #expect(
            windowSystem.positionWrites == [
                .init(window: window.binding, position: CGPoint(x: 60, y: 60)),
                .init(window: window.binding, position: CGPoint(x: 40, y: 60)),
            ])
        #expect(hud.announcements == ["Moved window 11 by 20 pt and back"])
    }

    @Test func `a refused move shows the AX error and is not written back`() async {
        windowSystem.frontmostWindow = 11
        windowSystem.positionError = AccessibilityFailure(
            point: .step(.setPosition(CGPoint(x: 60, y: 60))), error: .failed(code: -25200))
        let probes = await makeProbes()

        probes.moveTheFrontWindow()
        await probes.moving?.value

        #expect(windowSystem.positionWrites.count == 1)
        #expect(hud.announcements == ["Move failed: AX error -25200"])
    }

    @Test(arguments: [nil, UInt32(99)])
    func `a front window koko does not track is not moved`(frontmost: UInt32?) async {
        windowSystem.frontmostWindow = frontmost
        let probes = await makeProbes()

        probes.moveTheFrontWindow()
        await probes.moving?.value

        #expect(windowSystem.positionWrites == [])
        #expect(hud.announcements == ["No tracked window in front"])
    }

    @Test func `a window list that cannot be read is reported and moves no window`() async {
        windowSystem.frontmostWindow = 11
        let probes = await makeProbes()
        windowSystem.unavailableObservations = 1

        probes.moveTheFrontWindow()
        await probes.moving?.value

        #expect(windowSystem.positionWrites == [])
        #expect(hud.announcements == ["Window list unavailable"])
    }

    @Test func `no probe starts while untrusted`() async {
        trustSource.initial = false
        windowSystem.frontmostWindow = 11
        let probes = await makeProbes()

        probes.registerHotkeys()
        probes.listenToTheMouse()
        probes.moveTheFrontWindow()
        await probes.moving?.value
        scheduler.advance(by: .seconds(10))

        #expect(hotkeys.calls == [])
        #expect(mouseTap.calls == [])
        #expect(windowSystem.observationCount == 0)
        #expect(windowSystem.positionWrites == [])
        #expect(hud.announcements == [])
    }
}
