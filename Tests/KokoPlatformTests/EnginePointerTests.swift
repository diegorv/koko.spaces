import CoreGraphics
import KokoCore
import KokoPlatform
import Testing

@MainActor
struct EnginePointerTests {
    private let laptop = Display(
        id: DisplayID(uuid: "37D8832A-2D66-02CA-B9F7-8F30A301B230", index: 0),
        frame: Frame(x: 0, y: 0, width: 1512, height: 982),
        visibleFrame: Frame(x: 0, y: 33, width: 1512, height: 949),
        isMain: true)
    private static let notesFrame = Frame(x: 400, y: 300, width: 600, height: 400)
    private static let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)

    private let trustSource = FakeTrustSource(initial: true)
    private let scheduler = FakeScheduler()
    private let mouseTap = FakeMouseTap()
    private let shiftKey = FakeShiftKey()
    /// Notes' window 21 in front of Terminal's window 11; they overlap around (500, 400).
    private let windowSystem = FakeWindowSystem(apps: [
        app(pid: 502, "com.apple.Notes", windowID: 21, frame: notesFrame),
        app(pid: 501, "com.apple.Terminal", windowID: 11, frame: terminalFrame),
    ])
    private let pointer: PointerService

    init() {
        pointer = PointerService(
            mouseTap: mouseTap, windowSystem: windowSystem, scheduler: scheduler,
            isShiftDown: { [shiftKey] in shiftKey.read() })
    }

    private static func app(pid: Int32, _ bundleID: String, windowID: UInt32, frame: Frame) -> ObservedApp {
        ObservedApp(
            bundleID: BundleID(rawValue: bundleID), pid: pid, processStart: Double(pid) * 10,
            activationPolicy: .regular, isKoko: false,
            answer: .answered([
                WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: windowID, frame: frame)
            ]))
    }

    /// An Engine whose services are the pointer service and the effect
    /// dispatcher, after its launch observation when trusted from the start.
    private func makeEngine() async -> Engine {
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: [laptop]), windowSystem: windowSystem,
            runtimeStateFile: FakeRuntimeStateFile(), bootSession: BootSessionID(rawValue: 1),
            trustSource: trustSource, nativeTilingDetector: FakeNativeTilingDetector(initial: false),
            services: [pointer], hud: FakeHUD(), scheduler: scheduler)
        pointer.connect(to: engine)
        engine.watchTrustAndTiling()
        await engine.launching?.value
        return engine
    }

    /// Handles every event sent so far and ends the Engine's stream.
    private func settle(_ engine: Engine) async {
        await pointer.handling?.value
        engine.finish()
        await engine.run()
    }

    private func key(of windowID: UInt32, in engine: Engine) -> WindowKey? {
        engine.state.windows.values.first { $0.binding.windowID == windowID }?.key
    }

    @Test func `the mouse tap starts on the grant edge and stops on revocation`() async {
        trustSource.initial = false
        let engine = await makeEngine()
        #expect(mouseTap.calls == [])

        trustSource.report(true)
        #expect(mouseTap.calls == [.start])
        #expect(mouseTap.isListening)

        trustSource.report(false)
        #expect(mouseTap.calls == [.start, .stop])
        #expect(!mouseTap.isListening)

        trustSource.report(true)
        #expect(mouseTap.calls == [.start, .stop, .start])
        #expect(engine.trust == .trusted)
    }

    @Test func `a mouse-down grabs the frontmost window under the cursor in the CoreGraphics window list`() async throws
    {
        let engine = await makeEngine()
        let cursor = CGPoint(x: 500, y: 400)

        mouseTap.send(.down(at: cursor))
        await settle(engine)

        let notes = try #require(key(of: 21, in: engine))
        #expect(
            engine.state.drag
                == .armed(
                    Grab(
                        window: notes, startFrame: Self.notesFrame, frame: Self.notesFrame, cursor: cursor,
                        isShiftDown: false)))
    }

    @Test func `a mouse-down over the bare desktop grabs nothing`() async {
        let engine = await makeEngine()

        mouseTap.send(.down(at: CGPoint(x: 1300, y: 900)))
        await settle(engine)

        #expect(engine.state.drag == .idle)
    }

    @Test func `the grabbed window's frames during a drag come from the CoreGraphics window list`() async {
        let engine = await makeEngine()

        mouseTap.send(.down(at: CGPoint(x: 100, y: 100)))
        await pointer.handling?.value
        // Only CoreGraphics sees the move; Accessibility keeps the old frame.
        windowSystem.onScreenWindowListOverride = [
            WindowListEntry(windowID: 21, pid: 502, layer: 0, bounds: Self.notesFrame),
            WindowListEntry(
                windowID: 11, pid: 501, layer: 0, bounds: Frame(x: 90, y: 60, width: 800, height: 500)),
        ]
        mouseTap.send(.dragged(to: CGPoint(x: 150, y: 100)))
        await settle(engine)

        guard case .moving(let grab, _) = engine.state.drag else {
            Issue.record("expected a move, got \(engine.state.drag)")
            return
        }
        #expect(grab.frame == Frame(x: 90, y: 60, width: 800, height: 500))
        #expect(grab.cursor == CGPoint(x: 150, y: 100))
    }

    @Test func `a mouse-up asks for exactly one observation`() async {
        let engine = await makeEngine()
        #expect(windowSystem.observationCount == 1)

        mouseTap.send(.down(at: CGPoint(x: 100, y: 100)), .up(at: CGPoint(x: 100, y: 100)))
        await pointer.handling?.value
        await engine.scanning?.value

        #expect(windowSystem.observationCount == 2)
    }

    @Test func `⇧ is read every 1/30 s only while a drag moves, and each change is exactly one pointer event`() async {
        var events: [PointerEvent] = []
        pointer.onPointer = { events.append($0) }
        pointer.start()
        let interval = PointerService.flagsInterval
        #expect(interval == .seconds(1) / 30)

        mouseTap.send(.down(at: CGPoint(x: 100, y: 100)))
        scheduler.advance(by: .seconds(1))
        #expect(shiftKey.readCount == 0)

        mouseTap.send(.dragged(to: CGPoint(x: 120, y: 100)))
        #expect(shiftKey.readCount == 1)
        scheduler.advance(by: interval)
        scheduler.advance(by: interval)
        #expect(shiftKey.readCount == 3)

        shiftKey.isDown = true
        scheduler.advance(by: interval)
        scheduler.advance(by: interval)
        scheduler.advance(by: interval)
        shiftKey.isDown = false
        scheduler.advance(by: interval)
        #expect(shiftKey.readCount == 7)

        mouseTap.send(.up(at: CGPoint(x: 120, y: 100)))
        scheduler.advance(by: .seconds(1))
        await pointer.handling?.value

        #expect(shiftKey.readCount == 7)
        #expect(
            events.filter { if case .shiftChanged = $0 { true } else { false } } == [
                .shiftChanged(isShiftDown: true), .shiftChanged(isShiftDown: false),
            ])
    }

    @Test func `⇧ already held at the first drag arrives at once`() async {
        var events: [PointerEvent] = []
        pointer.onPointer = { events.append($0) }
        pointer.start()
        shiftKey.isDown = true

        mouseTap.send(.down(at: CGPoint(x: 100, y: 100)), .dragged(to: CGPoint(x: 120, y: 100)))
        await pointer.handling?.value

        #expect(events.first { if case .shiftChanged = $0 { true } else { false } } == .shiftChanged(isShiftDown: true))
    }

    /// Moves Terminal by a drag, then presses ⇧, and, when `thenReleases`,
    /// releases it, with no mouse event after the drag.
    private func dragTerminalAndPressShift(thenReleases: Bool) async -> Engine {
        let engine = await makeEngine()
        mouseTap.send(.down(at: CGPoint(x: 100, y: 100)))
        await pointer.handling?.value
        windowSystem.move(LiveBinding(pid: 501, processStart: 5_010, windowID: 11)) { $0.x += 50 }
        mouseTap.send(.dragged(to: CGPoint(x: 150, y: 100)))
        shiftKey.isDown = true
        scheduler.advance(by: PointerService.flagsInterval)
        if thenReleases {
            shiftKey.isDown = false
            scheduler.advance(by: PointerService.flagsInterval)
        }
        await settle(engine)
        return engine
    }

    @Test func `pressing ⇧ mid-drag hides the zones without the mouse moving`() async {
        let engine = await dragTerminalAndPressShift(thenReleases: false)

        guard case .moving(let grab, _) = engine.state.drag else {
            Issue.record("expected a move, got \(engine.state.drag)")
            return
        }
        #expect(grab.isShiftDown)
        #expect(ZoneOverlayModel(engine.state).zones.isEmpty)
    }

    @Test func `releasing ⇧ mid-drag shows the zones again without the mouse moving`() async {
        let engine = await dragTerminalAndPressShift(thenReleases: true)

        guard case .moving(let grab, _) = engine.state.drag else {
            Issue.record("expected a move, got \(engine.state.drag)")
            return
        }
        #expect(!grab.isShiftDown)
        #expect(!ZoneOverlayModel(engine.state).zones.isEmpty)
    }
}
