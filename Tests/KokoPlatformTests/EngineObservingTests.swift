import KokoCore
import KokoPlatform
import Testing

@MainActor
struct EngineObservingTests {
    private let laptop = Display(
        id: DisplayID(uuid: "37D8832A-2D66-02CA-B9F7-8F30A301B230", index: 0),
        frame: Frame(x: 0, y: 0, width: 1512, height: 982),
        visibleFrame: Frame(x: 0, y: 33, width: 1512, height: 949),
        isMain: true)
    private let trustSource = FakeTrustSource(initial: true)
    private let scheduler = FakeScheduler()
    /// Terminal with window 11 on the laptop's display.
    private let windowSystem = FakeWindowSystem(apps: [app(pid: 501, "com.apple.Terminal", windowID: 11)])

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

    /// An Engine trusted from the start, after its launch observation.
    private func launchedEngine(runtimeStateFile: FakeRuntimeStateFile = FakeRuntimeStateFile()) async -> Engine {
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: [laptop]), windowSystem: windowSystem,
            runtimeStateFile: runtimeStateFile,
            bootSession: BootSessionID(rawValue: 1), trustSource: trustSource,
            nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: FakeHUD(),
            scheduler: scheduler)
        engine.watchTrustAndTiling()
        await engine.launching?.value
        return engine
    }

    /// An Engine trusted from the start whose event loop runs, once its launch is handled.
    private func runningEngine(runtimeStateFile: FakeRuntimeStateFile) async -> Engine {
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: [laptop]), windowSystem: windowSystem,
            runtimeStateFile: runtimeStateFile, bootSession: BootSessionID(rawValue: 1), trustSource: trustSource,
            nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: FakeHUD(),
            scheduler: scheduler)
        engine.start()
        await engine.launching?.value
        await settle(engine)
        return engine
    }

    /// Waits until every queued event is handled and its effects are carried out.
    private func settle(_ engine: Engine) async {
        while engine.queuedEventCount > 0 { await Task.yield() }
        await engine.waitForEffects()
    }

    /// Terminal 11 in zone 1 of the shown workspace and Notes 21 parked in a
    /// hidden one: keys, members, placements and a parked window to lose.
    private func deskWithTwoWorkspaces(file: FakeRuntimeStateFile) async throws -> Engine {
        windowSystem.apps.append(Self.app(pid: 502, "com.apple.Notes", windowID: 21))
        let engine = await runningEngine(runtimeStateFile: file)
        let shown = try #require(engine.state.desk.shown[laptop.id])
        engine.send(.activated(pid: 501, focusedWindow: 11))
        engine.send(.putFrontWindowInZone(1))
        engine.send(.createWorkspace(name: nil, display: nil))
        await settle(engine)
        let hidden = try #require(engine.state.desk.shown[laptop.id])
        let notes = try #require(engine.state.windows.values.first { $0.binding.windowID == 21 }?.key)
        engine.send(.switchTo(shown))
        engine.send(.sendWindow(notes, to: hidden))
        await settle(engine)
        guard case .parked = engine.state.windows[notes]?.visibility else {
            Issue.record("Notes is not parked: \(String(describing: engine.state.windows[notes]?.visibility))")
            return engine
        }
        return engine
    }

    @Test(.timeLimit(.minutes(1)))
    func `a scan that cannot read the window list keeps the desk and moves nothing, and the next check scans again`()
        async throws
    {
        let file = FakeRuntimeStateFile()
        let engine = try await deskWithTwoWorkspaces(file: file)
        let before = engine.state
        let written = file.contents
        let writes = file.writeCount
        let calls = windowSystem.calls
        let observations = windowSystem.observationCount

        windowSystem.unavailableObservations = 1
        engine.requestScan(thenActivate: 501)
        await engine.scanning?.value
        await settle(engine)

        #expect(windowSystem.observationCount == observations + 1)
        #expect(engine.state == before)
        #expect(file.writeCount == writes)
        #expect(file.contents == written)
        #expect(windowSystem.calls == calls)
        #expect(windowSystem.positionWrites == [])

        scheduler.advance(by: Engine.windowListCheckInterval)
        await engine.windowListCheck?.value
        await engine.scanning?.value
        await settle(engine)

        #expect(windowSystem.observationCount == observations + 2)
        #expect(Set(engine.state.windows.keys) == Set(before.windows.keys))
        #expect(engine.state.workspaces.map(\.members) == before.workspaces.map(\.members))
        #expect(engine.state.workspaces.map(\.arrangements) == before.workspaces.map(\.arrangements))
        #expect(engine.state.windows.mapValues(\.visibility) == before.windows.mapValues(\.visibility))
        #expect(engine.state.invariantViolations() == [])
        engine.finish()
    }

    @Test(.timeLimit(.minutes(1)))
    func `a read window list without a window removes only that window, and an empty one removes every window`()
        async throws
    {
        let engine = try await deskWithTwoWorkspaces(file: FakeRuntimeStateFile())

        // Notes keeps running and answering, with window 21 gone.
        let notes = try #require(windowSystem.apps.firstIndex { $0.pid == 502 })
        windowSystem.apps[notes].answer = .answered([])
        engine.requestScan()
        await engine.scanning?.value
        await settle(engine)
        #expect(windowSystem.lastObservation?.runningPIDs.contains(502) == true)
        #expect(trackedWindowIDs(engine) == [11])

        windowSystem.apps = []
        engine.requestScan()
        await engine.scanning?.value
        await settle(engine)
        #expect(trackedWindowIDs(engine) == [])
        #expect(engine.state.workspaces.allSatisfy { $0.members.isEmpty })
        #expect(engine.state.invariantViolations() == [])
        engine.finish()
    }

    @Test(.timeLimit(.minutes(1)))
    func `an activation asked with a scan that cannot read the window list is sent by the next scan`() async {
        let engine = await launchedEngine()
        windowSystem.apps.append(Self.app(pid: 502, "com.apple.Notes", windowID: 21))
        windowSystem.frontmostWindow = 21

        windowSystem.unavailableObservations = 1
        engine.requestScan(thenActivate: 502)
        await engine.scanning?.value
        engine.requestScan()
        await engine.scanning?.value
        engine.finish()
        await engine.run()

        #expect(windowSystem.observationCount == 3)
        let workspace = engine.state.workspaces.first
        let focused = workspace?.lastFocused.flatMap { workspace?.members[$0]?.window }
        #expect(focused.flatMap { engine.state.windows[$0]?.binding.windowID } == 21)
    }

    @Test func `a window-id check tick that cannot read the window list asks for no scan, and the next tick does`()
        async
    {
        let engine = await launchedEngine()
        windowSystem.apps.append(Self.app(pid: 502, "com.apple.Notes", windowID: 21))

        windowSystem.unavailableWindowIDReads = 1
        scheduler.advance(by: Engine.windowListCheckInterval)
        await engine.windowListCheck?.value
        #expect(windowSystem.windowIDReadCount == 1)
        #expect(windowSystem.observationCount == 1)
        #expect(engine.scanning == nil)

        scheduler.advance(by: Engine.windowListCheckInterval)
        await engine.windowListCheck?.value
        await engine.scanning?.value
        #expect(windowSystem.windowIDReadCount == 2)
        #expect(windowSystem.observationCount == 2)

        engine.finish()
        await engine.run()
        #expect(trackedWindowIDs(engine) == [11, 21])
    }

    /// Lets the main actor run other tasks until `condition` holds.
    private func waitUntil(_ condition: () -> Bool) async {
        while !condition() { await Task.yield() }
    }

    private func trackedWindowIDs(_ engine: Engine) -> Set<UInt32> {
        Set(engine.state.windows.values.map(\.binding.windowID))
    }

    @Test(.timeLimit(.minutes(1)))
    func
        `a second scan request while one is in flight cancels the first, and only the newer observation reaches the core`()
        async
    {
        let engine = await launchedEngine()
        windowSystem.holdsObservations = true

        // The first scan sees Notes open a window; the newer one sees Notes gone and Chrome open one.
        windowSystem.apps.append(Self.app(pid: 502, "com.apple.Notes", windowID: 21))
        engine.requestScan()
        let first = engine.scanning
        await waitUntil { windowSystem.heldCount == 1 }
        windowSystem.apps[1] = Self.app(pid: 503, "com.google.Chrome", windowID: 31)
        engine.requestScan()
        let second = engine.scanning
        await waitUntil { windowSystem.heldCount == 2 }

        // The older scan finishes last, so it would win if it reached the core.
        windowSystem.releaseObservation(1)
        await second?.value
        windowSystem.releaseObservation(0)
        await first?.value
        engine.finish()
        await engine.run()

        #expect(first?.isCancelled == true)
        #expect(windowSystem.observationCount == 3)
        #expect(trackedWindowIDs(engine) == [11, 31])
        #expect(engine.state.invariantViolations() == [])
    }

    /// A just-opened window is focused before any scan tracks it, so an
    /// `activated` sent at once finds no member.
    @Test(.timeLimit(.minutes(1)))
    func
        `an activation asked with a scan reaches the core after the observation, even when a newer scan replaces it`()
        async
    {
        let engine = await launchedEngine()
        windowSystem.holdsObservations = true
        windowSystem.apps.append(Self.app(pid: 502, "com.apple.Notes", windowID: 21))
        windowSystem.frontmostWindow = 21

        engine.requestScan(thenActivate: 502)
        let first = engine.scanning
        await waitUntil { windowSystem.heldCount == 1 }
        engine.requestScan()
        let second = engine.scanning
        await waitUntil { windowSystem.heldCount == 2 }
        windowSystem.releaseObservation(1)
        await second?.value
        windowSystem.releaseObservation(0)
        await first?.value
        engine.finish()
        await engine.run()

        let workspace = engine.state.workspaces.first
        let focused = workspace?.lastFocused.flatMap { workspace?.members[$0]?.window }
        #expect(focused.flatMap { engine.state.windows[$0]?.binding.windowID } == 21)
    }

    @Test(.timeLimit(.minutes(1)))
    func `a new window of a seated app is restored to its zone through the window system after the state is written`()
        async throws
    {
        let file = FakeRuntimeStateFile()
        let engine = await launchedEngine(runtimeStateFile: file)
        engine.send(.activated(pid: 501, focusedWindow: 11))
        engine.send(.putFrontWindowInZone(1, seats: true))
        let leftHalf = Frame(x: 0, y: 33, width: 756, height: 949)
        var terminal = Self.app(pid: 501, "com.apple.Terminal", windowID: 11)
        terminal.answer = .answered([
            WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 11, frame: leftHalf),
            WindowCandidate(
                role: "AXWindow", subrole: "AXStandardWindow", windowID: 12,
                frame: Frame(x: 600, y: 200, width: 800, height: 500)),
        ])
        windowSystem.apps = [terminal]
        var writtenAtRestore: Placement?
        windowSystem.willCall = { call in
            guard case .restore(let binding, _) = call, binding.windowID == 12,
                let written = try? file.writtenState(),
                let key = written.windows.values.first(where: { $0.binding.windowID == 12 })?.key,
                let member = written.workspaces[0].members.values.first(where: { $0.window == key })
            else { return }
            writtenAtRestore = written.workspaces[0].arrangements[written.currentConfiguration]?.placements[member.id]
        }

        engine.requestScan()
        await engine.scanning?.value
        engine.finish()
        await engine.run()

        let zone = try #require(
            engine.state.workspaces[0].arrangements[engine.state.currentConfiguration]?.zoneLayout?.zones.first)
        #expect(
            engine.state.workspaces[0].arrangements[engine.state.currentConfiguration]?.seats == [
                zone.id: [BundleID(rawValue: "com.apple.Terminal")]
            ])
        #expect(windowSystem.frame(of: 12) == leftHalf)
        #expect(writtenAtRestore == .zone(id: zone.id, display: laptop.id))
        #expect(engine.state.invariantViolations() == [])
    }

    @Test func `the window-id set check asks for a scan only when the set changed`() async {
        let engine = await launchedEngine()
        #expect(windowSystem.observationCount == 1)

        scheduler.advance(by: Engine.windowListCheckInterval)
        await engine.windowListCheck?.value
        #expect(windowSystem.windowIDReadCount == 1)
        #expect(windowSystem.observationCount == 1)
        #expect(engine.scanning == nil)

        windowSystem.apps.append(Self.app(pid: 502, "com.apple.Notes", windowID: 21))
        scheduler.advance(by: Engine.windowListCheckInterval)
        await engine.windowListCheck?.value
        await engine.scanning?.value
        #expect(windowSystem.windowIDReadCount == 2)
        #expect(windowSystem.observationCount == 2)

        scheduler.advance(by: Engine.windowListCheckInterval)
        await engine.windowListCheck?.value
        await engine.scanning?.value
        #expect(windowSystem.windowIDReadCount == 3)
        #expect(windowSystem.observationCount == 2)

        engine.finish()
        await engine.run()
        #expect(trackedWindowIDs(engine) == [11, 21])
    }

    /// A scan with a hung app lasts the scan's timeout, longer than the check's
    /// interval; a tick that cancelled it would keep every window out for as
    /// long as the app hangs.
    @Test(.timeLimit(.minutes(1)))
    func `the window-id set check leaves a scan in flight to finish, even one waiting on a hung app`() async {
        let engine = await launchedEngine()
        windowSystem.hungPIDs = [503]
        windowSystem.apps += [
            Self.app(pid: 502, "com.apple.Notes", windowID: 21), Self.app(pid: 503, "com.google.Chrome", windowID: 31),
        ]

        scheduler.advance(by: Engine.windowListCheckInterval)
        await engine.windowListCheck?.value
        let scan = engine.scanning
        #expect(windowSystem.observationCount == 2)

        scheduler.advance(by: Engine.windowListCheckInterval)
        await engine.windowListCheck?.value
        #expect(windowSystem.observationCount == 2)
        #expect(scan?.isCancelled == false)

        await scan?.value
        engine.finish()
        await engine.run()
        #expect(trackedWindowIDs(engine) == [11, 21])
    }

    @Test(.timeLimit(.minutes(1)))
    func `revocation cancels the scan in flight, so its observation never reaches the core`() async {
        let engine = await launchedEngine()
        windowSystem.holdsObservations = true
        windowSystem.apps.append(Self.app(pid: 502, "com.apple.Notes", windowID: 21))
        engine.requestScan()
        let scan = engine.scanning
        await waitUntil { windowSystem.heldCount == 1 }

        trustSource.report(false)
        windowSystem.releaseObservation(0)
        await scan?.value
        engine.finish()
        await engine.run()

        #expect(scan?.isCancelled == true)
        #expect(trackedWindowIDs(engine) == [11])
    }

    /// The trigger and the trust reading can land before the scan's task first runs.
    @Test func `a scan requested just before a revocation reads no window`() async {
        let engine = await launchedEngine()

        engine.requestScan()
        trustSource.report(false)
        await engine.scanning?.value
        engine.finish()

        #expect(windowSystem.observationCount == 1)
    }

    @Test func `a window-id check tick just before a revocation reads no window ids`() async {
        let engine = await launchedEngine()

        scheduler.advance(by: Engine.windowListCheckInterval)
        let check = engine.windowListCheck
        trustSource.report(false)
        await check?.value
        engine.finish()

        #expect(windowSystem.windowIDReadCount == 0)
    }

    /// A tick whose check has not run yet is replaced by the next tick's.
    @Test func `two window-id check ticks just before a revocation read no window ids`() async {
        let engine = await launchedEngine()

        scheduler.advance(by: Engine.windowListCheckInterval)
        let first = engine.windowListCheck
        scheduler.advance(by: Engine.windowListCheckInterval)
        let second = engine.windowListCheck
        trustSource.report(false)
        await first?.value
        await second?.value
        engine.finish()

        #expect(windowSystem.windowIDReadCount == 0)
    }

    @Test func `the window-id set check stops on revocation and runs again after a new grant`() async {
        let engine = await launchedEngine()

        trustSource.report(false)
        windowSystem.apps.append(Self.app(pid: 502, "com.apple.Notes", windowID: 21))
        scheduler.advance(by: Engine.windowListCheckInterval * 3)
        #expect(windowSystem.windowIDReadCount == 0)
        #expect(windowSystem.observationCount == 1)

        trustSource.report(true)
        scheduler.advance(by: Engine.windowListCheckInterval)
        await engine.windowListCheck?.value
        await engine.scanning?.value
        #expect(windowSystem.windowIDReadCount == 1)
        #expect(windowSystem.observationCount == 2)
        engine.finish()
    }

    /// macOS makes a just-opened window key, so its focus change asks for a
    /// scan that then activates the app: that activation must not switch to
    /// the workspace the rule just parked the window in.
    @Test(.timeLimit(.minutes(1)))
    func `a ruled window parked by the scan is not switched to by the scan's activation of its app`() async throws {
        let chrome = BundleID(rawValue: "com.google.Chrome")
        let windowSystem = FakeWindowSystem(apps: [Self.app(pid: 501, "com.apple.Terminal", windowID: 11)])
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
        engine.setAppRule(for: chrome, workspace: try #require(hidden.number))
        let shownBefore = engine.state.desk.shown
        let focusedBefore = engine.state.focusedDisplay

        windowSystem.apps.append(Self.app(pid: 601, "com.google.Chrome", windowID: 31))
        windowSystem.frontmostWindow = 31
        engine.requestScan(thenActivate: 601)
        await engine.scanning?.value
        while engine.queuedEventCount > 0 { await Task.yield() }
        await engine.waitForEffects()

        let key = try #require(engine.state.windows.values.first { $0.binding.windowID == 31 }?.key)
        guard case .parked = engine.state.windows[key]?.visibility else {
            Issue.record("the ruled window is not parked: \(String(describing: engine.state.windows[key]?.visibility))")
            return
        }
        #expect(engine.state.desk.shown == shownBefore)
        #expect(engine.state.focusedDisplay == focusedBefore)
        engine.finish()
    }
}
