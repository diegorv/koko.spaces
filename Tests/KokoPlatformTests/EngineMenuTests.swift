import CoreGraphics
import KokoCore
import KokoPlatform
import Testing

@MainActor
struct EngineMenuTests {
    private let laptop = Display(
        id: DisplayID(uuid: "37D8832A-2D66-02CA-B9F7-8F30A301B230", index: 0),
        frame: Frame(x: 0, y: 0, width: 1512, height: 982),
        visibleFrame: Frame(x: 0, y: 33, width: 1512, height: 949),
        isMain: true)
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let vimFrame = Frame(x: 600, y: 200, width: 800, height: 500)
    private let notesFrame = Frame(x: 100, y: 100, width: 600, height: 400)
    private let parkPoint = CGPoint(x: 1511, y: 981)
    private let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private let terminal12 = LiveBinding(pid: 501, processStart: 5_010, windowID: 12)
    private let notes21 = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)
    private let scheduler = FakeScheduler()
    private let windowSystem: FakeWindowSystem

    init() {
        windowSystem = FakeWindowSystem(apps: [
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: 501, processStart: 5_010,
                activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(
                        role: "AXWindow", subrole: "AXStandardWindow", windowID: 11, frame: terminalFrame),
                    WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 12, frame: vimFrame),
                ]))
        ])
    }

    /// An Engine trusted from the start whose launch has been sent: Terminal's
    /// windows 11 and 12 are workspace 1, and 11 is focused. Events sent from
    /// here on are handled by `finish` + `run`.
    private func launchedEngine() async -> Engine {
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: [laptop]), windowSystem: windowSystem,
            runtimeStateFile: FakeRuntimeStateFile(), bootSession: BootSessionID(rawValue: 1),
            trustSource: FakeTrustSource(initial: true), nativeTilingDetector: FakeNativeTilingDetector(initial: false),
            services: [], hud: FakeHUD(), scheduler: scheduler)
        engine.watchTrustAndTiling()
        await engine.launching?.value
        engine.send(.activated(pid: 501, focusedWindow: 11))
        return engine
    }

    /// The desk once Notes' window 21 has opened.
    private func notesOpened() async -> Observation {
        windowSystem.apps.append(
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.Notes"), pid: 502, processStart: 5_020,
                activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 21, frame: notesFrame)
                ])))
        return await windowSystem.observe(displays: [laptop], time: scheduler.now)
    }

    /// The menu as it is drawn from the Engine's state now.
    private func menu(of engine: Engine) -> [StatusMenuModel.Item] {
        StatusMenuModel(state: engine.state, trust: engine.trust, isNativeTilingOn: false)
            .items
    }

    /// Lets the main actor run other tasks until `condition` holds.
    private func waitUntil(_ condition: () -> Bool) async {
        while !condition() { await Task.yield() }
    }

    @Test func `choosing New workspace parks every window and makes the new workspace active`() async {
        let engine = await launchedEngine()

        engine.choose(.newWorkspace)
        engine.finish()
        await engine.run()

        #expect(windowSystem.calls == [.park(terminal11, parkPoint), .park(terminal12, parkPoint)])
        #expect(engine.state.desk.shown[laptop.id] == WorkspaceID(rawValue: 2))
    }

    @Test(.timeLimit(.minutes(1)))
    func `choosing Show All Windows during show all ends it, as ⌃⌥⌘0 does, and parks the hidden windows again`()
        async
    {
        let engine = await launchedEngine()
        let loop = Task { await engine.run() }
        engine.choose(.newWorkspace)
        engine.send(.setBuildMode(false))
        engine.choose(.showAll)
        await waitUntil { engine.state.desk.view == .showingAll }
        await waitUntil { windowSystem.calls.contains(.restore(terminal12, vimFrame)) }
        let callsBefore = windowSystem.calls.count

        engine.choose(.showAll)
        engine.finish()
        await loop.value

        #expect(engine.state.desk.view == .normal)
        // Workspace 2 has no window, so the keyboard goes to koko itself.
        #expect(
            Array(windowSystem.calls.dropFirst(callsBefore)) == [
                .park(terminal11, parkPoint), .park(terminal12, parkPoint), .activateKoko,
            ])
    }

    @Test(.timeLimit(.minutes(1)))
    func
        `choosing a workspace row sends its switch, and each app's effects reach the window system as restores, parks, focus`()
        async throws
    {
        let engine = await launchedEngine()
        let loop = Task { await engine.run() }
        await waitUntil { !engine.state.workspaces.isEmpty }
        engine.choose(try #require(menu(of: engine).first { $0 == .newWorkspace }))
        engine.send(.observed(await notesOpened()))
        await waitUntil { engine.state.windows.count == 3 }
        let workspace1 = try #require(
            menu(of: engine).first { item in
                if case .workspace(let row) = item { row.id == WorkspaceID(rawValue: 1) } else { false }
            })

        engine.choose(workspace1)
        engine.finish()
        await loop.value

        #expect(
            windowSystem.calls == [
                .park(terminal11, parkPoint),
                .park(terminal12, parkPoint),
                .restore(terminal11, terminalFrame),
                .restore(terminal12, vimFrame),
                // Each app has its own lane: Notes' park is not held behind Terminal's focus.
                .focus(terminal11),
                .park(notes21, parkPoint),
            ])
        #expect(engine.state.desk.shown[laptop.id] == WorkspaceID(rawValue: 1))
    }

    @Test(.timeLimit(.minutes(1)), arguments: [true, false])
    func `a workspace row switches the focused display, the AW2724HF after an activation there`(
        isTheExternalFocused: Bool
    ) async throws {
        let (macBook, external) = (OwnerDisplays.macBookID, OwnerDisplays.externalID)
        let notes = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)
        let windowSystem = FakeWindowSystem(apps: [
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: 501, processStart: 5_010,
                activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 11, frame: terminalFrame)
                ])),
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.Notes"), pid: 502, processStart: 5_020,
                activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(
                        role: "AXWindow", subrole: "AXStandardWindow", windowID: 21,
                        frame: Frame(x: -142, y: -950, width: 960, height: 630))
                ])),
        ])
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: OwnerDisplays.arrangementA), windowSystem: windowSystem,
            runtimeStateFile: FakeRuntimeStateFile(), bootSession: BootSessionID(rawValue: 1),
            trustSource: FakeTrustSource(initial: true), nativeTilingDetector: FakeNativeTilingDetector(initial: false),
            services: [], hud: FakeHUD(), scheduler: scheduler)
        engine.watchTrustAndTiling()
        await engine.launching?.value
        let loop = Task { await engine.run() }
        await waitUntil { engine.state.windows.count == 2 }
        engine.send(.newWorkspace)
        engine.send(.switchTo(WorkspaceID(rawValue: 1)))
        engine.send(
            isTheExternalFocused
                ? .activated(pid: 502, focusedWindow: 21) : .activated(pid: 501, focusedWindow: 11))
        let focused = isTheExternalFocused ? external : macBook
        await waitUntil {
            engine.state.workspaces.count == 3 && engine.state.desk.shown[macBook] == WorkspaceID(rawValue: 1)
                && engine.state.focusedDisplay == focused
        }
        await engine.waitForEffects()
        let row = try #require(
            menu(of: engine).first { item in
                if case .workspace(let row) = item { row.id == WorkspaceID(rawValue: 3) } else { false }
            })
        let callsBefore = windowSystem.calls.count

        engine.choose(row)
        engine.finish()
        await loop.value
        await engine.waitForEffects()

        let parksNotes = windowSystem.calls.dropFirst(callsBefore).contains {
            if case .park(notes, _) = $0 { true } else { false }
        }
        #expect(engine.state.invariantViolations() == [])
        #expect(
            engine.state.desk.shown
                == (isTheExternalFocused
                    ? [macBook: WorkspaceID(rawValue: 1), external: WorkspaceID(rawValue: 3)]
                    : [macBook: WorkspaceID(rawValue: 3), external: WorkspaceID(rawValue: 2)]))
        #expect(parksNotes == isTheExternalFocused)
    }

    @Test
    func
        `Rename… opens for the AW2724HF's workspace after an activation there, and for the MacBook's after a click in its menu bar`()
        async throws
    {
        let (macBook, external) = (OwnerDisplays.macBookID, OwnerDisplays.externalID)
        let windowSystem = FakeWindowSystem(apps: [
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: 501, processStart: 5_010,
                activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 11, frame: terminalFrame)
                ])),
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.Notes"), pid: 502, processStart: 5_020,
                activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(
                        role: "AXWindow", subrole: "AXStandardWindow", windowID: 21,
                        frame: Frame(x: -142, y: -950, width: 960, height: 630))
                ])),
        ])
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: OwnerDisplays.arrangementA), windowSystem: windowSystem,
            runtimeStateFile: FakeRuntimeStateFile(), bootSession: BootSessionID(rawValue: 1),
            trustSource: FakeTrustSource(initial: true), nativeTilingDetector: FakeNativeTilingDetector(initial: false),
            services: [], hud: FakeHUD(), scheduler: scheduler)
        engine.watchTrustAndTiling()
        await engine.launching?.value
        await engine.process(
            .launched(
                persisted: nil,
                observation: await windowSystem.observe(displays: OwnerDisplays.arrangementA, time: scheduler.now),
                bootSession: BootSessionID(rawValue: 1)))
        let onMacBook = try #require(engine.state.desk.shown[macBook])
        let onExternal = try #require(engine.state.desk.shown[external])
        #expect(onMacBook != onExternal)

        await engine.process(.activated(pid: 502, focusedWindow: 21))
        engine.openRename()
        #expect(engine.renaming == onExternal)
        engine.cancelRename()

        // The MacBook's menu bar: above its visible frame, which starts at y 33.
        await engine.process(.pointer(.down(location: CGPoint(x: 700, y: 10), window: nil)))
        engine.openRename()

        #expect(engine.state.focusedDisplay == macBook)
        #expect(engine.renaming == onMacBook)
    }
}
