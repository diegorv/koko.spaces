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

    /// Meet's picture in picture is such a floating window, in front of Notes.
    @Test func `a mouse-down notes every window under the cursor, at any layer`() async throws {
        let floating = WindowListEntry(
            windowID: 39, pid: 501, layer: 3, bounds: Frame(x: 450, y: 350, width: 300, height: 200))
        windowSystem.onScreenWindowListOverride = [
            floating,
            WindowListEntry(windowID: 21, pid: 502, layer: 0, bounds: Self.notesFrame),
            WindowListEntry(windowID: 11, pid: 501, layer: 0, bounds: Self.terminalFrame),
        ]
        let engine = await makeEngine()

        mouseTap.send(.down(at: CGPoint(x: 500, y: 400)))
        await settle(engine)

        #expect(engine.state.unfollowedWindows == [39, 21, 11])
        let notes = try #require(key(of: 21, in: engine))
        guard case .armed(let grab) = engine.state.drag else {
            Issue.record("expected the mouse-down to arm a grab")
            return
        }
        #expect(grab.window == notes)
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

    /// Notes' Dock item, below its window.
    private static let notesDockItem = Frame(x: 900, y: 930, width: 48, height: 48)
    private static let onNotesDockItem = CGPoint(x: 920, y: 950)
    /// Notes' floating window 39, at layer 3, as Meet's picture in picture is Chrome's.
    private static let floatingFrame = Frame(x: 1000, y: 500, width: 300, height: 200)

    /// Waits until the pointer inputs, the scan and the events sent so far
    /// are handled and their effects carried out, the Engine's loop running.
    private func drain(_ engine: Engine) async {
        await pointer.handling?.value
        await engine.scanning?.value
        for _ in 0..<10_000 where engine.queuedEventCount > 0 { await Task.yield() }
        await engine.waitForEffects()
    }

    /// An Engine with its loop running that shows a new, empty workspace
    /// while Notes' window 21 is parked in the launch workspace, returned,
    /// and Notes is in front with its floating window 39 focused after a
    /// click in it (the mute button of Meet's picture in picture). Scans 6 s
    /// apart have refused window 39 for good. End it with `finish(_:)`.
    private func notesInFrontOnItsFloatingWindow() async throws -> (
        run: (engine: Engine, loop: Task<Void, Never>), notesWorkspace: WorkspaceID
    ) {
        windowSystem.dockItems = [(frame: Self.notesDockItem, pid: 502)]
        let engine = await makeEngine()
        let loop = Task { await engine.run() }
        await drain(engine)
        let notesWorkspace = try #require(engine.state.desk.shown[laptop.id])
        engine.send(.newWorkspace)
        engine.send(.setBuildMode(false))
        await drain(engine)
        let parked = try #require(windowSystem.frame(of: 21))
        windowSystem.apps[0] = ObservedApp(
            bundleID: BundleID(rawValue: "com.apple.Notes"), pid: 502, processStart: 5_020,
            activationPolicy: .regular, isKoko: false,
            answer: .answered([
                WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 21, frame: parked),
                WindowCandidate(
                    role: "AXWindow", subrole: "AXStandardWindow", windowID: 39, layer: 3, frame: Self.floatingFrame),
            ]))
        for _ in 0..<2 {
            engine.requestScan()
            await drain(engine)
            scheduler.advance(by: .seconds(6))
        }
        windowSystem.frontmostWindow = 39
        mouseTap.send(.down(at: Self.floatingFrame.center))
        await drain(engine)
        engine.send(.activated(pid: 502, focusedWindow: 39))
        mouseTap.send(.up(at: Self.floatingFrame.center))
        await drain(engine)
        #expect(engine.state.desk.shown[laptop.id] != notesWorkspace)
        #expect(engine.state.focusedWindow == nil)
        return ((engine, loop), notesWorkspace)
    }

    /// After that click Notes is already the active app: a click on its Dock
    /// item changes no app and no focused window, so macOS reports nothing,
    /// and only the click tells koko.
    @Test
    func
        `a click on the Dock item of the app in front, on a floating window koko refused, shows its parked windows' workspace`()
        async throws
    {
        let (run, notesWorkspace) = try await notesInFrontOnItsFloatingWindow()

        mouseTap.send(.down(at: Self.onNotesDockItem), .up(at: Self.onNotesDockItem))
        await drain(run.engine)

        #expect(run.engine.state.desk.shown[laptop.id] == notesWorkspace)
        await finish(run)
    }

    /// A press and hold (the Dock item's menu) or a drag to reorder activates
    /// nothing: Notes stays in front on its floating window.
    @Test func `a click on another app's Dock item that activates nothing switches nothing`() async throws {
        let terminalDockItem = Frame(x: 960, y: 930, width: 48, height: 48)
        let onTerminalDockItem = CGPoint(x: 980, y: 950)
        let (run, _) = try await notesInFrontOnItsFloatingWindow()
        windowSystem.dockItems.append((frame: terminalDockItem, pid: 501))
        let before = run.engine.state.desk.shown[laptop.id]

        mouseTap.send(.down(at: onTerminalDockItem), .up(at: onTerminalDockItem))
        await drain(run.engine)

        #expect(run.engine.state.desk.shown[laptop.id] == before)
        await finish(run)
    }

    /// An app losing the focus asks for a scan under its own pid (Finder
    /// does): asked after a Dock press on an app that did not come forward,
    /// it still sends the activation of the app in front.
    @Test
    func `an activation asked for after a Dock press on an app not in front is sent for the app in front`()
        async throws
    {
        let (run, notesWorkspace) = try await notesInFrontOnItsFloatingWindow()
        mouseTap.send(.down(at: CGPoint(x: 100, y: 800)), .up(at: CGPoint(x: 100, y: 800)))
        await drain(run.engine)
        #expect(run.engine.state.desk.shown[laptop.id] != notesWorkspace)

        run.engine.requestScan(thenActivateIfFrontmost: 501)
        run.engine.requestScan(thenActivate: 501)
        await drain(run.engine)

        #expect(run.engine.state.desk.shown[laptop.id] == notesWorkspace)
        await finish(run)
    }

    /// The Dock press must not put its condition on an activation another
    /// trigger asked for first.
    @Test
    func `a Dock press on an app not in front leaves an activation already asked for to be sent`() async throws {
        let (run, notesWorkspace) = try await notesInFrontOnItsFloatingWindow()
        mouseTap.send(.down(at: CGPoint(x: 100, y: 800)), .up(at: CGPoint(x: 100, y: 800)))
        await drain(run.engine)
        #expect(run.engine.state.desk.shown[laptop.id] != notesWorkspace)

        run.engine.requestScan(thenActivate: 502)
        run.engine.requestScan(thenActivateIfFrontmost: 501)
        await drain(run.engine)

        #expect(run.engine.state.desk.shown[laptop.id] == notesWorkspace)
        await finish(run)
    }

    /// The scan was asked for while Notes' workspace was shown; a switch
    /// handled before it ends parks Notes' window, and the scan still reads
    /// Notes in front on its floating window.
    @Test
    func
        `an activation naming a refused floating window, read before a switch parked its app's window, does not take the switch back`()
        async throws
    {
        let (run, notesWorkspace) = try await notesInFrontOnItsFloatingWindow()
        let other = try #require(run.engine.state.desk.shown[laptop.id])
        mouseTap.send(.down(at: CGPoint(x: 100, y: 800)), .up(at: CGPoint(x: 100, y: 800)))
        await drain(run.engine)
        run.engine.send(.activated(pid: 502, focusedWindow: 39))
        await drain(run.engine)
        #expect(run.engine.state.desk.shown[laptop.id] == notesWorkspace)

        run.engine.requestScan(thenActivate: 502)
        run.engine.send(.switchTo(other))
        await drain(run.engine)

        #expect(run.engine.state.desk.shown[laptop.id] == other)
        await finish(run)
    }

    /// An Engine with its loop running, Notes' window 21 parked in the launch
    /// workspace and Terminal's window 11 shown in a second one.
    private func notesAndTerminalInTwoWorkspaces() async throws -> (
        run: (engine: Engine, loop: Task<Void, Never>), notes: WorkspaceID, terminal: WorkspaceID
    ) {
        let engine = await makeEngine()
        let loop = Task { await engine.run() }
        await drain(engine)
        let notes = try #require(engine.state.desk.shown[laptop.id])
        engine.send(.newWorkspace)
        engine.send(.activated(pid: 501, focusedWindow: 11))
        engine.send(.setBuildMode(false))
        await drain(engine)
        let terminal = try #require(engine.state.desk.shown[laptop.id])
        #expect(terminal != notes)
        #expect(engine.state.shownWorkspace(on: laptop.id)?.members.count == 1)
        return ((engine, loop), notes, terminal)
    }

    /// Two switches in a row: koko focuses Notes' window, then parks it. Notes
    /// reports the focus koko gave it only after the second switch, and
    /// answering it would focus Notes again, whose report Terminal's would
    /// answer in turn, without end.
    @Test
    func
        `an app's report of a focus koko gave its window, arriving after a switch parked that window, switches nothing`()
        async throws
    {
        let (run, notes, terminal) = try await notesAndTerminalInTwoWorkspaces()
        run.engine.send(.switchTo(notes))
        run.engine.send(.switchTo(terminal))
        await drain(run.engine)

        run.engine.send(.activated(pid: 502, focusedWindow: 21))
        await drain(run.engine)

        #expect(run.engine.state.desk.shown[laptop.id] == terminal)
        await finish(run)
    }

    @Test func `⌘Tab to a window a switch parked, a while after koko focused it, shows its workspace`() async throws {
        let (run, notes, terminal) = try await notesAndTerminalInTwoWorkspaces()
        run.engine.send(.switchTo(notes))
        run.engine.send(.switchTo(terminal))
        await drain(run.engine)
        scheduler.advance(by: Engine.ownFocusReportTime)

        run.engine.send(.activated(pid: 502, focusedWindow: 21))
        await drain(run.engine)

        #expect(run.engine.state.desk.shown[laptop.id] == notes)
        await finish(run)
    }

    @Test func `a click while koko tracks the focused window asks the Dock nothing`() async {
        windowSystem.dockItems = [(frame: Self.notesDockItem, pid: 502)]
        let engine = await makeEngine()
        let loop = Task { await engine.run() }
        await drain(engine)
        engine.send(.activated(pid: 502, focusedWindow: 21))
        await drain(engine)
        #expect(engine.state.focusedWindow != nil)

        mouseTap.send(.down(at: Self.onNotesDockItem), .up(at: Self.onNotesDockItem))
        await drain(engine)

        #expect(windowSystem.dockItemReadCount == 0)
        await finish((engine, loop))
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

    // MARK: Resizes grabbed just outside the window's edge

    private static let leftHalf = Frame(x: 0, y: 33, width: 756, height: 949)
    private static let rightHalf = Frame(x: 756, y: 33, width: 756, height: 949)
    private let notes = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)
    private let terminal = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)

    /// An Engine with its loop running, on Halves with Notes (A) snapped
    /// into the left zone and Terminal (B) into the right one, both at
    /// their zone frames. End it with `finish(_:)`.
    private func halvesEngine() async throws -> (engine: Engine, loop: Task<Void, Never>) {
        let engine = await makeEngine()
        let loop = Task { await engine.run() }
        let halves = try #require(BuiltInTemplates.all.first { $0.name == "Halves" })
        engine.send(.setBuildMode(true))
        engine.send(.chooseTemplate(halves, on: laptop.id))
        engine.send(.setBuildMode(false))
        try snap(notes, in: engine, to: Self.leftHalf)
        try snap(terminal, in: engine, to: Self.rightHalf)
        for _ in 0..<10_000 where engine.queuedEventCount > 0 { await Task.yield() }
        await engine.waitForEffects()
        #expect(windowSystem.frame(of: 21) == Self.leftHalf)
        #expect(windowSystem.frame(of: 11) == Self.rightHalf)
        return (engine, loop)
    }

    /// Handles every event sent so far and ends a `halvesEngine()` loop.
    private func finish(_ run: (engine: Engine, loop: Task<Void, Never>)) async {
        await pointer.handling?.value
        run.engine.finish()
        await run.loop.value
    }

    /// Sends a drag of `window` by its title bar onto the centre of `zone` and its drop there.
    private func snap(_ window: LiveBinding, in engine: Engine, to zone: Frame) throws {
        let frame = try #require(windowSystem.frame(of: window.windowID))
        let titleBar = CGPoint(x: frame.x + 20, y: frame.y + 10)
        let cursor = zone.center
        let dropped = Frame(
            x: frame.x + cursor.x - titleBar.x, y: frame.y + cursor.y - titleBar.y, width: frame.width,
            height: frame.height)
        let listed = WindowListEntry(windowID: window.windowID, pid: window.pid, layer: 0, bounds: frame)
        engine.send(.pointer(.down(location: titleBar, window: listed)))
        engine.send(.pointer(.dragged(location: cursor, frame: dropped)))
        engine.send(.pointer(.up(location: cursor, frame: dropped)))
    }

    private func arrangement(in engine: Engine) throws -> Arrangement {
        try #require(engine.state.shownWorkspace(on: laptop.id)?.arrangements[engine.state.currentConfiguration])
    }

    private func placement(of window: LiveBinding, in engine: Engine) throws -> Placement? {
        let key = try #require(key(of: window.windowID, in: engine))
        let member = try #require(
            engine.state.shownWorkspace(on: laptop.id)?.members.values.first { $0.window == key }?.id)
        return try arrangement(in: engine).placements[member]
    }

    /// Mouse-down at `grab`, Notes' width set to `width` as macOS would
    /// while resizing it, and a drop with the cursor as far right of Notes'
    /// new edge as the grab was; ⇧ is held from the first drag when `shift` is set.
    private func resizeNotes(grabbedAt grab: CGPoint, to width: Double, shift: Bool = false) async throws {
        let start = try #require(windowSystem.frame(of: 21))
        mouseTap.send(.down(at: grab))
        await pointer.handling?.value
        shiftKey.isDown = shift
        windowSystem.move(notes) { $0.width = width }
        let cursor = CGPoint(x: grab.x + width - start.width, y: grab.y)
        mouseTap.send(.dragged(to: cursor), .up(at: cursor))
    }

    /// The divider of Halves sits at `split` (a fraction of the visible
    /// frame), both windows keep their zones, and each window is at its new
    /// zone frame, the neighbour by a restore.
    private func expectSplit(
        at split: Double, in engine: Engine, sourceLocation: SourceLocation = #_sourceLocation
    ) throws {
        let zones = try #require(try arrangement(in: engine).zoneLayout).zones
        #expect(zones.count == 2, sourceLocation: sourceLocation)
        #expect(abs(zones[0].rect.w - split) < 1e-9, "left zone \(zones[0].rect)", sourceLocation: sourceLocation)
        #expect(abs(zones[1].rect.x - split) < 1e-9, "right zone \(zones[1].rect)", sourceLocation: sourceLocation)
        #expect(
            try placement(of: notes, in: engine) == .zone(id: zones[0].id, display: laptop.id),
            sourceLocation: sourceLocation)
        #expect(
            try placement(of: terminal, in: engine) == .zone(id: zones[1].id, display: laptop.id),
            sourceLocation: sourceLocation)
        let visible = laptop.visibleFrame.rect
        let left = Frame(ZoneGeometry.frame(for: zones[0].rect.fraction, in: visible))
        let right = Frame(ZoneGeometry.frame(for: zones[1].rect.fraction, in: visible))
        #expect(windowSystem.calls.contains(.restore(terminal, right)), sourceLocation: sourceLocation)
        #expect(windowSystem.frame(of: 21) == left, sourceLocation: sourceLocation)
        #expect(windowSystem.frame(of: 11) == right, sourceLocation: sourceLocation)
    }

    @Test
    func `a resize grabbed 2 points outside a zoned window's shared edge, over its neighbour, moves the divider`()
        async throws
    {
        let run = try await halvesEngine()
        let engine = run.engine

        try await resizeNotes(grabbedAt: CGPoint(x: 758, y: 500), to: 900)
        await finish(run)

        try expectSplit(at: 900.0 / 1512, in: engine)
    }

    @Test func `a resize outside the edge that the window list shows only from a later drag is the resized window's`()
        async throws
    {
        let run = try await halvesEngine()
        let engine = run.engine
        let grab = CGPoint(x: 758, y: 500)

        mouseTap.send(.down(at: grab))
        await pointer.handling?.value
        // The window list still shows both windows at their mouse-down sizes.
        mouseTap.send(.dragged(to: CGPoint(x: 800, y: 500)))
        await pointer.handling?.value
        windowSystem.move(notes) { $0.width = 900 }
        let cursor = CGPoint(x: 902, y: 500)
        mouseTap.send(.dragged(to: cursor))
        await pointer.handling?.value
        mouseTap.send(.up(at: cursor))
        await finish(run)

        try expectSplit(at: 900.0 / 1512, in: engine)
    }

    @Test func `a grab switched to a resized window keeps the windows under the mouse-down`() async throws {
        let run = try await halvesEngine()
        let engine = run.engine

        mouseTap.send(.down(at: CGPoint(x: 758, y: 500)))
        await pointer.handling?.value
        let underDown = engine.state.unfollowedWindows
        windowSystem.move(notes) { $0.width = 900 }
        mouseTap.send(.dragged(to: CGPoint(x: 902, y: 500)))
        await finish(run)

        #expect(!underDown.isEmpty)
        #expect(engine.state.unfollowedWindows == underDown)
    }

    @Test func `a grab switches to a resized window at most once per drag`() async throws {
        let run = try await halvesEngine()
        let engine = run.engine

        mouseTap.send(.down(at: CGPoint(x: 758, y: 500)))
        await pointer.handling?.value
        windowSystem.move(notes) { $0.width = 900 }
        mouseTap.send(.dragged(to: CGPoint(x: 902, y: 500)))
        await pointer.handling?.value
        // Notes back at its mouse-down size and Terminal resized: still Notes' drag.
        windowSystem.move(notes) { $0.width = 756 }
        windowSystem.move(terminal) { $0.width = 600 }
        mouseTap.send(.dragged(to: CGPoint(x: 758, y: 500)))
        await finish(run)

        guard case .resizing(let grab) = engine.state.drag else {
            Issue.record("expected a resize, got \(engine.state.drag)")
            return
        }
        #expect(grab.window == key(of: 21, in: engine))
        #expect(grab.frame == Self.leftHalf)
    }

    @Test func `a resize grabbed in the gap between two zoned windows is the resized window's`() async throws {
        let run = try await halvesEngine()
        let engine = run.engine
        // Notes' right edge 4 points left of Terminal's left edge.
        windowSystem.move(notes) { $0.width = 752 }

        try await resizeNotes(grabbedAt: CGPoint(x: 754, y: 500), to: 900)
        await finish(run)

        try expectSplit(at: 900.0 / 1512, in: engine)
    }

    @Test func `a move started 2 points outside a neighbour's edge stays a move of the window under the cursor`()
        async throws
    {
        let run = try await halvesEngine()
        let engine = run.engine

        mouseTap.send(.down(at: CGPoint(x: 758, y: 500)))
        await pointer.handling?.value
        windowSystem.move(terminal) { $0.x += 50 }
        mouseTap.send(.dragged(to: CGPoint(x: 808, y: 500)))
        await finish(run)

        guard case .moving(let grab, _) = engine.state.drag else {
            Issue.record("expected a move, got \(engine.state.drag)")
            return
        }
        #expect(grab.window == key(of: 11, in: engine))
        #expect(grab.frame == Frame(x: 806, y: 33, width: 756, height: 949))
    }

    @Test func `with ⇧ held, a resize grabbed outside the edge is a free placement of the resized window`()
        async throws
    {
        let run = try await halvesEngine()
        let engine = run.engine
        let before = try arrangement(in: engine)
        let terminalPlacement = try placement(of: terminal, in: engine)
        let callsBefore = windowSystem.calls

        try await resizeNotes(grabbedAt: CGPoint(x: 758, y: 500), to: 900, shift: true)
        await finish(run)

        #expect(
            try placement(of: notes, in: engine)
                == .free(frame: Frame(x: 0, y: 33, width: 900, height: 949), display: laptop.id))
        #expect(try placement(of: terminal, in: engine) == terminalPlacement)
        #expect(try arrangement(in: engine).zoneLayout == before.zoneLayout)
        #expect(windowSystem.calls == callsBefore)
        #expect(windowSystem.frame(of: 11) == Self.rightHalf)
    }

    // MARK: Two displays

    @Test func `on arrangement A a drop on a zone of the AW2724HF emits one restore at that zone's frame`() async throws
    {
        let terminalWindow = FakeWindowSystem(apps: [
            Self.app(pid: 501, "com.apple.Terminal", windowID: 11, frame: Self.terminalFrame)
        ])
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: OwnerDisplays.arrangementA), windowSystem: terminalWindow,
            runtimeStateFile: FakeRuntimeStateFile(), bootSession: BootSessionID(rawValue: 1),
            trustSource: FakeTrustSource(initial: true), nativeTilingDetector: FakeNativeTilingDetector(initial: false),
            services: [], hud: FakeHUD(), scheduler: scheduler)
        engine.watchTrustAndTiling()
        await engine.launching?.value
        let loop = Task { await engine.run() }
        let external = OwnerDisplays.arrangementA[1]
        let leftHalf = Frame(x: -242, y: -1_050, width: 960, height: 1_050)
        let titleBar = CGPoint(x: 60, y: 70)
        let cursor = CGPoint(x: 100, y: -500)
        let dropped = Frame(
            x: Self.terminalFrame.x + cursor.x - titleBar.x, y: Self.terminalFrame.y + cursor.y - titleBar.y,
            width: Self.terminalFrame.width, height: Self.terminalFrame.height)
        let listed = WindowListEntry(windowID: 11, pid: 501, layer: 0, bounds: Self.terminalFrame)

        engine.send(.pointer(.down(location: titleBar, window: listed)))
        engine.send(.pointer(.dragged(location: cursor, frame: dropped)))
        engine.send(.pointer(.up(location: cursor, frame: dropped)))
        for _ in 0..<10_000 where engine.queuedEventCount > 0 { await Task.yield() }
        await engine.waitForEffects()
        engine.finish()
        await loop.value

        let restores = terminalWindow.calls.filter { if case .restore = $0 { true } else { false } }
        #expect(restores == [.restore(terminal, leftHalf)])
        #expect(terminalWindow.frame(of: 11) == leftHalf)
        #expect(external.visibleFrame.rect.contains(leftHalf.rect))
        let key = try #require(key(of: 11, in: engine))
        #expect(engine.state.shownWorkspace(on: external.id)?.members.values.contains { $0.window == key } == true)
    }

    @Test func `on arrangement A a divider moved on the AW2724HF emits restores inside its visible frame only`()
        async throws
    {
        let external = OwnerDisplays.arrangementA[1]
        let mail = LiveBinding(pid: 503, processStart: 5_030, windowID: 31)
        let windows = FakeWindowSystem(apps: [
            Self.app(
                pid: 502, "com.apple.Notes", windowID: 21, frame: Frame(x: -142, y: -950, width: 600, height: 400)),
            Self.app(
                pid: 501, "com.apple.Terminal", windowID: 11, frame: Frame(x: 600, y: -900, width: 600, height: 400)),
            Self.app(pid: 503, "com.apple.mail", windowID: 31, frame: Self.terminalFrame),
        ])
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: OwnerDisplays.arrangementA), windowSystem: windows,
            runtimeStateFile: FakeRuntimeStateFile(), bootSession: BootSessionID(rawValue: 1),
            trustSource: FakeTrustSource(initial: true), nativeTilingDetector: FakeNativeTilingDetector(initial: false),
            services: [], hud: FakeHUD(), scheduler: scheduler)
        engine.watchTrustAndTiling()
        await engine.launching?.value
        let loop = Task { await engine.run() }
        let leftHalf = Frame(x: -242, y: -1_050, width: 960, height: 1_050)
        let rightHalf = Frame(x: 718, y: -1_050, width: 960, height: 1_050)
        for (window, zone) in [(notes, leftHalf), (terminal, rightHalf)] {
            let frame = try #require(windows.frame(of: window.windowID))
            let titleBar = CGPoint(x: frame.x + 20, y: frame.y + 10)
            let dropped = Frame(
                x: frame.x + zone.center.x - titleBar.x, y: frame.y + zone.center.y - titleBar.y, width: frame.width,
                height: frame.height)
            let listed = WindowListEntry(windowID: window.windowID, pid: window.pid, layer: 0, bounds: frame)
            engine.send(.pointer(.down(location: titleBar, window: listed)))
            engine.send(.pointer(.dragged(location: zone.center, frame: dropped)))
            engine.send(.pointer(.up(location: zone.center, frame: dropped)))
        }
        for _ in 0..<10_000 where engine.queuedEventCount > 0 { await Task.yield() }
        await engine.waitForEffects()
        #expect(windows.frame(of: 21) == leftHalf)
        #expect(windows.frame(of: 11) == rightHalf)
        let callsBefore = windows.calls.count

        let resized = Frame(x: -242, y: -1_050, width: 1_100, height: 1_050)
        let edge = CGPoint(x: resized.x + resized.width - 1, y: -500)
        let listed = WindowListEntry(windowID: 21, pid: 502, layer: 0, bounds: leftHalf)
        engine.send(.pointer(.down(location: CGPoint(x: 717, y: -500), window: listed)))
        engine.send(.pointer(.dragged(location: edge, frame: resized)))
        engine.send(.pointer(.up(location: edge, frame: resized)))
        for _ in 0..<10_000 where engine.queuedEventCount > 0 { await Task.yield() }
        await engine.waitForEffects()
        engine.finish()
        await loop.value

        let restores = windows.calls.dropFirst(callsBefore).compactMap { call -> (LiveBinding, Frame)? in
            if case .restore(let binding, let frame) = call { (binding, frame) } else { nil }
        }
        #expect(restores.map(\.0) == [notes, terminal])
        #expect(restores.allSatisfy { external.visibleFrame.rect.contains($0.1.rect) })
        #expect(!restores.contains { $0.0 == mail })
        let neighbour = try #require(windows.frame(of: 11))
        #expect(abs(neighbour.x - (-242 + 1_100)) < 1e-6)
        #expect(abs(neighbour.width - (1_920 - 1_100)) < 1e-6)
        #expect(windows.frame(of: 31) == Self.terminalFrame)
    }
}
