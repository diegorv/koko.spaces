import KokoCore
import KokoPlatform
import Testing

@MainActor
struct EngineRelaunchResolutionTests {
    private let file = FakeRuntimeStateFile()
    private let binding = LiveBinding(pid: 501, processStart: 5010, windowID: 11)
    private let original = Frame(x: 100, y: 100, width: 400, height: 300)

    private func display(_ width: Double, _ height: Double) -> Display {
        let frame = Frame(x: 0, y: 0, width: width, height: height)
        return Display(id: DisplayID(uuid: "laptop", index: 0), frame: frame, visibleFrame: frame, isMain: true)
    }

    private func launch(
        _ displays: [Display], windows: FakeWindowSystem, settings: UserSettings = UserSettings(),
        onLaunch: @escaping ([Effect]) -> Void = { _ in }
    ) async -> Engine {
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: displays), windowSystem: windows,
            runtimeStateFile: file, bootSession: BootSessionID(rawValue: 1),
            trustSource: FakeTrustSource(initial: true), nativeTilingDetector: FakeNativeTilingDetector(initial: false),
            services: [], hud: FakeHUD(), scheduler: FakeScheduler(), settings: settings)
        engine.didHandle = { event, effects in if case .launched = event { onLaunch(effects) } }
        engine.watchTrustAndTiling()
        await engine.launching?.value
        engine.finish()
        await engine.run()
        return engine
    }

    @Test(arguments: [false, true])
    func `a relaunch after an offline resize moves the window to its placement and the next launch keeps it`(
        zoned: Bool
    ) async throws {
        let old = display(1000, 800)
        let resized = display(1600, 1280)
        let windows = FakeWindowSystem(apps: [
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: binding.pid,
                processStart: binding.processStart, activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 11, frame: original)
                ]))
        ])
        let first = await launch([old], windows: windows)
        let key = try #require(first.state.windows.values.first?.key)
        let workspace = try #require(first.state.desk.shown[old.id])
        if zoned {
            await first.process(.putWindowInZone(key, zone: 2))
            await first.waitForEffects()
        }
        await first.process(.quit(at: .distantPast))
        #expect(windows.frame(of: 11) == (zoned ? Frame(x: 500, y: 0, width: 500, height: 800) : original))
        let calls = windows.calls.count
        let second = await launch([resized], windows: windows)
        let expected =
            zoned ? Frame(x: 800, y: 0, width: 800, height: 1280) : Frame(x: 160, y: 160, width: 640, height: 480)
        #expect(Array(windows.calls.dropFirst(calls)) == [.restore(binding, expected)])
        #expect(windows.frame(of: 11) == expected)
        await second.process(.observed(await windows.observe(displays: [resized], time: .seconds(1))))
        await second.process(.quit(at: .distantPast))
        let saved = try #require(try file.writtenState())
        #expect(saved.windows[key]?.visibility == .shown(frame: expected))
        #expect(saved.shownWorkspace(on: resized.id)?.members.values.first?.window == key)

        let third = await launch([resized], windows: windows)
        await third.process(.createWorkspace(name: nil, display: resized.id))
        await third.waitForEffects()
        await third.process(.switchTo(workspace))
        await third.waitForEffects()
        #expect(windows.frame(of: 11) == expected)
        #expect(third.state.invariantViolations() == [])
    }

    @Test(arguments: [false, true])
    func `an edited first variant restores once when a shrink leaves the physical window on the adjacent display`(
        zoned: Bool
    ) async throws {
        var old = display(1512, 982)
        old.visibleFrame = Frame(x: 0, y: 32, width: 1500, height: 950)
        let compact = display(800, 600)
        let sideID = DisplayID(uuid: "side", index: 0)
        func side(at x: Double) -> Display {
            let frame = Frame(x: x, y: 0, width: 2560, height: 1440)
            return Display(id: sideID, frame: frame, visibleFrame: frame, isMain: false)
        }
        let oldFrame = Frame(x: 900, y: 127, width: 300, height: 190)
        let windows = FakeWindowSystem(apps: [
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: binding.pid,
                processStart: binding.processStart,
                activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 11, frame: oldFrame)
                ]))
        ])
        let first = await launch([old, side(at: 1512)], windows: windows)
        let key = try #require(first.state.windows.values.first?.key)
        if zoned { await first.process(.putWindowInZone(key, zone: 2)) }
        await first.process(.setBuildMode(true))
        await first.process(.addVariant(named: "Other", on: old.id))
        await first.process(.setBuildMode(false))
        await first.process(.quit(at: .distantPast))
        let savedWorkspace = try #require(first.state.shownWorkspace(on: old.id))
        #expect(savedWorkspace.activeVariant == 1)
        let before = try #require(windows.frame(of: 11))
        #expect(side(at: 800).frame.rect.contains(before.center))

        var edited = first.settings
        edited.variants[1] = [VariantDefinition(name: "Variant 1", zones: [ZoneRect(0, 0, 1, 1)])]
        let displays = [compact, side(at: 800)]
        let expected = zoned ? compact.visibleFrame : Frame(x: 480, y: 60, width: 160, height: 120)
        let calls = windows.calls.count
        var launchEffects: [Effect] = []
        let second = await launch(displays, windows: windows, settings: edited) { launchEffects = $0 }
        #expect(launchEffects == [.restore(window: key, binding: binding, frame: expected)])
        #expect(Array(windows.calls.dropFirst(calls)) == [.restore(binding, expected)])
        #expect(windows.frame(of: 11) == expected)
        #expect(second.state.windows[key]?.display == compact.id)
        #expect(second.state.shownWorkspace(on: compact.id)?.variants.map(\.name) == ["Variant 1"])
        await second.process(.observed(await windows.observe(displays: displays, time: .seconds(1))))
        await second.process(.quit(at: .distantPast))
        let saved = try #require(try file.writtenState())
        #expect(saved.windows[key]?.visibility == .shown(frame: expected))
        #expect(saved.windows[key]?.display == compact.id)
        #expect(saved.shownWorkspace(on: compact.id)?.id == savedWorkspace.id)
        let third = await launch(displays, windows: windows, settings: edited)
        #expect(third.state.windows[key]?.display == compact.id)
        #expect(windows.frame(of: 11) == expected)
    }

    /// Terminal 11 in zone 2 of the laptop's workspace, saved by a quit, so a
    /// relaunch in the same boot session has a binding to keep or lose.
    private func savedTerminalDesk() async throws -> (FakeWindowSystem, WindowKey, Display) {
        let laptop = display(1000, 800)
        let windows = FakeWindowSystem(apps: [
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: binding.pid,
                processStart: binding.processStart, activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 11, frame: original)
                ]))
        ])
        let first = await launch([laptop], windows: windows)
        let key = try #require(first.state.windows.values.first?.key)
        await first.process(.putWindowInZone(key, zone: 2))
        await first.process(.quit(at: .distantPast))
        return (windows, key, laptop)
    }

    /// An Engine launching with `scheduler` and `trust`, not waited for.
    private func startLaunch(
        _ displays: [Display], windows: FakeWindowSystem, scheduler: FakeScheduler, trust: FakeTrustSource
    ) -> Engine {
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: displays), windowSystem: windows,
            runtimeStateFile: file, bootSession: BootSessionID(rawValue: 1), trustSource: trust,
            nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: FakeHUD(),
            scheduler: scheduler)
        engine.watchTrustAndTiling()
        return engine
    }

    /// Lets the main actor run other tasks until `condition` holds, or the
    /// test's time limit cancels the wait.
    private func waitUntil(_ condition: () -> Bool) async {
        while !condition(), !Task.isCancelled { await Task.yield() }
    }

    /// A relaunch that read no windows would drop every binding it could not see.
    @Test(.timeLimit(.minutes(1)))
    func `a launch that cannot read the window list sends and writes nothing and reads again until it can`()
        async throws
    {
        let (windows, key, laptop) = try await savedTerminalDesk()
        let saved = try #require(try file.writtenState())
        let bytes = file.contents
        let writes = file.writeCount
        let observations = windows.observationCount
        let scheduler = FakeScheduler()
        windows.unavailableObservations = 2

        let engine = startLaunch(
            [laptop], windows: windows, scheduler: scheduler, trust: FakeTrustSource(initial: true))
        await waitUntil { windows.observationCount == observations + 1 }
        scheduler.advance(by: Engine.windowListCheckInterval - .milliseconds(1))
        #expect(windows.observationCount == observations + 1)
        scheduler.advance(by: .milliseconds(1))
        await waitUntil { windows.observationCount == observations + 2 }
        #expect(engine.queuedEventCount == 0)
        #expect(file.writeCount == writes)
        #expect(file.contents == bytes)

        scheduler.advance(by: Engine.windowListCheckInterval)
        await engine.launching?.value
        engine.finish()
        await engine.run()

        #expect(windows.observationCount == observations + 3)
        #expect(engine.state.isLaunched)
        #expect(engine.state.windows[key]?.binding == binding)
        #expect(engine.state.workspaces.map(\.members) == saved.workspaces.map(\.members))
        #expect(engine.state.invariantViolations() == [])
    }

    @Test(.timeLimit(.minutes(1)))
    func `a revocation while the launch waits for the window list ends the wait, and the next grant launches`()
        async throws
    {
        let (windows, key, laptop) = try await savedTerminalDesk()
        let observations = windows.observationCount
        let scheduler = FakeScheduler()
        let trust = FakeTrustSource(initial: true)
        windows.unavailableObservations = 1

        let engine = startLaunch([laptop], windows: windows, scheduler: scheduler, trust: trust)
        await waitUntil { windows.observationCount == observations + 1 }
        trust.report(false)
        scheduler.advance(by: Engine.windowListCheckInterval)
        await waitUntil { engine.launching == nil }
        #expect(windows.observationCount == observations + 1)
        #expect(engine.queuedEventCount == 0)

        trust.report(true)
        await engine.launching?.value
        engine.finish()
        await engine.run()

        #expect(windows.observationCount == observations + 2)
        #expect(engine.state.isLaunched)
        #expect(engine.state.windows[key]?.binding == binding)
    }

    @Test(.timeLimit(.minutes(1)))
    func `quitting while the launch waits for the window list leaves the saved state as it was`() async throws {
        let (windows, _, laptop) = try await savedTerminalDesk()
        let bytes = file.contents
        let writes = file.writeCount
        let observations = windows.observationCount
        windows.unavailableObservations = 1

        let engine = startLaunch(
            [laptop], windows: windows, scheduler: FakeScheduler(), trust: FakeTrustSource(initial: true))
        await waitUntil { windows.observationCount == observations + 1 }
        engine.send(.quit(at: .distantPast))
        engine.finish()
        await engine.run()

        #expect(file.writeCount == writes)
        #expect(file.contents == bytes)
    }
}
