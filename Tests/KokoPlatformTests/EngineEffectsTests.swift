import CoreGraphics
import KokoCore
import KokoPlatform
import Testing

@MainActor
struct EngineEffectsTests {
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
    private let file = FakeRuntimeStateFile()
    private let trustSource = FakeTrustSource(initial: true)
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
    /// windows 11 and 12 are workspace 1.
    private func launchedEngine() async -> Engine {
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: [laptop]), windowSystem: windowSystem,
            runtimeStateFile: file, bootSession: BootSessionID(rawValue: 1), trustSource: trustSource,
            nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: FakeHUD(),
            scheduler: scheduler)
        engine.watchTrustAndTiling()
        await engine.launching?.value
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

    @Test
    func
        `every window-system call comes after the write that records it, and each app's part of a batch arrives as restores, then parks, then focus`()
        async
    {
        let engine = await launchedEngine()
        engine.send(.activated(pid: 501, focusedWindow: 11))
        engine.send(.newWorkspace)
        engine.send(.observed(await notesOpened()))
        engine.send(.switchTo(WorkspaceID(rawValue: 1)))
        var unwrittenCalls: [FakeWindowSystem.Call] = []
        windowSystem.willCall = { [file] call in
            let written = try? file.writtenState()
            func visibility(of binding: LiveBinding) -> Visibility? {
                written?.windows.values.first { $0.binding == binding }?.visibility
            }
            let isWritten =
                switch call {
                case .restore(let binding, let frame): visibility(of: binding) == .shown(frame: frame)
                case .park(let binding, _):
                    if case .parked = visibility(of: binding) { true } else { false }
                case .focus(let binding):
                    if case .shown = visibility(of: binding) { true } else { false }
                case .focusDesktop: true
                }
            if !isWritten { unwrittenCalls.append(call) }
        }

        engine.finish()
        await engine.run()

        #expect(unwrittenCalls == [])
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
    }

    @Test func `sending the last shown window away parks it and focuses the desktop`() async {
        let engine = await launchedEngine()
        engine.send(.newWorkspace)
        engine.send(.switchTo(WorkspaceID(rawValue: 1)))
        engine.send(.activated(pid: 501, focusedWindow: 11))
        engine.send(.sendFrontWindow(toNumber: 2))
        engine.send(.activated(pid: 501, focusedWindow: 12))
        engine.send(.sendFrontWindow(toNumber: 2))

        engine.finish()
        await engine.run()

        #expect(
            windowSystem.calls.suffix(2) == [
                .park(terminal12, parkPoint),
                .focusDesktop,
            ])
    }

    /// Finder's activation after the desktop focus names the desktop (no
    /// window) when the desktop takes the keyboard, or its parked window when
    /// it does not.
    @Test(arguments: [nil, UInt32(31)])
    func `with a Finder window parked in another workspace, the last send focuses the desktop and never that window`(
        finderFocusedWindow: UInt32?
    ) async throws {
        let finder31 = LiveBinding(pid: 503, processStart: 5_030, windowID: 31)
        windowSystem.apps.append(
            ObservedApp(
                bundleID: .finder, pid: 503, processStart: 5_030, activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 31, frame: notesFrame)
                ])))
        let engine = await launchedEngine()
        engine.send(.newWorkspace)
        engine.send(.switchTo(WorkspaceID(rawValue: 1)))
        engine.send(.activated(pid: 503, focusedWindow: 31))
        engine.send(.sendFrontWindow(toNumber: 2))
        engine.send(.activated(pid: 501, focusedWindow: 11))
        engine.send(.sendFrontWindow(toNumber: 2))
        engine.send(.activated(pid: 501, focusedWindow: 12))
        engine.send(.sendFrontWindow(toNumber: 2))
        engine.send(.activated(pid: 503, focusedWindow: finderFocusedWindow))

        engine.finish()
        await engine.run()

        let finderSent = try #require(windowSystem.calls.lastIndex(of: .park(finder31, parkPoint)))
        let afterFinderSend = windowSystem.calls[(finderSent + 1)...]
        #expect(afterFinderSend.last == .focusDesktop)
        #expect(!afterFinderSend.contains { if case .restore(finder31, _) = $0 { true } else { false } })
        #expect(!afterFinderSend.contains(.focus(finder31)))
        #expect(engine.state.desk.active == WorkspaceID(rawValue: 1))
        #expect(engine.state.focusedWindow == nil)
        #expect(
            engine.state.windows.values.first { $0.binding == finder31 }?.visibility == .parked(lastShown: notesFrame))
    }

    @Test func `after a revocation no window-system call is made`() async {
        let engine = await launchedEngine()
        trustSource.report(false)
        engine.send(.newWorkspace)

        engine.finish()
        await engine.run()

        #expect(windowSystem.calls == [])
        #expect(
            engine.state.windows.mapValues(\.visibility) == [
                WindowKey(rawValue: 1): .parked(lastShown: terminalFrame),
                WindowKey(rawValue: 2): .parked(lastShown: vimFrame),
            ])
    }

    @Test func `a revocation in the middle of a batch stops the rest of it`() async {
        let engine = await launchedEngine()
        engine.send(.newWorkspace)
        windowSystem.willCall = { [trustSource] _ in trustSource.report(false) }

        engine.finish()
        await engine.run()

        #expect(windowSystem.calls == [.park(terminal11, parkPoint)])
    }

    @Test func `a failed effect does not stop the rest of the batch`() async {
        let engine = await launchedEngine()
        engine.send(.activated(pid: 501, focusedWindow: 11))
        engine.send(.newWorkspace)
        engine.send(.switchTo(WorkspaceID(rawValue: 1)))
        windowSystem.failingCalls = [.park(terminal11, parkPoint), .restore(terminal11, terminalFrame)]

        engine.finish()
        await engine.run()

        #expect(
            windowSystem.calls == [
                .park(terminal11, parkPoint),
                .park(terminal12, parkPoint),
                .restore(terminal11, terminalFrame),
                .restore(terminal12, vimFrame),
                .focus(terminal11),
            ])
    }
}
