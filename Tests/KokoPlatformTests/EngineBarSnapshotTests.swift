import CoreGraphics
import KokoCore
import KokoPlatform
import Testing

/// When the Engine writes `snapshot.json` and posts the desk change: after
/// the `state.json` write it follows, one at a time, and never holding up an
/// event's effects (ADR-0009).
@MainActor
struct EngineBarSnapshotTests {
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
    private let bootSession = BootSessionID(rawValue: 1)
    private let scheduler = FakeScheduler()
    private let log = CallLog()
    private let file: FakeRuntimeStateFile
    private let snapshotFile: FakeBarSnapshotFile
    private let notifier: FakeDeskChangeNotifier
    private let windowSystem: FakeWindowSystem

    private struct WriteFailed: Error {}

    init() {
        file = FakeRuntimeStateFile(log: log)
        snapshotFile = FakeBarSnapshotFile(log: log)
        notifier = FakeDeskChangeNotifier(log: log)
        windowSystem = FakeWindowSystem(apps: [Self.terminal(title: "~")])
    }

    /// Terminal with windows 11 and 12; 11 has `title`.
    private static func terminal(title: String) -> ObservedApp {
        ObservedApp(
            bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: 501, processStart: 5_010,
            activationPolicy: .regular, isKoko: false,
            answer: .answered([
                WindowCandidate(
                    role: "AXWindow", subrole: "AXStandardWindow", windowID: 11,
                    frame: Frame(x: 40, y: 60, width: 800, height: 500), title: title),
                WindowCandidate(
                    role: "AXWindow", subrole: "AXStandardWindow", windowID: 12,
                    frame: Frame(x: 600, y: 200, width: 800, height: 500)),
            ]))
    }

    private func notes() -> ObservedApp {
        ObservedApp(
            bundleID: BundleID(rawValue: "com.apple.Notes"), pid: 502, processStart: 5_020,
            activationPolicy: .regular, isKoko: false,
            answer: .answered([
                WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 21, frame: notesFrame)
            ]))
    }

    private func makeEngine(displays: [Display]? = nil) -> Engine {
        Engine(
            displayProvider: FakeDisplayProvider(displays: displays ?? [laptop]), windowSystem: windowSystem,
            runtimeStateFile: file, bootSession: bootSession, trustSource: FakeTrustSource(initial: true),
            nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: FakeHUD(),
            scheduler: scheduler, barSnapshotFile: snapshotFile, deskChangeNotifier: notifier)
    }

    /// A trusted Engine that has handled its launch, with its snapshot
    /// written: Terminal's windows 11 and 12 are workspace 1.
    private func launchedEngine() async -> Engine {
        let engine = makeEngine()
        engine.watchTrustAndTiling()
        await engine.launching?.value
        await engine.process(.launched(persisted: nil, observation: await observation(), bootSession: bootSession))
        await settle(engine)
        return engine
    }

    private func observation() async -> Observation {
        await windowSystem.observe(displays: [laptop], time: scheduler.now)
    }

    /// Waits for every effect, state write and snapshot write started so far.
    private func settle(_ engine: Engine) async {
        await engine.waitForEffects()
        await engine.writing?.value
        await engine.snapshotWriting?.value
    }

    /// Yields until `condition` holds, a bounded number of times.
    private func yield(until condition: () -> Bool) async {
        for _ in 0..<10_000 where !condition() {
            await Task.yield()
        }
    }

    @Test func `a switch writes a snapshot whose active is the new workspace, after state.json and before the post`()
        async
    {
        let engine = await launchedEngine()
        await engine.process(.newWorkspace)
        await settle(engine)
        let start = log.calls.count

        await engine.process(.switchTo(WorkspaceID(rawValue: 1)))
        await settle(engine)

        #expect(Array(log.calls[start...]) == [.stateWritten, .snapshotWritten, .deskChangePosted])
        #expect(snapshotFile.written.map(\.active) == [1, 2, 1])
        #expect(snapshotFile.written.last?.workspaces.map(\.id) == [1, 2])
    }

    @Test(.timeLimit(.minutes(1)))
    func `while the snapshot write is held, a switch's restores and parks still run, and the post waits for the write`()
        async
    {
        let engine = await launchedEngine()
        await engine.process(.newWorkspace)
        windowSystem.apps.append(notes())
        await engine.process(.observed(await observation()))
        await settle(engine)
        let posts = notifier.postCount
        let callsBefore = windowSystem.calls.count
        snapshotFile.holdsWrites = true

        // Not awaited before the release: a `process` that waited for the
        // held write would never dispatch, and the test would hang, not fail.
        let switching = Task { await engine.process(.switchTo(WorkspaceID(rawValue: 1))) }
        let switchCalls: [FakeWindowSystem.Call] = [
            .park(notes21, parkPoint), .restore(terminal11, terminalFrame), .restore(terminal12, vimFrame),
        ]
        await yield {
            snapshotFile.inFlight == 1 && switchCalls.allSatisfy(windowSystem.calls[callsBefore...].contains)
        }

        let calls = windowSystem.calls[callsBefore...]
        for call in switchCalls { #expect(calls.contains(call)) }
        #expect(snapshotFile.inFlight == 1)
        #expect(notifier.postCount == posts)

        snapshotFile.release()
        await switching.value
        await settle(engine)

        #expect(notifier.postCount == posts + 1)
        #expect(snapshotFile.written.last?.active == 1)
    }

    @Test(.timeLimit(.minutes(1)))
    func `two switches in a row write their snapshots one at a time, the second after the first`() async {
        let engine = await launchedEngine()
        await engine.process(.newWorkspace)
        await settle(engine)
        snapshotFile.holdsWrites = true

        await engine.process(.switchTo(WorkspaceID(rawValue: 1)))
        await engine.process(.switchTo(WorkspaceID(rawValue: 2)))
        // A second write let start while the first is held would show here.
        await yield { snapshotFile.inFlight > 1 }
        snapshotFile.release()
        await settle(engine)

        #expect(snapshotFile.maxInFlight == 1)
        #expect(snapshotFile.written.map(\.active) == [1, 2, 1, 2])
        #expect(notifier.postCount == 4)
    }

    @Test(.timeLimit(.minutes(1)))
    func `quit returns only after the pending snapshot write and its post`() async {
        snapshotFile.holdsWrites = true
        let engine = makeEngine()
        engine.start()
        await engine.launching?.value

        let quitting = Task {
            await engine.quit()
            log.record(.quitReturned)
        }
        await yield { file.writeCount == 2 }
        await yield { log.calls.contains(.quitReturned) }
        #expect(!log.calls.contains(.quitReturned))

        snapshotFile.release()
        await quitting.value

        #expect(log.calls == [.stateWritten, .stateWritten, .snapshotWritten, .deskChangePosted, .quitReturned])
    }

    @Test func `a title-only change writes no snapshot and posts nothing`() async {
        let engine = await launchedEngine()
        windowSystem.apps = [Self.terminal(title: "make")]

        await engine.process(.observed(await observation()))
        scheduler.advance(by: Engine.titleWriteDelay)
        await settle(engine)

        #expect(file.writeCount == 2)
        #expect(snapshotFile.written.count == 1)
        #expect(notifier.postCount == 1)
    }

    @Test func `a focus change within the workspace leaves the snapshot as it was and posts nothing`() async {
        let engine = await launchedEngine()

        await engine.process(.activated(pid: 501, focusedWindow: 12))
        await settle(engine)

        #expect(snapshotFile.written.count == 1)
        #expect(notifier.postCount == 1)
    }

    /// A click on the AW2724HF's bare desktop changes only the focused
    /// display, which state.json does not hold: the bar still learns that
    /// the AW's workspace is now the focused one.
    @Test
    func `a click that only moves the focus to the other display writes a snapshot with its workspace as focused`()
        async throws
    {
        let displays = OwnerDisplays.arrangementA
        let engine = makeEngine(displays: displays)
        engine.watchTrustAndTiling()
        await engine.launching?.value
        await engine.process(
            .launched(
                persisted: nil, observation: await windowSystem.observe(displays: displays, time: scheduler.now),
                bootSession: bootSession))
        await settle(engine)
        let before = try #require(snapshotFile.written.last)
        let awWorkspace = try #require(before.displays.first { $0.id == OwnerDisplays.externalID.key }?.active)
        #expect(before.focused == before.active)
        let (calls, writes, posts) = (log.calls.count, snapshotFile.written.count, notifier.postCount)

        let bareDesktop = CGPoint(x: displays[1].frame.x + 1700, y: displays[1].frame.y + 900)
        await engine.process(.pointer(.down(location: bareDesktop, window: nil)))
        await settle(engine)

        let after = try #require(snapshotFile.written.last)
        #expect(snapshotFile.written.count == writes + 1)
        #expect(notifier.postCount == posts + 1)
        #expect(Array(log.calls[calls...]) == [.snapshotWritten, .deskChangePosted])
        #expect(after.focused == awWorkspace)
        #expect(after.active == before.active)
        #expect(after.displays == before.displays)
    }

    @Test func `a failed snapshot write posts nothing, and the next change writes and posts again`() async {
        let engine = await launchedEngine()
        snapshotFile.error = WriteFailed()

        await engine.process(.newWorkspace)
        await settle(engine)
        #expect(notifier.postCount == 1)

        snapshotFile.error = nil
        await engine.process(.switchTo(WorkspaceID(rawValue: 1)))
        await settle(engine)

        #expect(snapshotFile.written.map(\.active) == [1, 1])
        #expect(snapshotFile.written.last?.workspaces.count == 2)
        #expect(notifier.postCount == 2)
    }

    @Test func `a failed state write is followed by no snapshot, and the next change catches up`() async {
        let engine = await launchedEngine()
        file.writeError = WriteFailed()

        await engine.process(.newWorkspace)
        await settle(engine)
        #expect(snapshotFile.written.count == 1)
        #expect(notifier.postCount == 1)

        file.writeError = nil
        await engine.process(.switchTo(WorkspaceID(rawValue: 1)))
        await settle(engine)

        #expect(snapshotFile.written.last?.workspaces.count == 2)
        #expect(notifier.postCount == 2)
    }

    @Test func `a switch on the AW2724HF writes one snapshot that differs only in the AW's active, and posts once`()
        async throws
    {
        let displays = OwnerDisplays.arrangementA
        let engine = makeEngine(displays: displays)
        engine.watchTrustAndTiling()
        await engine.launching?.value
        await engine.process(
            .launched(
                persisted: nil, observation: await windowSystem.observe(displays: displays, time: scheduler.now),
                bootSession: bootSession))
        await engine.process(.newWorkspace)
        await engine.process(.switchTo(WorkspaceID(rawValue: 1)))
        await settle(engine)
        let before = try #require(snapshotFile.written.last)
        #expect(before.displays.map(\.id) == [OwnerDisplays.macBookID.key, OwnerDisplays.externalID.key])
        #expect(before.displays.map(\.active) == [1, 2])
        let (writes, posts) = (snapshotFile.written.count, notifier.postCount)

        await engine.process(.switchToNumber(3, display: OwnerDisplays.externalID))
        await settle(engine)

        let after = try #require(snapshotFile.written.last)
        #expect(snapshotFile.written.count == writes + 1)
        #expect(notifier.postCount == posts + 1)
        #expect(
            after.displays == [
                before.displays[0],
                BarSnapshot.Display(
                    id: before.displays[1].id, frame: before.displays[1].frame, isMain: false, active: 3),
            ])
        #expect(after.active == before.active)
        #expect(after.workspaces == before.workspaces)
        #expect(
            [after.protocolVersion, Int(after.pid)] == [before.protocolVersion, Int(before.pid)]
                && after.ready == before.ready)
    }
}
