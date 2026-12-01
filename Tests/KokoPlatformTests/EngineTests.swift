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
    private let trustSource = FakeTrustSource(initial: false)
    private let scheduler = FakeScheduler()
    /// Two managed Terminal windows on the laptop's display.
    private let windowSystem = FakeWindowSystem(apps: [
        ObservedApp(
            bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: 501, processStart: 5_010,
            activationPolicy: .regular,
            isKoko: false,
            answer: .answered([
                WindowCandidate(
                    role: "AXWindow", subrole: "AXStandardWindow", windowID: 11,
                    frame: Frame(x: 40, y: 60, width: 800, height: 500), title: "~"),
                WindowCandidate(
                    role: "AXWindow", subrole: "AXStandardWindow", windowID: 12,
                    frame: Frame(x: 600, y: 200, width: 800, height: 500)),
            ]))
    ])

    private func makeEngine() -> Engine {
        Engine(
            displayProvider: FakeDisplayProvider(displays: [laptop]), windowSystem: windowSystem,
            runtimeStateFile: FakeRuntimeStateFile(),
            bootSession: bootSession, trustSource: trustSource,
            nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: FakeHUD(),
            scheduler: scheduler)
    }

    @Test func `no observation is requested before the grant, and after it one observation leads to one launch`()
        async
    {
        let engine = makeEngine()
        scheduler.advance(by: .seconds(3))
        engine.watchTrustAndTiling()
        trustSource.report(false)

        #expect(windowSystem.observationCount == 0)
        #expect(engine.launching == nil)

        trustSource.report(true)
        await engine.launching?.value
        trustSource.report(false)
        trustSource.report(true)
        await engine.launching?.value
        engine.finish()
        await engine.run()

        #expect(windowSystem.observationTimes == [.seconds(3)])
        let observation = await FakeWindowSystem(apps: windowSystem.apps).observe(
            displays: [laptop], time: .seconds(3))
        var expected = WorkspaceState()
        _ = expected.handle(.launched(persisted: nil, observation: observation, bootSession: bootSession))
        #expect(engine.state == expected)
        #expect(engine.state.windows.count == 2)
        #expect(engine.state.invariantViolations() == [])
    }

    @Test func `start takes no observation while untrusted, and the grant takes one`() async {
        let engine = makeEngine()
        engine.start()
        trustSource.report(false)

        #expect(windowSystem.observationCount == 0)
        #expect(engine.launching == nil)

        trustSource.report(true)
        await engine.launching?.value
        engine.finish()

        #expect(windowSystem.observationCount == 1)
    }

    @Test func `a grant revoked before the launch's scan starts reads no window, and the next grant launches`() async {
        let engine = makeEngine()
        engine.watchTrustAndTiling()

        trustSource.report(true)
        let revokedLaunch = engine.launching
        trustSource.report(false)
        await revokedLaunch?.value
        #expect(windowSystem.observationCount == 0)

        trustSource.report(true)
        await engine.launching?.value
        engine.finish()
        await engine.run()

        #expect(windowSystem.observationCount == 1)
        #expect(engine.state.windows.count == 2)
    }

    @Test func `launching already trusted takes the first observation at once`() async {
        trustSource.initial = true
        let engine = makeEngine()

        engine.watchTrustAndTiling()
        await engine.launching?.value
        engine.finish()
        await engine.run()

        #expect(windowSystem.observationCount == 1)
        #expect(engine.state.workspaces.first?.members.count == 2)
    }

    @Test(.timeLimit(.minutes(1)))
    func `an app that hangs past the timeout is not answering, the others answer, and the scan does not wait for it`()
        async throws
    {
        let terminal = try #require(windowSystem.apps.first)
        let hung = ObservedApp(
            bundleID: BundleID(rawValue: "com.example.Hung"), pid: 777, processStart: 7_770, activationPolicy: .regular,
            isKoko: false,
            answer: .answered([
                WindowCandidate(
                    role: "AXWindow", subrole: "AXStandardWindow", windowID: 21,
                    frame: Frame(x: 100, y: 100, width: 600, height: 400))
            ]))
        windowSystem.apps.append(hung)
        windowSystem.hungPIDs = [hung.pid]
        trustSource.initial = true
        let engine = makeEngine()

        let started = ContinuousClock.now
        engine.watchTrustAndTiling()
        await engine.launching?.value
        let scanTime = started.duration(to: .now)
        engine.finish()
        await engine.run()

        let observation = try #require(windowSystem.lastObservation)
        #expect(observation.apps.map(\.answer) == [terminal.answer, .notAnswering])
        #expect(scanTime < FakeWindowSystem.hangTime / 2)
        #expect(engine.state.windows.count == 2)
        #expect(engine.state.invariantViolations() == [])
    }

    @Test func `events sent in order are handled in that order and the published state is the reducer's result`()
        async
    {
        let engine = makeEngine()
        let first = Event.launched(
            persisted: nil, observation: Observation(displays: [laptop]), bootSession: bootSession)
        let later = Event.launched(
            persisted: nil, observation: Observation(displays: [monitor]), bootSession: BootSessionID(rawValue: 2))

        engine.send(first)
        engine.send(later)
        engine.finish()
        await engine.run()

        var expected = WorkspaceState()
        _ = expected.handle(first)
        _ = expected.handle(later)
        #expect(engine.state == expected)
        #expect(engine.state.displays == [monitor])
        #expect(engine.state.bootSession == BootSessionID(rawValue: 2))
    }

    @Test
    func
        `an Engine launched with a 20-pt accordion padding on a state with an accordion zone restores its stack at 20 pt`()
        async throws
    {
        trustSource.initial = true
        let observation = await windowSystem.observe(displays: [laptop], time: .zero)
        let persisted = try AccordionStack.persisted(on: laptop, observation: observation, bootSession: bootSession)
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: [laptop]), windowSystem: windowSystem,
            runtimeStateFile: FakeRuntimeStateFile(contents: try RuntimeStateCodec.encode(persisted)),
            bootSession: bootSession, trustSource: trustSource,
            nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: FakeHUD(),
            scheduler: scheduler, settings: UserSettings(accordionPadding: 20))

        engine.watchTrustAndTiling()
        await engine.launching?.value
        engine.finish()
        await engine.run()

        #expect(engine.state.accordionPadding == 20)
        let terminal = { (windowID: UInt32) in LiveBinding(pid: 501, processStart: 5_010, windowID: windowID) }
        #expect(windowSystem.calls.contains(.restore(terminal(11), AccordionStack.frame(0, on: laptop, padding: 20))))
        #expect(windowSystem.calls.contains(.restore(terminal(12), AccordionStack.frame(1, on: laptop, padding: 20))))
    }

    @Test func `an Engine started with a 120 s waiting place validity relaunches with it`() async throws {
        trustSource.initial = true
        let observation = await windowSystem.observe(displays: [laptop], time: .zero)
        var persisted = try AccordionStack.persisted(on: laptop, observation: observation, bootSession: bootSession)
        // Written in another boot session, so every record becomes a waiting place.
        persisted.bootSession = BootSessionID(rawValue: bootSession.rawValue - 1)
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: [laptop]), windowSystem: windowSystem,
            runtimeStateFile: FakeRuntimeStateFile(contents: try RuntimeStateCodec.encode(persisted)),
            bootSession: bootSession, trustSource: trustSource,
            nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: FakeHUD(),
            scheduler: scheduler, settings: UserSettings(waitingPlaceSeconds: 120))

        engine.watchTrustAndTiling()
        await engine.launching?.value
        engine.finish()
        await engine.run()

        #expect(engine.state.waitingPlaceSettings.validity == .seconds(120))
        #expect(engine.state.waitingPlaces.count == persisted.windows.count)
        #expect(Set(engine.state.placeClock.validUntil.values) == [scheduler.now + .seconds(120)])
    }

    // MARK: App rules

    private static let chrome = BundleID(rawValue: "com.google.Chrome")

    private static func chromeWindow(_ windowID: UInt32) -> WindowCandidate {
        WindowCandidate(
            role: "AXWindow", subrole: "AXStandardWindow", windowID: windowID,
            frame: Frame(x: 200, y: 100, width: 800, height: 500))
    }

    /// An Engine on arrangement A over `windows` with `settings.json` holding
    /// Chrome → 2, launched and settled.
    private func ruledEngine(_ windows: FakeWindowSystem, file: FakeRuntimeStateFile) async -> Engine {
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: OwnerDisplays.arrangementA), windowSystem: windows,
            runtimeStateFile: file, bootSession: bootSession, trustSource: FakeTrustSource(initial: true),
            nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: FakeHUD(),
            scheduler: scheduler, settings: UserSettings(appRules: [AppRule(app: Self.chrome, workspace: 2)]))
        engine.start()
        await engine.launching?.value
        await settle(engine)
        return engine
    }

    private func settle(_ engine: Engine) async {
        await engine.scanning?.value
        while engine.queuedEventCount > 0 { await Task.yield() }
        await engine.waitForEffects()
    }

    /// Adds Chrome's window `windowID` on the MacBook, scans, and returns the workspace it joined.
    private func openChrome(_ windowID: UInt32, in windows: FakeWindowSystem, engine: Engine) async throws
        -> WorkspaceID?
    {
        let index = try #require(windows.apps.firstIndex { $0.pid == 601 })
        guard case .answered(let open) = windows.apps[index].answer else { return nil }
        windows.apps[index].answer = .answered(open + [Self.chromeWindow(windowID)])
        engine.requestScan()
        await settle(engine)
        let key = try #require(engine.state.windows.values.first { $0.binding.windowID == windowID }?.key)
        return engine.state.workspaces.first { $0.members.values.contains { $0.window == key } }?.id
    }

    @Test(.timeLimit(.minutes(1)))
    func `with a rule in settings.json a launch and a relaunch move no window, and a new window follows the rule`()
        async throws
    {
        let terminal = try #require(windowSystem.apps.first)
        let windows = FakeWindowSystem(apps: [
            terminal,
            ObservedApp(
                bundleID: Self.chrome, pid: 601, processStart: 6_010, activationPolicy: .regular, isKoko: false,
                answer: .answered([Self.chromeWindow(31)])),
        ])
        let file = FakeRuntimeStateFile()

        let first = await ruledEngine(windows, file: file)

        #expect(windows.calls == [])
        #expect(first.state.appRules == [AppRule(app: Self.chrome, workspace: 2)])
        let chrome31 = try #require(first.state.windows.values.first { $0.binding.windowID == 31 }?.key)
        #expect(first.state.workspaces.first { $0.members.values.contains { $0.window == chrome31 } }?.number == 1)
        let focused = first.state.focusedDisplay
        #expect(try await openChrome(32, in: windows, engine: first) == WorkspaceID(rawValue: 2))
        // Workspace 2 is on the AW2724HF: the window goes there and the keyboard stays.
        #expect(first.state.windows.values.first { $0.binding.windowID == 32 }?.display == OwnerDisplays.externalID)
        #expect(first.state.focusedDisplay == focused)
        #expect(first.state.invariantViolations() == [])
        first.finish()

        file.contents = try RuntimeStateCodec.encode(first.state)
        let callsBefore = windows.calls.count
        let relaunched = await ruledEngine(windows, file: file)

        #expect(windows.calls.count == callsBefore)
        #expect(relaunched.state.desk.shown == first.state.desk.shown)
        #expect(try await openChrome(33, in: windows, engine: relaunched) == WorkspaceID(rawValue: 2))
        #expect(relaunched.state.invariantViolations() == [])
        relaunched.finish()
    }
}
