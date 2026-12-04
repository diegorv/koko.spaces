import CoreGraphics
import Foundation
import KokoCore
import KokoPlatform
import Testing

/// How the Engine carries out effects when apps are slow, windows escape, and
/// koko quits or the user logs out.
@MainActor
struct EngineDispatchTests {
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
    private let windowSystem: FakeWindowSystem
    private let cappedReparks = CappedReparks()

    /// The windows the dispatcher reported as escaped past the re-park cap, in order.
    @MainActor private final class CappedReparks {
        var windows: [WindowKey] = []
    }

    private let leftAtParkPoint = LeftAtParkPoint()

    /// The windows the Engine reported as left at their park point, in order.
    @MainActor private final class LeftAtParkPoint {
        var windows: [WindowKey] = []
    }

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

    private func notes() -> ObservedApp {
        ObservedApp(
            bundleID: BundleID(rawValue: "com.apple.Notes"), pid: 502, processStart: 5_020,
            activationPolicy: .regular, isKoko: false,
            answer: .answered([
                WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 21, frame: notesFrame)
            ]))
    }

    /// A day-file folder of this test's own, removed by `records(in:)`.
    private let logFolder = FileManager.default.temporaryDirectory
        .appending(path: "koko-dispatch-log-\(UUID().uuidString)", directoryHint: .isDirectory)
    /// A day-file folder for the quit flush's own lines, removed by `flushLines(in:)`.
    private let flushLogFolder = FileManager.default.temporaryDirectory
        .appending(path: "koko-dispatch-flush-log-\(UUID().uuidString)", directoryHint: .isDirectory)

    /// A launched Engine, as `launchedEngine()`, whose lines go to `logFile`,
    /// with the default re-park-cap and park-point lines, and koko's own pid `pid`,
    /// relaunched from `persisted` when there is one.
    /// Not `trusted`, Accessibility is never granted, so its effect dispatcher never runs.
    private func launchedEngine(
        loggingTo logFile: EventLogFile, settings: UserSettings = UserSettings(), pid: Int32 = 0,
        trusted: Bool = true, persisted: WorkspaceState? = nil
    ) async -> Engine {
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: [laptop]), windowSystem: windowSystem,
            runtimeStateFile: file, bootSession: BootSessionID(rawValue: 1),
            trustSource: FakeTrustSource(initial: trusted),
            nativeTilingDetector: FakeNativeTilingDetector(initial: false),
            services: [], hud: FakeHUD(), scheduler: scheduler, pid: pid, settings: settings,
            eventLog: EventLog(.events, file: logFile))
        engine.watchTrustAndTiling()
        await engine.launching?.value
        await engine.process(
            .launched(persisted: persisted, observation: await observation(), bootSession: BootSessionID(rawValue: 1)))
        return engine
    }

    /// Every record `logFile` wrote, once its queue is on disk; removes the folder.
    private func records(in logFile: EventLogFile) async -> [EventLogRecord] {
        await logFile.finish()
        defer { try? FileManager.default.removeItem(at: logFolder) }
        return EventLogRecord.records(in: (try? EventLogFile.read(folder: logFolder)) ?? Data())
    }

    /// The text of every line `flushLogFile` wrote, once its queue is on disk; removes its folder.
    private func flushLines(in flushLogFile: EventLogFile) async -> [String] {
        await flushLogFile.finish()
        defer { try? FileManager.default.removeItem(at: flushLogFolder) }
        return EventLogRecord.records(in: (try? EventLogFile.read(folder: flushLogFolder)) ?? Data()).map(\.text)
    }

    /// A trusted Engine whose launch has been sent but not handled; its lines
    /// go to `logFile` when there is one, and its quit flushes with
    /// `flushEventLog` and writes the flush's outcome to `flushLog`. Its
    /// settings are saved with `saveSettings`.
    private func trustedEngine(
        displays: [Display]? = nil, loggingTo logFile: EventLogFile? = nil,
        flushLog: EventLog = EventLog(.termination), flushEventLog: (@MainActor () async -> Int)? = nil,
        saveSettings: @escaping @MainActor (UserSettings, Set<SettingsField>) async throws -> Void = { _, _ in }
    ) async -> Engine {
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: displays ?? [laptop]), windowSystem: windowSystem,
            runtimeStateFile: file, bootSession: BootSessionID(rawValue: 1),
            trustSource: FakeTrustSource(initial: true), nativeTilingDetector: FakeNativeTilingDetector(initial: false),
            services: [], hud: FakeHUD(), scheduler: scheduler,
            reparkCapped: { [cappedReparks] in cappedReparks.windows.append($0) },
            leftAtParkPoint: { [leftAtParkPoint] in leftAtParkPoint.windows.append($0) },
            saveSettings: saveSettings, eventLog: EventLog(.events, file: logFile), flushEventLog: flushEventLog,
            flushLog: flushLog)
        engine.watchTrustAndTiling()
        await engine.launching?.value
        return engine
    }

    /// A trusted Engine that has handled its launch: Terminal's windows 11
    /// and 12 are workspace 1.
    private func launchedEngine() async -> Engine {
        let engine = await trustedEngine()
        await engine.process(
            .launched(persisted: nil, observation: await observation(), bootSession: BootSessionID(rawValue: 1)))
        return engine
    }

    private func observation() async -> Observation {
        await windowSystem.observe(displays: [laptop], time: scheduler.now)
    }

    /// The calls made for one app, in order.
    private func calls(of pid: Int32) -> [FakeWindowSystem.Call] {
        windowSystem.calls.filter {
            switch $0 {
            case .restore(let binding, _), .park(let binding, _), .focus(let binding): binding.pid == pid
            case .activateKoko: false
            }
        }
    }

    /// Yields until `condition` holds, a bounded number of times.
    private func yield(until condition: () -> Bool) async {
        for _ in 0..<10_000 where !condition() {
            await Task.yield()
        }
    }

    // MARK: Rapid switches

    enum FocusEvidence: CaseIterable, Sendable {
        case observation, unrelatedMove, ax, mismatchedPID, olderNotice, replacedByAX, newerNotice, sameTarget,
            feedback,
            consumedFeedback, clearedFeedback
    }

    @Test(.timeLimit(.minutes(1)), arguments: FocusEvidence.allCases)
    func `only a newer corroborated foreground choice supersedes the waiting focus`(evidence: FocusEvidence)
        async throws
    {
        var notesApp = notes()
        if case .answered(var candidates) = notesApp.answer {
            candidates.append(
                WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 22, frame: vimFrame))
            notesApp.answer = .answered(candidates)
        }
        windowSystem.apps.append(notesApp)
        let engine = await trustedEngine()
        let loop = Task { await engine.run() }
        defer { engine.finish() }
        _ = await engine.read { _, _ in true }
        let terminal = try #require(engine.state.windows.values.first { $0.binding == self.terminal11 }?.key)
        let notesKey = try #require(engine.state.windows.values.first { $0.binding == self.notes21 }?.key)
        if [.feedback, .consumedFeedback, .clearedFeedback].contains(evidence) {
            await engine.process(.focusWindow(notesKey))
            await engine.waitForEffects()
            if evidence != .feedback {
                let prior = evidence == .consumedFeedback ? notes21 : terminal11
                windowSystem.frontmostWindow = prior.windowID
                engine.requestScan(after: engine.appActivationReceived(pid: prior.pid))
                await engine.scanning?.value
                _ = await engine.read { _, _ in true }
            }
        }
        let old = evidence == .olderNotice ? engine.appActivationReceived(pid: notes21.pid) : nil
        windowSystem.holdsCalls = true
        await engine.process(.putWindowInZone(terminal, zone: 1))
        await yield { windowSystem.heldCallCount == 1 }
        await engine.process(.focusWindow(terminal))
        // A focus call for Notes 21 can activate Notes with its other window in front.
        windowSystem.frontmostWindow = evidence == .sameTarget ? terminal11.windowID : 22
        switch evidence {
        case .observation:
            engine.requestScan()
        case .unrelatedMove:
            await engine.process(.putWindowInZone(notesKey, zone: 2))
            engine.requestScan()
        case .ax:
            engine.send(.activated(pid: terminal11.pid, focusedWindow: terminal12.windowID))
            engine.requestScan(thenActivate: terminal11.pid)
        case .olderNotice:
            engine.requestScan(after: try #require(old))
            engine.requestScan()
        case .replacedByAX:
            engine.requestScan(after: engine.appActivationReceived(pid: notes21.pid))
            engine.requestScan(thenActivate: terminal11.pid)
        case .newerNotice:
            engine.requestScan(after: engine.appActivationReceived(pid: terminal11.pid))
            engine.requestScan(after: engine.appActivationReceived(pid: notes21.pid))
        case .mismatchedPID, .sameTarget:
            engine.requestScan(after: engine.appActivationReceived(pid: terminal11.pid))
        case .feedback, .consumedFeedback, .clearedFeedback:
            engine.requestScan(after: engine.appActivationReceived(pid: notes21.pid))
        }
        await engine.scanning?.value
        _ = await engine.read { _, _ in true }
        let before = windowSystem.calls.count
        windowSystem.releaseCalls()
        engine.finish()
        await loop.value
        let shouldDrop = [.replacedByAX, .newerNotice, .consumedFeedback, .clearedFeedback].contains(evidence)
        #expect(windowSystem.calls.dropFirst(before).contains(.focus(terminal11)) == !shouldDrop)
        #expect(windowSystem.frame(of: 11) == Frame(x: 0, y: 33, width: 756, height: 949))
    }

    @Test(.timeLimit(.minutes(1)))
    func `a newer foreground window leaves an already issued native focus to finish`() async throws {
        windowSystem.apps.append(notes())
        let engine = await trustedEngine()
        let loop = Task { await engine.run() }
        defer { engine.finish() }
        _ = await engine.read { _, _ in true }
        let key = try #require(engine.state.windows.values.first { $0.binding == self.terminal11 }?.key)
        windowSystem.holdsCalls = true
        await engine.process(.focusWindow(key))
        await yield { windowSystem.heldCallCount == 1 }
        #expect(windowSystem.calls == [.focus(terminal11)])
        windowSystem.frontmostWindow = notes21.windowID
        engine.requestScan(after: engine.appActivationReceived(pid: notes21.pid))
        await engine.scanning?.value
        _ = await engine.read { _, _ in true }
        #expect(windowSystem.heldCallCount == 1)
        windowSystem.releaseCalls()
        engine.finish()
        await loop.value
        #expect(windowSystem.calls == [.focus(terminal11)])
    }

    @Test(.timeLimit(.minutes(1)))
    func `a foreground choice drops only the still waiting activation of koko`() async throws {
        let screen = Frame(x: 1512, y: 0, width: 1000, height: 800)
        let external = Display(id: OwnerDisplays.externalID, frame: screen, visibleFrame: screen, isMain: false)
        windowSystem.apps.append(notes())
        windowSystem.move(notes21) { $0.x = 1600 }
        let engine = await trustedEngine(displays: [laptop, external])
        let loop = Task { await engine.run() }
        defer { engine.finish() }
        _ = await engine.read { _, _ in true }
        windowSystem.holdsCalls = true
        await engine.process(.createWorkspace(name: "Empty", display: laptop.id))
        await yield { windowSystem.calls.contains(.activateKoko) }
        #expect(windowSystem.calls.contains(.activateKoko))
        await engine.process(.focusDisplay(laptop.id))
        windowSystem.frontmostWindow = notes21.windowID
        engine.requestScan(after: engine.appActivationReceived(pid: notes21.pid))
        await engine.scanning?.value
        _ = await engine.read { _, _ in true }
        windowSystem.releaseCalls()
        engine.finish()
        await loop.value
        #expect(windowSystem.calls.count { $0 == .activateKoko } == 1)
        #expect(!windowSystem.calls.contains(.focus(notes21)))
    }

    @Test(.timeLimit(.minutes(1)))
    func `a fresh foreground activation drops queued focus before its confirming observation finishes writing`()
        async throws
    {
        windowSystem.apps.append(notes())
        let engine = await trustedEngine()
        let loop = Task { await engine.run() }
        defer { engine.finish() }
        let keys = try #require(await engine.read { state, _ in state.windows.values })
        let terminal = try #require(keys.first { $0.binding == self.terminal11 }?.key)
        let notes = try #require(keys.first { $0.binding == self.notes21 }?.key)
        windowSystem.holdsCalls = true
        await engine.process(.putWindowInZone(terminal, zone: 1))
        await yield { windowSystem.heldCallCount == 1 }
        await engine.process(.focusWindow(terminal))

        let writes = file.writeCount
        file.holdsWrites = true
        windowSystem.frontmostWindow = notes21.windowID
        engine.requestScan(after: engine.appActivationReceived(pid: notes21.pid))
        await engine.scanning?.value
        await yield { file.writeCount > writes }
        #expect(file.writeCount > writes)
        #expect(engine.state.focusedWindow == notes)
        windowSystem.releaseCalls()
        await engine.waitForEffects()
        #expect(!windowSystem.calls.contains(.focus(terminal11)))
        #expect(!windowSystem.calls.contains(.focus(notes21)))
        #expect(windowSystem.frame(of: 11) == Frame(x: 0, y: 33, width: 756, height: 949))
        file.release()
        engine.finish()
        await loop.value
    }

    @Test(.timeLimit(.minutes(1)))
    func
        `switches 1, 2, 1, 2 back to back end on workspace 2's desk, only each window's latest pending move runs, and the last focus is workspace 2's`()
        async
    {
        let engine = await launchedEngine()
        await engine.process(.activated(pid: 501, focusedWindow: 11))
        windowSystem.apps.append(notes())
        windowSystem.holdsCalls = true
        await engine.process(.newWorkspace)
        await engine.process(.observed(await observation()))
        await engine.process(.activated(pid: 502, focusedWindow: 21))
        for workspace in [1, 2, 1, 2] {
            await engine.process(.switchTo(WorkspaceID(rawValue: workspace)))
        }

        await yield { windowSystem.heldCallCount == 2 }
        windowSystem.releaseCalls()
        await engine.waitForEffects()

        #expect(engine.state.desk.shown[laptop.id] == WorkspaceID(rawValue: 2))
        #expect(windowSystem.frame(of: 11) == Frame(x: 1511, y: 941, width: 800, height: 500))
        #expect(windowSystem.frame(of: 12) == Frame(x: 1511, y: 941, width: 800, height: 500))
        #expect(windowSystem.frame(of: 21) == notesFrame)
        // The first move of each app was under way; every later one replaced the
        // pending one, and Terminal 11's stale focus went with its newer park.
        #expect(
            calls(of: 501) == [
                .park(terminal11, parkPoint), .park(terminal11, parkPoint), .park(terminal12, parkPoint),
            ])
        #expect(calls(of: 502) == [.park(notes21, parkPoint), .restore(notes21, notesFrame), .focus(notes21)])
    }

    enum FreeGesture: CaseIterable, Sendable { case shiftMove, resize, crossing, overBar }

    @Test(.timeLimit(.minutes(1)), arguments: FreeGesture.allCases)
    func `an accepted free placement cancels an older waiting restore before its state write finishes`(
        gesture: FreeGesture
    ) async throws {
        let engine = await launchedEngine()
        var displays = [laptop]
        var destination = laptop.id
        if gesture == .crossing {
            let external = Display(
                id: OwnerDisplays.externalID, frame: Frame(x: 1512, y: 0, width: 1500, height: 950),
                visibleFrame: Frame(x: 1512, y: 30, width: 1500, height: 920), isMain: false)
            displays.append(external)
            destination = external.id
            await engine.process(.observed(await windowSystem.observe(displays: displays, time: scheduler.now)))
        }
        if gesture == .overBar {
            displays[0].barTopInset = 20
            displays[0].visibleFrame.y += 20
            displays[0].visibleFrame.height -= 20
            await engine.process(.observed(await windowSystem.observe(displays: displays, time: scheduler.now)))
        }
        await engine.waitForEffects()
        let key = try #require(engine.state.windows.values.first { $0.binding == terminal12 }?.key)
        windowSystem.holdsCalls = true
        await engine.process(.createWorkspace(name: "Waiting", display: laptop.id))
        await yield { calls(of: 501).contains { if case .park(terminal11, _) = $0 { true } else { false } } }
        #expect(calls(of: 501).contains { if case .park(terminal11, _) = $0 { true } else { false } })
        await engine.process(.switchTo(WorkspaceID(rawValue: 1), display: laptop.id))
        let queuedAt = windowSystem.calls.count
        let to = Frame(
            x: gesture == .crossing ? 1660 : 500, y: gesture == .overBar ? 30 : 150,
            width: gesture == .resize ? 700 : vimFrame.width, height: vimFrame.height)
        let expected = gesture == .overBar ? displays[0].keptBelowBar(to) : to
        scheduler.advance(by: .seconds(1))
        let precedingScan = await windowSystem.observe(displays: displays, time: scheduler.now)
        scheduler.advance(by: .seconds(1))
        await engine.process(
            .pointer(
                .down(
                    location: vimFrame.center,
                    window: WindowListEntry(windowID: 12, pid: 501, layer: 0, bounds: vimFrame))))
        await engine.process(.pointer(.dragged(location: to.center, frame: to)))
        if gesture != .resize { await engine.process(.pointer(.shiftChanged(isShiftDown: true))) }
        windowSystem.move(terminal12) { $0 = to }
        file.holdsWrites = true
        let writes = file.writeCount
        let drop = Task { await engine.process(.pointer(.up(location: to.center, frame: to))) }
        await yield { file.writeCount > writes }
        #expect(file.writeCount > writes)
        windowSystem.releaseCalls()
        await engine.waitForEffects()
        #expect(!windowSystem.calls[queuedAt...].contains(.restore(terminal12, vimFrame)))
        #expect(windowSystem.frame(of: 12) == to)
        #expect(windowSystem.frame(of: 11) == terminalFrame)
        file.release()
        await drop.value
        await engine.waitForEffects()
        await engine.process(.observed(precedingScan))
        #expect(engine.state.windows[key]?.visibility == .shown(frame: expected))
        scheduler.advance(by: .seconds(1))
        await engine.process(.observed(await windowSystem.observe(displays: displays, time: scheduler.now)))
        let owner = try #require(engine.state.shownWorkspace(on: destination))
        let member = try #require(owner.members.values.first { $0.window == key })
        #expect(
            owner.arrangements[engine.state.currentConfiguration]?.placements[member.id]
                == .free(frame: expected, display: destination))
        #expect(engine.state.windows[key]?.visibility == .shown(frame: expected))
        await engine.process(.createWorkspace(name: "Away", display: destination))
        await engine.process(.switchTo(owner.id, display: destination))
        await engine.waitForEffects()
        #expect(windowSystem.frame(of: 12) == expected)
    }

    @Test(.timeLimit(.minutes(1)))
    func `a click keeps the waiting move and a free drop leaves the already started move running`() async throws {
        let engine = await launchedEngine()
        let keys = engine.state.windows.keys.sorted { $0.rawValue < $1.rawValue }
        let first = try #require(keys.first)
        let second = try #require(keys.last)
        windowSystem.holdsCalls = true
        await engine.process(.putWindowInZone(first, zone: 1))
        await yield { windowSystem.heldCallCount > 0 }
        await engine.process(.putWindowInZone(second, zone: 2))
        for (binding, frame) in [(terminal12, vimFrame), (terminal11, terminalFrame)] {
            await engine.process(
                .pointer(
                    .down(
                        location: frame.center,
                        window:
                            WindowListEntry(windowID: binding.windowID, pid: binding.pid, layer: 0, bounds: frame))))
            var to = frame
            if binding == terminal11 {
                to.x += 80
                await engine.process(.pointer(.shiftChanged(isShiftDown: true)))
                await engine.process(.pointer(.dragged(location: to.center, frame: to)))
                windowSystem.move(binding) { $0 = to }
            }
            await engine.process(.pointer(.up(location: to.center, frame: to)))
        }
        windowSystem.releaseCalls()
        await engine.waitForEffects()
        #expect(windowSystem.frame(of: 11) == Frame(x: 0, y: 33, width: 756, height: 949))
        #expect(windowSystem.frame(of: 12) == Frame(x: 756, y: 33, width: 756, height: 949))
    }

    @Test(.timeLimit(.minutes(1)))
    func `a newer focus in one app drops the pending focus of another app`() async {
        let engine = await launchedEngine()
        await engine.process(.activated(pid: 501, focusedWindow: 11))
        windowSystem.apps.append(notes())
        await engine.process(.newWorkspace)
        await engine.process(.observed(await observation()))
        await engine.process(.activated(pid: 502, focusedWindow: 21))
        await engine.waitForEffects()
        windowSystem.holdsCalls = true
        await engine.process(.switchTo(WorkspaceID(rawValue: 1)))
        await yield { windowSystem.heldCallCount == 2 }
        // Minimised, Terminal 11 is left alone, so the next switch does not park it.
        guard case .answered(var windows) = windowSystem.apps[0].answer else {
            Issue.record("Terminal's fixture answer is not .answered")
            return
        }
        windows[0].isMinimized = true
        windowSystem.apps[0].answer = .answered(windows)
        await engine.process(.observed(await observation()))

        await engine.process(.switchTo(WorkspaceID(rawValue: 2)))
        windowSystem.releaseCalls()
        await engine.waitForEffects()

        #expect(!calls(of: 501).contains(.focus(terminal11)))
        #expect(calls(of: 502).last == .focus(notes21))
    }

    @Test(.timeLimit(.minutes(1)))
    func `koko's activation drops the pending focus of another app`() async throws {
        let notes22 = LiveBinding(pid: 502, processStart: 5_020, windowID: 22)
        var notesApp = notes()
        notesApp.answer = .answered([
            WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 21, frame: notesFrame),
            WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 22, frame: vimFrame),
        ])
        windowSystem.apps = [notesApp]
        let engine = await launchedEngine()
        await engine.process(.newWorkspace)
        await engine.process(.switchTo(WorkspaceID(rawValue: 1)))
        await engine.process(.activated(pid: 502, focusedWindow: 22))
        await engine.process(.activated(pid: 502, focusedWindow: 21))
        await engine.waitForEffects()
        windowSystem.holdsCalls = true
        // Notes 21's park is under way and the focus of Notes 22 waits behind it.
        await engine.process(.sendFrontWindow(toNumber: 2))
        await yield { windowSystem.heldCallCount == 1 }
        #expect(windowSystem.calls.last == .park(notes21, parkPoint))
        // Minimised, Notes 22 is left alone: sending Terminal 11 leaves no
        // shown member, and Terminal 11's park is on another lane.
        guard case .answered(var windows) = windowSystem.apps[0].answer else {
            Issue.record("Notes' fixture answer is not .answered")
            return
        }
        windows[1].isMinimized = true
        windowSystem.apps[0].answer = .answered(windows)
        windowSystem.apps.append(
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: 501, processStart: 5_010,
                activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 11, frame: terminalFrame)
                ])))
        await engine.process(.observed(await observation()))
        await engine.process(.activated(pid: 501, focusedWindow: 11))
        try #require(engine.state.focusedWindow != nil)
        await engine.process(.sendFrontWindow(toNumber: 2))

        windowSystem.releaseCalls()
        await engine.waitForEffects()

        #expect(!windowSystem.calls.contains(.focus(notes22)))
        #expect(windowSystem.calls.contains(.activateKoko))
    }

    @Test(.timeLimit(.minutes(1)))
    func `a newer focus drops koko's pending activation`() async {
        let engine = await launchedEngine()
        await engine.process(.newWorkspace)
        await engine.process(.switchTo(WorkspaceID(rawValue: 1)))
        await engine.process(.activated(pid: 501, focusedWindow: 11))
        await engine.waitForEffects()
        windowSystem.holdsCalls = true
        // Both Terminal windows sent to workspace 2: koko's activation is under way.
        await engine.process(.sendFrontWindow(toNumber: 2))
        await engine.process(.activated(pid: 501, focusedWindow: 12))
        await engine.process(.sendFrontWindow(toNumber: 2))
        await yield { windowSystem.heldCallCount == 2 }
        // Both back in workspace 2, then sent to workspace 1 the same way:
        // koko's second activation waits behind the first.
        await engine.process(.switchTo(WorkspaceID(rawValue: 2)))
        await engine.process(.activated(pid: 501, focusedWindow: 12))
        await engine.process(.sendFrontWindow(toNumber: 1))
        await engine.process(.activated(pid: 501, focusedWindow: 11))
        await engine.process(.sendFrontWindow(toNumber: 1))
        await engine.process(.switchTo(WorkspaceID(rawValue: 1)))

        windowSystem.releaseCalls()
        await engine.waitForEffects()

        #expect(windowSystem.calls.filter { $0 == .activateKoko }.count == 1)
        guard case .focus = windowSystem.calls.last else {
            Issue.record("the last call is not a focus: \(windowSystem.calls)")
            return
        }
    }

    // MARK: Hung apps

    @Test(.timeLimit(.minutes(1)))
    func `with one app hung, the effects for the other apps complete without waiting for it`() async {
        windowSystem.apps.append(notes())
        let engine = await trustedEngine()
        windowSystem.hungPIDs = [501]
        engine.send(.newWorkspace)
        engine.start()

        await yield { windowSystem.frame(of: 21) != notesFrame }

        #expect(windowSystem.frame(of: 21) == Frame(x: 1511, y: 941, width: 600, height: 400))
        #expect(windowSystem.frame(of: 11) == terminalFrame)
        #expect(calls(of: 501) == [.park(terminal11, parkPoint)])
    }

    // MARK: Escaped windows

    @Test
    func
        `after 3 re-parks of one window within a minute the next one is not dispatched but reported, until the minute has passed`()
        async
    {
        let engine = await launchedEngine()
        await engine.process(.newWorkspace)
        await engine.waitForEffects()
        func escape() async {
            windowSystem.move(terminal11) { $0 = terminalFrame }
            await engine.process(.observed(await observation()))
            await engine.waitForEffects()
        }
        func parks() -> Int {
            windowSystem.calls.count { $0 == .park(terminal11, parkPoint) }
        }

        for second in 1...3 {
            scheduler.advance(by: .seconds(second))
            await escape()
        }
        #expect(parks() == 4)

        #expect(cappedReparks.windows.isEmpty)

        scheduler.advance(by: .seconds(1))
        await escape()
        #expect(parks() == 4)
        #expect(windowSystem.frame(of: 11) == terminalFrame)
        let terminal11Key = engine.state.windows.values.first { $0.binding == terminal11 }?.key
        #expect(cappedReparks.windows == [terminal11Key])

        scheduler.advance(by: .seconds(55))
        await escape()
        #expect(parks() == 5)
        #expect(windowSystem.frame(of: 11) == Frame(x: 1511, y: 941, width: 800, height: 500))
        #expect(cappedReparks.windows.count == 1)
    }

    @Test
    func
        `the re-assert parks of display changes in a row are never capped, and the next settled observations cap re-parks again`()
        async
    {
        let engine = await launchedEngine()
        await engine.process(.newWorkspace)
        await engine.waitForEffects()
        let scaled = Display(
            id: laptop.id, frame: Frame(x: 0, y: 0, width: 1728, height: 1117),
            visibleFrame: Frame(x: 0, y: 33, width: 1728, height: 1084), isMain: true)
        func parks() -> Int {
            windowSystem.calls.count { if case .park(terminal11, _) = $0 { true } else { false } }
        }

        for (second, displays) in zip(1..., [[scaled], [laptop], [scaled], [laptop]]) {
            scheduler.advance(by: .seconds(second))
            await engine.process(.observed(await windowSystem.observe(displays: displays, time: scheduler.now)))
            await engine.waitForEffects()
        }
        #expect(parks() == 5)
        #expect(cappedReparks.windows.isEmpty)

        for _ in 1...4 {
            scheduler.advance(by: .seconds(1))
            windowSystem.move(terminal11) { $0 = terminalFrame }
            await engine.process(.observed(await observation()))
            await engine.waitForEffects()
        }
        #expect(parks() == 8)
        #expect(windowSystem.frame(of: 11) == terminalFrame)
        let terminal11Key = engine.state.windows.values.first { $0.binding == terminal11 }?.key
        #expect(cappedReparks.windows == [terminal11Key])
    }

    @Test func `a re-park seen by an observation taken before the window's park landed is not dispatched`() async {
        let engine = await launchedEngine()
        let beforeTheParks = await observation()
        await engine.process(.newWorkspace)
        await engine.waitForEffects()

        await engine.process(.observed(beforeTheParks))
        await engine.waitForEffects()

        #expect(windowSystem.calls == [.park(terminal11, parkPoint), .park(terminal12, parkPoint)])
    }

    @Test
    func `a window past the re-park cap is reported once while capped, and again once the cap has lifted`() async {
        let engine = await launchedEngine()
        await engine.process(.newWorkspace)
        await engine.waitForEffects()
        func escape(after seconds: Int) async {
            scheduler.advance(by: .seconds(seconds))
            windowSystem.move(terminal11) { $0 = terminalFrame }
            await engine.process(.observed(await observation()))
            await engine.waitForEffects()
        }
        let terminal11Key = engine.state.windows.values.first { $0.binding == terminal11 }?.key

        for _ in 1...3 { await escape(after: 1) }
        for _ in 1...3 { await escape(after: 1) }
        #expect(cappedReparks.windows == [terminal11Key])

        await escape(after: 60)
        for _ in 1...3 { await escape(after: 1) }
        #expect(cappedReparks.windows == [terminal11Key, terminal11Key])
    }

    @Test func `the re-park cap line reaches the day file once in category effects`() async {
        let logFile = EventLogFile(folder: logFolder)
        let engine = await launchedEngine(loggingTo: logFile)
        await engine.process(.newWorkspace)
        await engine.waitForEffects()
        for _ in 1...6 {
            scheduler.advance(by: .seconds(1))
            windowSystem.move(terminal11) { $0 = terminalFrame }
            await engine.process(.observed(await observation()))
            await engine.waitForEffects()
        }
        let key = engine.state.windows.values.first { $0.binding == terminal11 }?.key.rawValue ?? -1

        let capped = await records(in: logFile).filter { $0.text.contains("re-park cap") }
        #expect(capped.map(\.text) == ["window \(key) escaped again past the re-park cap; left alone"])
        #expect(capped.map(\.category) == [.effects])
        #expect(capped.map(\.level) == [.notice])
    }

    @Test func `a failed restore writes one effects error record with the failure prefix and its summary`() async {
        let logFile = EventLogFile(folder: logFolder)
        let engine = await launchedEngine(loggingTo: logFile)
        await engine.process(.newWorkspace)
        await engine.waitForEffects()
        windowSystem.failingCalls = [.restore(terminal11, terminalFrame)]
        await engine.process(.switchTo(WorkspaceID(rawValue: 1)))
        await engine.waitForEffects()
        let key = engine.state.windows.values.first { $0.binding == terminal11 }?.key.rawValue ?? -1

        let failures = await records(in: logFile).filter { $0.category == .effects }
        #expect(failures.map(\.level) == [.error])
        // pid 501 may be a real app on this Mac, so the bundle id is not pinned.
        let text = failures.first?.text ?? ""
        #expect(text.hasPrefix("effect not carried out: restore of window \(key) ("))
        #expect(text.contains("): AccessibilityError "))
        #expect(failures.first?.privatePart == String(describing: AccessibilityError.cannotComplete))
    }

    @Test func `a failed restore names where it failed in its effects record, with the app's error type and code`()
        async
    {
        let logFile = EventLogFile(folder: logFolder)
        let engine = await launchedEngine(loggingTo: logFile)
        await engine.process(.newWorkspace)
        await engine.waitForEffects()
        windowSystem.failingCalls = [.restore(terminal11, terminalFrame)]
        windowSystem.failure = AccessibilityFailure(point: .notListed(windowCount: 2), error: .failed(code: -25202))
        await engine.process(.switchTo(WorkspaceID(rawValue: 1)))
        await engine.waitForEffects()

        let failures = await records(in: logFile).filter { $0.category == .effects }
        #expect(failures.map(\.level) == [.error])
        #expect(failures.first?.text.hasSuffix(") not listed by pid, 2 windows: AccessibilityError -25202") == true)
        #expect(failures.first?.privatePart == String(describing: AccessibilityError.failed(code: -25202)))
    }

    /// The number, kind and effect count of a `processed` line; nil for any other line.
    private func processed(_ text: String) -> (index: Int, kind: String, effects: Int)? {
        let words = text.split(separator: " ")
        guard words.count >= 4, words[0].hasPrefix("#"), let index = Int(words[0].dropFirst()),
            words[words.count - 2] == "effects", let effects = Int(words[words.count - 1])
        else { return nil }
        return (index, String(words[1]), effects)
    }

    @Test func `each event with effects is followed by its effects line, and each activation names its window`()
        async
    {
        let logFile = EventLogFile(folder: logFolder)
        let engine = await launchedEngine(loggingTo: logFile)
        await engine.process(.newWorkspace)
        await engine.waitForEffects()
        // Terminal's window 11 escapes its park point, and the observation re-parks it.
        scheduler.advance(by: .seconds(1))
        windowSystem.move(terminal11) { $0 = terminalFrame }
        await engine.process(.observed(await observation()))
        await engine.waitForEffects()
        await engine.process(.activated(pid: 501, focusedWindow: 99))
        await engine.process(.activated(pid: 501, focusedWindow: nil))
        await engine.process(.activated(pid: 501, focusedWindow: terminal11.windowID))
        await engine.waitForEffects()
        let key11 = engine.state.windows.values.first { $0.binding == terminal11 }?.key.rawValue ?? -1

        let events = await records(in: logFile).filter { $0.category == .events }
        let texts = events.map(\.text)
        #expect(events.allSatisfy { $0.level == .notice })
        for (position, text) in texts.enumerated() {
            guard let line = processed(text) else { continue }
            let next = texts.indices.contains(position + 1) ? texts[position + 1] : ""
            #expect(next.hasPrefix("effects of \(line.index): ") == (line.effects > 0), "after \(text): \(next)")
        }
        #expect(
            texts.filter { $0.hasPrefix("effects of ") }.count
                == texts.compactMap(processed).filter { $0.effects > 0 }.count)

        // A quiet observation's line is kept once it had effects.
        let reparked = texts.firstIndex { processed($0)?.kind == "observed" && processed($0)?.effects == 1 }
        let observed = reparked.flatMap { processed(texts[$0]) }?.index ?? -1
        #expect(reparked.map { texts[$0 + 1] } == "effects of \(observed): park \(key11)")

        // Only the activation of the parked window 11 had effects, so only its
        // `processed` line is kept; the two before it are the two events before.
        let switched = texts.compactMap(processed).filter { $0.kind == "activated" }.map(\.index)
        #expect(switched.count == 1)
        let last = switched.first ?? -1
        let activations = events.filter { $0.text.hasPrefix("activation ") }
        #expect(
            activations.map(\.text) == [
                "activation \(last - 2) pid 501 window untracked cg 99",
                "activation \(last - 1) pid 501 window none",
                "activation \(last) pid 501 window \(key11)",
            ])
        // The app comes from any tracked window of the pid, not only the one named.
        #expect(activations.map(\.privatePart) == Array(repeating: "com.apple.Terminal", count: 3))
        // An activation's effects line comes between its `processed` line and its activation line.
        let around = texts.drop { processed($0)?.index != last }.prefix(3).map { $0 }
        #expect(around.count == 3)
        #expect(around.dropFirst().first?.hasPrefix("effects of \(last): ") == true, "\(around)")
        #expect(around.last == "activation \(last) pid 501 window \(key11)", "\(around)")
    }

    @Test func `a stopped dispatcher's drop is named after the effects line of a command, an observation and a quit`()
        async
    {
        let logFile = EventLogFile(folder: logFolder)
        let engine = await launchedEngine(loggingTo: logFile, trusted: false)
        await engine.process(.newWorkspace)
        // The parks never ran, so the observation sees Terminal's windows where they were and re-parks them.
        scheduler.advance(by: .seconds(1))
        await engine.process(.observed(await observation()))
        await engine.process(.quit(at: .distantPast))

        let events = await records(in: logFile).filter { $0.category == .events }
        let texts = events.map(\.text)
        let effectful = texts.compactMap(processed).filter { $0.effects > 0 }
        #expect(Set(effectful.map(\.kind)).isSuperset(of: ["newWorkspace", "observed", "quit"]), "\(texts)")
        for event in effectful {
            let effectsLine = texts.firstIndex { $0.hasPrefix("effects of \(event.index): ") }
            let droppedLine = texts.firstIndex(
                of: "effects of \(event.index) dropped: dispatcher stopped (\(event.effects))")
            #expect(effectsLine != nil && droppedLine != nil && effectsLine! < droppedLine!, "\(texts)")
            #expect(droppedLine.map { events[$0].level } == .notice)
        }
        // One line per event with effects; an event with none writes none.
        #expect(texts.filter { $0.contains(" dropped: dispatcher stopped ") }.count == effectful.count, "\(texts)")
        #expect(windowSystem.calls.isEmpty)
    }

    @Test func `a running dispatcher drops nothing, so no dropped-effects line is written`() async {
        let logFile = EventLogFile(folder: logFolder)
        let engine = await launchedEngine(loggingTo: logFile)
        await engine.process(.newWorkspace)
        await engine.waitForEffects()

        let texts = await records(in: logFile).map(\.text)
        #expect(texts.contains { processed($0)?.kind == "newWorkspace" && (processed($0)?.effects ?? 0) > 0 })
        #expect(!texts.contains { $0.contains(" dropped: dispatcher stopped ") }, "\(texts)")
    }

    // MARK: Broken invariants

    @Test
    func `a relaunch into a repeated workspace number writes the broken invariant once, at fault, naming the launch`()
        async throws
    {
        var persisted = await launchedEngine().state
        let number = try #require(persisted.workspaces.first?.number)
        persisted.workspaces.append(
            Workspace(
                id: WorkspaceID(rawValue: 99), number: number, name: "Workspace 99",
                arrangements: [persisted.currentConfiguration: Arrangement(zoneLayout: nil, placements: [:])]))
        let logFile = EventLogFile(folder: logFolder)
        let engine = await launchedEngine(loggingTo: logFile, persisted: persisted)
        #expect(engine.state.workspaces.compactMap(\.number) == [number, number])
        // Both still break the same invariant: neither writes a second line.
        await engine.process(.switchToPrevious)
        await engine.process(.observed(await observation()))
        await engine.waitForEffects()

        let events = await records(in: logFile).filter { $0.category == .events }
        let texts = events.map(\.text)
        // A switch's `processed` line is always kept, and the launch is the event before it.
        let launch = try #require(texts.compactMap(processed).first { $0.kind == "switchToPrevious" }).index - 1
        let broken = events.enumerated().filter { $0.element.text.hasPrefix("invariant broken ") }
        #expect(
            broken.map(\.element.text) == [
                "invariant broken numbersUniqueAndInRange at #\(launch) launched: numbers [\(number), \(number)] repeat"
            ], "\(texts)")
        #expect(broken.map(\.element.level) == [.fault])
        // After the launch's own lines and before the next event's.
        let position = try #require(broken.first?.offset)
        let launched = try #require(texts.firstIndex { processed($0)?.index == launch }, "\(texts)")
        #expect(launched < position, "\(texts)")
        #expect(texts[position...].contains { processed($0)?.kind == "switchToPrevious" }, "\(texts)")
    }

    // MARK: Launch

    @Test func `a relaunch after a quit writes its launch line at notice, after its processed line`() async throws {
        var persisted = await launchedEngine().state
        persisted.cleanShutdown = true
        let logFile = EventLogFile(folder: logFolder)
        _ = await launchedEngine(loggingTo: logFile, persisted: persisted)

        let events = await records(in: logFile).filter { $0.category == .events }
        let texts = events.map(\.text)
        let launched = try #require(texts.firstIndex { processed($0)?.kind == "launched" }, "\(texts)")
        let index = try #require(processed(texts[launched])).index
        let line = try #require(events.firstIndex { $0.text.hasPrefix("\(index) launch ") }, "\(texts)")
        #expect(
            texts[line]
                == "\(index) launch resumed boot same previous run quit displays 1 -> 1 windows rematched 2 places 0"
                + " forgotten 0")
        #expect(events[line].level == .notice)
        #expect(launched < line, "\(texts)")
    }

    @Test func `a relaunch in another boot after a crash turns each saved window into a waiting place`() async {
        var persisted = await launchedEngine().state
        persisted.bootSession = BootSessionID(rawValue: 99)
        persisted.cleanShutdown = false
        let logFile = EventLogFile(folder: logFolder)
        _ = await launchedEngine(loggingTo: logFile, persisted: persisted)

        let texts = await records(in: logFile).filter { $0.category == .events }.map(\.text)
        let lines = texts.compactMap { text in
            text.split(separator: " ", maxSplits: 1).last.map(String.init).flatMap {
                $0.hasPrefix("launch ") || $0.hasPrefix("window ") ? $0 : nil
            }
        }
        #expect(
            lines == [
                "launch resumed boot other previous run crashed displays 1 -> 1 windows rematched 0 places 2"
                    + " forgotten 0",
                "window 3 joined ws 1 member 3 display \(laptop.id.key) pid 501 cg 11",
                "window 4 joined ws 1 member 4 display \(laptop.id.key) pid 501 cg 12",
                "window 1 gone -> place 1 ws 1 waiting",
                "window 2 gone -> place 2 ws 1 waiting",
            ], "\(texts)")
    }

    // MARK: What the JSON files hold

    @Test func `a launch with no state.json writes that it is missing`() async {
        let logFile = EventLogFile(folder: logFolder)
        _ = await trustedEngine(loggingTo: logFile)

        let lines = await records(in: logFile).filter { $0.category == .runtimeState }
        #expect(lines.map(\.text) == ["state.json missing"])
        #expect(lines.map(\.level) == [.notice])
    }

    @Test func `a launch from state.json writes what it held`() async throws {
        var persisted = WorkspaceState()
        _ = persisted.handle(
            .launched(persisted: nil, observation: await observation(), bootSession: BootSessionID(rawValue: 1)))
        persisted.savedArrangements = ["casa": ["left": SavedArrangement(shown: [:], displays: [:], workspaces: [])]]
        file.contents = try RuntimeStateCodec.encode(persisted)
        let logFile = EventLogFile(folder: logFolder)
        _ = await trustedEngine(loggingTo: logFile)

        #expect(
            await records(in: logFile).filter { $0.category == .runtimeState }.map(\.text) == [
                "state.json loaded: schema \(RuntimeStateCodec.currentSchemaVersion), workspaces 1, windows 2,"
                    + " places 0, saved arrangements 1"
            ])
    }

    @Test func `a border width saved writes the field and its value, and a failed save writes none`() async {
        let logFile = EventLogFile(folder: logFolder)
        let engine = await trustedEngine(
            loggingTo: logFile,
            saveSettings: { settings, _ in
                if settings.focusBorderWidth == 7 { throw CocoaError(.fileWriteUnknown) }
            })
        engine.setFocusBorderWidth(6)
        await engine.settingsWriting?.value
        engine.setFocusBorderWidth(7)
        await engine.settingsWriting?.value

        let lines = await records(in: logFile).filter { $0.category == .settings }
        #expect(lines.map(\.text) == ["settings.json written: focusBorderWidth=6.0"])
        #expect(lines.map(\.level) == [.notice])
    }

    // MARK: What each event changed

    /// The lines of what the `index`th event changed (`EventChangeLines`).
    /// An observation's stacking lines share the number and are not changes of the state.
    private func changes(of index: Int, in events: [EventLogRecord]) -> [EventLogRecord] {
        events.filter {
            $0.text.hasPrefix("\(index) ") && !$0.text.contains(" stacking display ")
                && !$0.text.hasPrefix("\(index) switch ")
        }
    }

    @Test func `a reorder's change lines come once, after the re-handle that renumbered the rules`() async {
        let logFile = EventLogFile(folder: logFolder)
        let terminal = BundleID(rawValue: "com.apple.Terminal")
        let rules = [AppRule(app: terminal, workspace: 1)]
        let engine = await launchedEngine(loggingTo: logFile, settings: UserSettings(appRules: rules))
        // The core has not been handed the settings' rules, so only the re-handle
        // after the renumber gives it renumbered ones: a line written before the
        // re-handle would not hold the rules line.
        #expect(engine.state.appRules.isEmpty)
        await engine.process(.reorderWorkspace(.right))
        await engine.waitForEffects()

        let events = await records(in: logFile).filter { $0.category == .events }
        let reorder = events.firstIndex { processed($0.text)?.kind == "reorderWorkspace" }
        let index = reorder.flatMap { processed(events[$0].text) }?.index ?? -1
        let lines = changes(of: index, in: events)
        // A default name follows the number, so the workspace is renamed too.
        #expect(
            lines.map(\.text) == [
                "\(index) ws 1 number 1 -> 2", "\(index) app rules none -> 2", "\(index) workspace 1 renamed",
            ])
        #expect(lines.dropFirst().first?.privatePart == "none -> com.apple.Terminal:2")
        #expect(lines.last?.privatePart == "Workspace 1 -> Workspace 2")
        #expect(lines.allSatisfy { $0.level == .notice })
        // They follow the event's `processed` line.
        let first = events.firstIndex { $0.text.hasPrefix("\(index) ") }
        #expect(first != nil && reorder != nil && first! > reorder!)
        // The launch named no window as joining.
        #expect(!events.contains { $0.text.contains(" joined ") })
    }

    @Test func `a mouse-down that moves the focused display writes the focus line, and one that does not writes none`()
        async
    {
        let logFile = EventLogFile(folder: logFolder)
        let engine = await launchedEngine(loggingTo: logFile)
        #expect(engine.state.focusedDisplay == nil)
        let down = Event.pointer(.down(location: CGPoint(x: 700, y: 500), window: nil))
        await engine.process(down)
        await engine.process(down)
        await engine.process(.pointer(.dragged(location: CGPoint(x: 710, y: 500), frame: terminalFrame)))

        let texts = await records(in: logFile).filter { $0.category == .events }.map(\.text)
        let focus = texts.filter { $0.contains(" focus display ") }
        #expect(focus.count == 1, "\(focus)")
        let words = focus.first?.split(separator: " ") ?? []
        #expect(words.first.flatMap { Int($0) } != nil)
        #expect(words.dropFirst().joined(separator: " ") == "focus display none -> \(laptop.id.key) by pointer")
    }

    @Test func `a window first seen small and normal after its settling time writes unmanaged settled once`() async {
        let logFile = EventLogFile(folder: logFolder)
        let engine = await launchedEngine(loggingTo: logFile)
        var notes = notes()
        notes.answer = .answered([
            WindowCandidate(
                role: "AXWindow", subrole: "AXStandardWindow", windowID: 21,
                frame: Frame(x: 100, y: 100, width: 60, height: 40))
        ])
        windowSystem.apps.append(notes)
        await engine.process(.observed(await observation()))
        scheduler.advance(by: .seconds(2))
        await engine.process(.observed(await observation()))
        scheduler.advance(by: .seconds(3))
        windowSystem.move(notes21) { $0 = notesFrame }
        await engine.process(.observed(await observation()))
        scheduler.advance(by: .seconds(1))
        await engine.process(.observed(await observation()))
        await engine.waitForEffects()
        #expect(!engine.state.windows.values.contains { $0.binding == notes21 })

        let unmanaged = await records(in: logFile).filter { $0.text.contains(" unmanaged: ") }
        #expect(unmanaged.count == 1, "\(unmanaged.map(\.text))")
        let words = unmanaged.first?.text.split(separator: " ") ?? []
        #expect(words.first.flatMap { Int($0) } != nil)
        #expect(words.dropFirst().joined(separator: " ") == "window pid 502 cg 21 unmanaged: settled")
        #expect(unmanaged.map(\.privatePart) == ["com.apple.Notes"])
        #expect(unmanaged.map(\.category) == [.events])
        #expect(unmanaged.map(\.level) == [.notice])
    }

    @Test func `the core's gate names a held and an ignored stretch of observations, each once`() async {
        let logFile = EventLogFile(folder: logFolder)
        let engine = await launchedEngine(loggingTo: logFile)
        var down = await observation()
        down.isLeftMouseDown = true
        var locked = await observation()
        locked.isSessionLocked = true
        for observation in [down, down, await observation(), locked, locked, await observation()] {
            await engine.process(.observed(observation))
        }
        await engine.waitForEffects()

        let lines = await records(in: logFile).filter { $0.category == .events && $0.text.contains(" observation ") }
        #expect(
            lines.map { $0.text.split(separator: " ").dropFirst().joined(separator: " ") } == [
                "observation deferred: mouse down", "observation no longer deferred", "observation ignored: locked",
                "observation handled again",
            ])
        #expect(lines.allSatisfy { $0.level == .notice })
    }

    /// A display right of the laptop.
    private let rightDisplay = Display(
        id: DisplayID(uuid: "9A1C55E0-4B1F-4C3D-8E2A-7D6B5C4A3B21", index: 0),
        frame: Frame(x: 1512, y: 0, width: 2560, height: 1440),
        visibleFrame: Frame(x: 1512, y: 0, width: 2560, height: 1415), isMain: false)
    /// A display left of the laptop.
    private let leftDisplay = Display(
        id: DisplayID(uuid: "5E7B2D41-0C3A-4F68-9D1E-3A2B4C5D6E7F", index: 0),
        frame: Frame(x: -1920, y: 0, width: 1920, height: 1080),
        visibleFrame: Frame(x: -1920, y: 0, width: 1920, height: 1080), isMain: false)

    @Test func `the same display at another resolution writes displays changed and a display change line`() async {
        let logFile = EventLogFile(folder: logFolder)
        let engine = await launchedEngine(loggingTo: logFile)
        let configuration = engine.state.currentConfiguration.rawValue
        let scaled = Display(
            id: laptop.id, frame: Frame(x: 0, y: 0, width: 1728, height: 1117),
            visibleFrame: Frame(x: 0, y: 33, width: 1728, height: 1084), isMain: true)
        scheduler.advance(by: .seconds(1))
        await engine.process(.observed(await windowSystem.observe(displays: [scaled], time: scheduler.now)))
        await engine.waitForEffects()

        let events = await records(in: logFile).filter { $0.category == .events }
        let index = events.compactMap { processed($0.text) }.last { $0.kind == "observed" }?.index ?? -1
        #expect(events.contains { $0.text.hasPrefix("#\(index) observed ") && $0.text.contains(" displays changed ") })
        #expect(
            events.filter { $0.text.contains(" display change: ") }.map(\.text) == [
                "\(index) display change: displays 1 -> 1 configuration \(configuration) -> \(configuration)"
                    + " arrangement reused ws 1 seeded ws none"
            ])
    }

    @Test func `three displays listed in another order write no display change line and a processed line kept nowhere`()
        async
    {
        let logFile = EventLogFile(folder: logFolder)
        let engine = await trustedEngine(displays: [laptop, rightDisplay, leftDisplay], loggingTo: logFile)
        await engine.process(
            .launched(
                persisted: nil,
                observation: await windowSystem.observe(
                    displays: [laptop, rightDisplay, leftDisplay], time: scheduler.now),
                bootSession: BootSessionID(rawValue: 1)))
        // Two focus events bracket the observation: their `processed` lines are kept and give the numbers.
        await engine.process(.focusDisplay(laptop.id))
        await engine.process(
            .observed(await windowSystem.observe(displays: [laptop, leftDisplay, rightDisplay], time: scheduler.now)))
        await engine.process(.focusDisplay(laptop.id))
        await engine.waitForEffects()

        #expect(engine.state.displays.map(\.id) == [laptop.id, leftDisplay.id, rightDisplay.id])
        let events = await records(in: logFile).filter { $0.category == .events }
        let marks = events.compactMap { processed($0.text) }.filter { $0.kind == "focusDisplay" }.map(\.index)
        #expect(marks.count == 2)
        #expect((marks.last ?? 0) - (marks.first ?? 0) == 2)
        #expect(!events.contains { $0.text.hasPrefix("#\((marks.first ?? 0) + 1) ") })
        #expect(!events.contains { $0.text.contains(" display change: ") })
    }

    @Test func `a locked observation of another display set says displays changed and writes no display change line`()
        async
    {
        let logFile = EventLogFile(folder: logFolder)
        let engine = await launchedEngine(loggingTo: logFile)
        var locked: Observation = await windowSystem.observe(displays: [laptop, rightDisplay], time: scheduler.now)
        locked.isSessionLocked = true
        await engine.process(.observed(locked))
        await engine.waitForEffects()

        let events = await records(in: logFile).filter { $0.category == .events }
        let observed = events.filter { processed($0.text)?.kind == "observed" }.map(\.text)
        #expect(observed.count == 1 && observed.allSatisfy { $0.contains(" displays changed ") }, "\(observed)")
        #expect(!events.contains { $0.text.contains(" display change: ") })
    }

    @Test func `events that change none of the rows write no change line`() async {
        let logFile = EventLogFile(folder: logFolder)
        let engine = await launchedEngine(loggingTo: logFile)
        // Two focus events bracket the quiet ones: their `processed` lines are kept and give the numbers.
        await engine.process(.focusDisplay(laptop.id))
        await engine.process(.observed(await observation()))
        await engine.process(.pointer(.down(location: CGPoint(x: 700, y: 500), window: nil)))
        await engine.process(.switchToPrevious)
        await engine.process(.focusDisplay(laptop.id))
        await engine.waitForEffects()

        let events = await records(in: logFile).filter { $0.category == .events }
        let marks = events.compactMap { processed($0.text) }.filter { $0.kind == "focusDisplay" }.map(\.index)
        #expect(marks.count == 2)
        let first = marks.first ?? 0
        let last = marks.last ?? 0
        #expect(
            changes(of: first, in: events).map(\.text) == [
                "\(first) focus display none -> \(laptop.id.key) by focusDisplay"
            ])
        #expect(last - first == 4)
        for index in (first + 1)...max(first + 1, last) {
            #expect(changes(of: index, in: events).isEmpty, "\(index)")
        }
    }

    @Test func `a drag writes one armed line and one drop line, and a click on a window writes neither`() async {
        let logFile = EventLogFile(folder: logFolder)
        let engine = await launchedEngine(loggingTo: logFile)
        let titleBar = CGPoint(x: 400, y: 70)
        await engine.process(
            .pointer(
                .down(
                    location: titleBar,
                    window: WindowListEntry(windowID: 11, pid: 501, layer: 0, bounds: terminalFrame))))
        await engine.process(.pointer(.up(location: titleBar, frame: terminalFrame)))
        await dropTerminal11OnTheRightHalf(engine)
        await engine.waitForEffects()

        let key = engine.state.windows.values.first { $0.binding == terminal11 }?.key
        let placement = engine.state.workspaces.lazy.compactMap { workspace in
            workspace.members.values.first { $0.window == key }.flatMap {
                workspace.arrangements[engine.state.currentConfiguration]?.placements[$0.id]
            }
        }.first
        guard let key, case .zone(let zone, let display)? = placement else {
            Issue.record("window 11 is not in a zone: \(String(describing: placement))")
            return
        }
        let events = await records(in: logFile).filter { $0.category == .events }
        let drags = events.filter { $0.text.contains(" drag window ") || $0.text.contains(" drop window ") }
        let indexes = drags.compactMap { $0.text.split(separator: " ").first.flatMap { Int($0) } }
        #expect(
            drags.map { $0.text.split(separator: " ").dropFirst().joined(separator: " ") } == [
                "drag window \(key.rawValue) armed -> moving",
                "drop window \(key.rawValue) move shift n highlight \(zone.rawValue) zones 2"
                    + " -> snapped zone \(zone.rawValue) display \(display.key)",
            ])
        #expect(drags.map(\.level) == [.notice, .notice])
        // The drop line carries the mouse-up's number, the one after the drag's.
        let up = events.compactMap { processed($0.text) }.last { $0.kind == "pointer" }?.index
        #expect(indexes.count == 2 && indexes.last == up && indexes.first.map { $0 + 1 } == up)
    }

    @Test func `a drag that becomes a move only on its mouse-up writes the armed line and the drop line`() async {
        let logFile = EventLogFile(folder: logFolder)
        let engine = await launchedEngine(loggingTo: logFile)
        let cursor = CGPoint(x: 1_000, y: 300)
        await engine.process(
            .pointer(
                .down(
                    location: CGPoint(x: 400, y: 70),
                    window: WindowListEntry(windowID: 11, pid: 501, layer: 0, bounds: terminalFrame))))
        await engine.process(.pointer(.up(location: cursor, frame: Frame(x: 640, y: 290, width: 800, height: 500))))
        await engine.waitForEffects()

        let key = engine.state.windows.values.first { $0.binding == terminal11 }?.key
        let events = await records(in: logFile).filter { $0.category == .events }
        let drags = events.filter { $0.text.contains(" drag window ") || $0.text.contains(" drop window ") }
        guard let key else {
            Issue.record("window 11 is not tracked")
            return
        }
        #expect(
            drags.map { $0.text.split(separator: " ").dropFirst().joined(separator: " ") }.first
                == "drag window \(key.rawValue) armed -> moving")
        #expect(drags.count == 2)
        #expect(drags.last?.text.contains("drop window \(key.rawValue) move shift n highlight ") == true)
        #expect(drags.last?.text.contains(" zones 2 -> snapped zone") == true)
    }

    // MARK: Stacking

    /// The `stacking` records of `logFile`: each text without its number,
    /// each number and each level.
    private func stackingLines(in logFile: EventLogFile) async -> (
        texts: [String], indexes: [Int], levels: [EventLogRecord.Level]
    ) {
        let stacking = await records(in: logFile).filter {
            $0.category == .events && $0.text.contains(" stacking display ")
        }
        return (
            stacking.map { $0.text.split(separator: " ").dropFirst().joined(separator: " ") },
            stacking.compactMap { $0.text.split(separator: " ").first.flatMap { Int($0) } },
            stacking.map(\.level)
        )
    }

    // MARK: Switch and did-nothing lines

    /// For each `processed` line of a kind in `kinds`, the lines numbered
    /// with its event that start with `prefix` after the number, with their
    /// positions and the position of that `processed` line and the next one.
    private func numbered(
        _ prefix: String, after kinds: Set<String>, in events: [EventLogRecord]
    ) -> [(index: Int, lines: [EventLogRecord], isBetween: Bool)] {
        let texts = events.map(\.text)
        let marks = texts.enumerated().compactMap { position, text in processed(text).map { (position, $0) } }
        return marks.enumerated().compactMap { order, mark in
            guard kinds.contains(mark.1.kind) else { return nil }
            let next = order + 1 < marks.count ? marks[order + 1].0 : texts.count
            let positions = texts.indices.filter { texts[$0].hasPrefix("\(mark.1.index) \(prefix)") }
            return (
                mark.1.index, positions.map { events[$0] },
                positions.allSatisfy { $0 > mark.0 && $0 < next }
            )
        }
    }

    @Test func `each switch writes one switch line at notice, after its processed line`() async throws {
        let logFile = EventLogFile(folder: logFolder)
        let engine = await launchedEngine(loggingTo: logFile)
        let first = try #require(engine.state.desk.shown[laptop.id])
        await engine.process(.switchToPrevious)
        await engine.process(.createWorkspace(name: nil, display: nil))
        await engine.process(.switchToPrevious)
        await engine.process(.switchTo(first))
        await engine.process(.switchToNumber(9, display: nil))
        await engine.waitForEffects()

        let events = await records(in: logFile).filter { $0.category == .events }
        let switches = numbered(
            "switch ", after: ["switchToPrevious", "switchTo", "switchToNumber", "createWorkspace"], in: events)
        let key = laptop.id.key
        try #require(switches.count == 5, "\(events.map(\.text))")
        #expect(
            switches.map { $0.lines.map(\.text) } == [
                ["\(switches[0].index) switch refused: no previous"], [],
                ["\(switches[2].index) switch ws \(first.rawValue) number 1 switched on \(key)"],
                ["\(switches[3].index) switch ws \(first.rawValue) number 1 already shown on \(key): re-assert"],
                ["\(switches[4].index) switch refused: no workspace"],
            ], "\(events.map(\.text))")
        #expect(switches.allSatisfy { $0.isBetween }, "\(events.map(\.text))")
        #expect(switches.flatMap(\.lines).allSatisfy { $0.level == .notice })
    }

    @Test
    func `a switch or a focus naming a gone display writes no marker, and the switch says display gone`()
        async throws
    {
        let logFile = EventLogFile(folder: logFolder)
        let engine = await launchedEngine(loggingTo: logFile)
        let first = try #require(engine.state.desk.shown[laptop.id])
        let gone = DisplayID(uuid: "GONE", index: 0)
        await engine.process(.switchToNumber(1, display: gone))
        await engine.process(.focusDisplay(gone))
        await engine.waitForEffects()

        let events = await records(in: logFile).filter { $0.category == .events }
        let texts = events.map(\.text)
        // The launch leaves events queued, so the count after `queued` is read as `_`.
        let unqueued = texts.map { text in
            var words = text.split(separator: " ").map(String.init)
            if let at = words.firstIndex(of: "queued"), at + 1 < words.count { words[at + 1] = "_" }
            return words.joined(separator: " ")
        }
        let switches = numbered("switch ", after: ["switchToNumber"], in: events)
        let focuses = texts.compactMap { processed($0) }.filter { $0.kind == "focusDisplay" }.map(\.index)
        try #require(switches.count == 1 && focuses.count == 1, "\(texts)")
        let shown = "[\(laptop.id.key):\(first.rawValue)]"
        let index = switches[0].index
        #expect(
            unqueued.contains(
                "#\(index) switchToNumber 1 display GONE#0 queued _ shown \(shown) -> \(shown) effects 0"),
            "\(texts)")
        #expect(switches[0].lines.map(\.text) == ["\(index) switch refused: display gone"], "\(texts)")
        #expect(switches[0].isBetween, "\(texts)")
        #expect(unqueued.contains("#\(focuses[0]) focusDisplay GONE#0 queued _ effects 0"), "\(texts)")
    }

    @Test func `a send that did nothing says why, and one with effects writes no line`() async throws {
        let logFile = EventLogFile(folder: logFolder)
        let engine = await launchedEngine(loggingTo: logFile)
        await engine.process(.createWorkspace(name: nil, display: nil))
        await engine.process(.switchToPrevious)
        await engine.process(.sendFrontWindow(toNumber: 1))
        await engine.process(.sendFrontWindow(toNumber: 2))
        await engine.waitForEffects()

        let events = await records(in: logFile).filter { $0.category == .events }
        let sends = numbered("send ", after: ["sendFrontWindow"], in: events)
        try #require(sends.count == 2, "\(events.map(\.text))")
        #expect(
            sends.map { $0.lines.map(\.text) } == [["\(sends[0].index) send did nothing: same workspace"], []],
            "\(events.map(\.text))")
        #expect(sends.allSatisfy { $0.isBetween })
        #expect(sends.flatMap(\.lines).allSatisfy { $0.level == .notice })
    }

    @Test func `a zone hotkey that did nothing says why, and one with effects writes no line`() async throws {
        let logFile = EventLogFile(folder: logFolder)
        let engine = await launchedEngine(loggingTo: logFile)
        await engine.process(.activated(pid: 501, focusedWindow: 11))
        await engine.process(.putFrontWindowInZone(1))
        await engine.process(.showAll)
        await engine.process(.putFrontWindowInZone(1))
        await engine.waitForEffects()

        let events = await records(in: logFile).filter { $0.category == .events }
        let zones = numbered("zone ", after: ["putFrontWindowInZone"], in: events)
        try #require(zones.count == 2, "\(events.map(\.text))")
        #expect(
            zones.map { $0.lines.map(\.text) } == [[], ["\(zones[1].index) zone did nothing: showing all"]],
            "\(events.map(\.text))")
        #expect(zones.allSatisfy { $0.isBetween })
        #expect(zones.flatMap(\.lines).allSatisfy { $0.level == .notice })
    }

    @Test func `a focus change that reorders the display writes one stacking line, and a quiet desk reads nothing`()
        async
    {
        let logFile = EventLogFile(folder: logFolder)
        let kokoPID: Int32 = 900
        let engine = await launchedEngine(loggingTo: logFile, pid: kokoPID)
        let terminal = engine.state.windows.values.first { $0.binding == terminal11 }?.key.rawValue
        let vim = engine.state.windows.values.first { $0.binding == terminal12 }?.key.rawValue
        windowSystem.frontmostWindow = 11
        await engine.process(.observed(await observation()))
        await engine.process(.observed(await observation()))
        let readsWhileQuiet = windowSystem.onScreenWindowListReadCount
        // Window 12 comes to the front, the focus border just below it, the Dock left out.
        windowSystem.frontmostWindow = 12
        windowSystem.onScreenWindowListOverride = [
            WindowListEntry(windowID: 12, pid: 501, layer: 0, bounds: vimFrame),
            WindowListEntry(
                windowID: 90, pid: kokoPID, layer: 0, bounds: Frame(x: 596, y: 196, width: 808, height: 508)),
            WindowListEntry(windowID: 11, pid: 501, layer: 0, bounds: terminalFrame),
            WindowListEntry(windowID: 1, pid: 600, layer: 20, bounds: Frame(x: 300, y: 920, width: 900, height: 60)),
        ]
        await engine.process(.observed(await observation()))
        await engine.process(.observed(await observation()))
        await engine.waitForEffects()

        guard let terminal, let vim else {
            Issue.record("windows 11 and 12 are not tracked")
            return
        }
        let lines = await stackingLines(in: logFile)
        let display = "stacking display \(laptop.id.key):"
        #expect(lines.texts == ["\(display) \(terminal) \(vim)", "\(display) \(vim) koko(layer 0) \(terminal)"])
        #expect(lines.levels == [.notice, .notice])
        // Each carries its observation's number: the first and the third, two events apart.
        #expect(lines.indexes.count == 2 && lines.indexes.first.map { $0 + 2 } == lines.indexes.last)
        #expect(readsWhileQuiet == 1)
        #expect(windowSystem.onScreenWindowListReadCount == 2)
    }

    @Test func `an event with effects makes the next observation read the list, and the same order writes no line`()
        async
    {
        let logFile = EventLogFile(folder: logFolder)
        let engine = await launchedEngine(loggingTo: logFile)
        windowSystem.frontmostWindow = 11
        await engine.process(.observed(await observation()))
        await dropTerminal11OnTheRightHalf(engine)
        await engine.waitForEffects()
        await engine.process(.observed(await observation()))
        await engine.waitForEffects()

        let lines = await stackingLines(in: logFile)
        #expect(windowSystem.onScreenWindowListReadCount == 2)
        #expect(lines.texts.count == 1)
    }

    // MARK: Moves under way

    /// The right half of the laptop's visible frame, a Halves zone.
    private let rightHalf = Frame(x: 756, y: 33, width: 756, height: 949)

    /// Drags Terminal's window 11 by its title bar onto the right half and
    /// drops it there, which restores it to the zone's frame.
    private func dropTerminal11OnTheRightHalf(_ engine: Engine) async {
        let titleBar = CGPoint(x: 400, y: 70)
        let cursor = CGPoint(x: 1_000, y: 300)
        let dropped = Frame(x: 640, y: 290, width: 800, height: 500)
        await engine.process(
            .pointer(
                .down(
                    location: titleBar,
                    window: WindowListEntry(windowID: 11, pid: 501, layer: 0, bounds: terminalFrame))))
        await engine.process(.pointer(.dragged(location: cursor, frame: dropped)))
        await engine.process(.pointer(.up(location: cursor, frame: dropped)))
    }

    private func recordedFrame(of binding: LiveBinding, in engine: Engine) -> Frame? {
        guard case .shown(let frame) = engine.state.windows.values.first(where: { $0.binding == binding })?.visibility
        else { return nil }
        return frame
    }

    @Test(.timeLimit(.minutes(1)))
    func `a scan that reads a window while its restore is under way keeps the restore's frame`() async {
        let engine = await launchedEngine()
        windowSystem.holdsCalls = true
        await dropTerminal11OnTheRightHalf(engine)
        await yield { windowSystem.heldCallCount == 1 }
        #expect(windowSystem.calls == [.restore(terminal11, rightHalf)])

        await engine.process(.observed(await observation()))

        #expect(recordedFrame(of: terminal11, in: engine) == rightHalf)
        windowSystem.releaseCalls()
        await engine.waitForEffects()
    }

    @Test(.timeLimit(.minutes(1)))
    func
        `a scan that reads a window while its restore waits behind another in its app's lane keeps the restore's frame`()
        async
    {
        let leftHalf = Frame(x: 0, y: 33, width: 756, height: 949)
        let engine = await launchedEngine()
        windowSystem.holdsCalls = true
        await dropTerminal11OnTheRightHalf(engine)
        await yield { windowSystem.heldCallCount == 1 }
        let cursor = CGPoint(x: 300, y: 400)
        let dropped = Frame(x: 100, y: 390, width: 800, height: 500)
        await engine.process(
            .pointer(
                .down(
                    location: CGPoint(x: 900, y: 210),
                    window: WindowListEntry(windowID: 12, pid: 501, layer: 0, bounds: vimFrame))))
        await engine.process(.pointer(.dragged(location: cursor, frame: dropped)))
        await engine.process(.pointer(.up(location: cursor, frame: dropped)))
        // Terminal 12's restore is pending behind Terminal 11's held one.
        #expect(windowSystem.calls == [.restore(terminal11, rightHalf)])

        await engine.process(.observed(await observation()))

        #expect(recordedFrame(of: terminal12, in: engine) == leftHalf)
        windowSystem.releaseCalls()
        await engine.waitForEffects()
        #expect(windowSystem.calls == [.restore(terminal11, rightHalf), .restore(terminal12, leftHalf)])
    }

    @Test func `an observation taken before a window's restore landed keeps the restore's frame`() async {
        let engine = await launchedEngine()
        let beforeTheRestore = await observation()
        await dropTerminal11OnTheRightHalf(engine)
        await engine.waitForEffects()
        #expect(windowSystem.calls == [.restore(terminal11, rightHalf)])

        // The scheduler's time stands still, so the restore landed no
        // earlier than the observation was taken.
        await engine.process(.observed(beforeTheRestore))

        #expect(recordedFrame(of: terminal11, in: engine) == rightHalf)
    }

    // MARK: Windows left at their park point

    @Test func `a window whose restore failed is reported at the next scan, once`() async {
        let engine = await launchedEngine()
        await engine.process(.newWorkspace)
        await engine.waitForEffects()
        windowSystem.failingCalls = [.restore(terminal11, terminalFrame)]
        await engine.process(.switchTo(WorkspaceID(rawValue: 1)))
        await engine.waitForEffects()
        #expect(windowSystem.frame(of: 11) == Frame(x: 1511, y: 941, width: 800, height: 500))
        // The scheduler's clock stands still unless advanced, and a scan
        // taken when the restore landed counts as one taken while it moved.
        scheduler.advance(by: .seconds(1))

        await engine.process(.observed(await observation()))

        let terminal11Key = engine.state.windows.values.first { $0.binding == terminal11 }?.key
        #expect(leftAtParkPoint.windows == [terminal11Key])
    }

    @Test
    func `a window left at its park point is reported once, and again only after a scan that did not see it there`()
        async throws
    {
        let engine = await launchedEngine()
        await engine.process(.newWorkspace)
        await engine.waitForEffects()
        let second = try #require(engine.state.desk.shown[laptop.id])
        windowSystem.failingCalls = [.restore(terminal11, terminalFrame)]
        await engine.process(.switchTo(WorkspaceID(rawValue: 1)))
        await engine.waitForEffects()
        let parked = Frame(x: 1511, y: 941, width: 800, height: 500)
        #expect(windowSystem.frame(of: 11) == parked)
        func scan() async {
            scheduler.advance(by: .seconds(1))
            await engine.process(.observed(await observation()))
            await engine.waitForEffects()
        }
        let terminal11Key = engine.state.windows.values.first { $0.binding == terminal11 }?.key

        for _ in 1...3 { await scan() }
        #expect(leftAtParkPoint.windows == [terminal11Key])

        // Parked again by the switch away, the window is not shown, so no
        // scan sees it left behind; the switch back fails again.
        await engine.process(.switchTo(second))
        await engine.waitForEffects()
        await scan()
        await engine.process(.switchTo(WorkspaceID(rawValue: 1)))
        await engine.waitForEffects()
        await scan()
        await scan()
        #expect(leftAtParkPoint.windows == [terminal11Key, terminal11Key])
    }

    @Test func `a scan in which the window's app does not answer does not report the window again`() async {
        let engine = await launchedEngine()
        await engine.process(.newWorkspace)
        await engine.waitForEffects()
        windowSystem.failingCalls = [.restore(terminal11, terminalFrame)]
        await engine.process(.switchTo(WorkspaceID(rawValue: 1)))
        await engine.waitForEffects()
        func scan(answering: Bool) async {
            scheduler.advance(by: .seconds(1))
            var observed = await observation()
            if !answering {
                observed.apps = observed.apps.map {
                    var app = $0
                    if app.pid == terminal11.pid { app.answer = .notAnswering }
                    return app
                }
            }
            await engine.process(.observed(observed))
            await engine.waitForEffects()
        }
        let terminal11Key = engine.state.windows.values.first { $0.binding == terminal11 }?.key

        await scan(answering: true)
        await scan(answering: false)
        await scan(answering: true)

        #expect(leftAtParkPoint.windows == [terminal11Key])
    }

    @Test func `the park-point line reaches the day file once in category observing`() async {
        let logFile = EventLogFile(folder: logFolder)
        let engine = await launchedEngine(loggingTo: logFile)
        await engine.process(.newWorkspace)
        await engine.waitForEffects()
        windowSystem.failingCalls = [.restore(terminal11, terminalFrame)]
        await engine.process(.switchTo(WorkspaceID(rawValue: 1)))
        await engine.waitForEffects()
        for _ in 1...3 {
            scheduler.advance(by: .seconds(1))
            await engine.process(.observed(await observation()))
            await engine.waitForEffects()
        }
        let key = engine.state.windows.values.first { $0.binding == terminal11 }?.key.rawValue ?? -1

        let observing = await records(in: logFile).filter { $0.category == .observing }
        #expect(observing.map(\.text) == ["window \(key) is shown in the state but seen at its park point"])
        #expect(observing.map(\.level) == [.notice])
    }

    @Test(.timeLimit(.minutes(1)))
    func `a window whose park landed after the switch back, and whose restore failed, is reported at the next scan`()
        async
    {
        let engine = await launchedEngine()
        windowSystem.holdsCalls = true
        await engine.process(.newWorkspace)
        await yield { windowSystem.heldCallCount == 1 }
        windowSystem.failingCalls = [.restore(terminal11, terminalFrame)]
        await engine.process(.switchTo(WorkspaceID(rawValue: 1)))
        windowSystem.releaseCalls()
        await engine.waitForEffects()
        #expect(windowSystem.frame(of: 11) == Frame(x: 1511, y: 941, width: 800, height: 500))
        scheduler.advance(by: .seconds(1))

        await engine.process(.observed(await observation()))

        let terminal11Key = engine.state.windows.values.first { $0.binding == terminal11 }?.key
        #expect(leftAtParkPoint.windows == [terminal11Key])
    }

    @Test func `a window whose restore failed is reported where macOS parked it, above the requested park point`()
        async
    {
        windowSystem.parkLandsAbove = 40
        let engine = await launchedEngine()
        await engine.process(.newWorkspace)
        await engine.waitForEffects()
        #expect(windowSystem.frame(of: 11) == Frame(x: 1511, y: 941, width: 800, height: 500))
        scheduler.advance(by: .seconds(1))
        await engine.process(.observed(await observation()))
        windowSystem.failingCalls = [.restore(terminal11, terminalFrame)]
        await engine.process(.switchTo(WorkspaceID(rawValue: 1)))
        await engine.waitForEffects()
        #expect(windowSystem.frame(of: 11) == Frame(x: 1511, y: 941, width: 800, height: 500))
        scheduler.advance(by: .seconds(1))

        await engine.process(.observed(await observation()))

        let terminal11Key = engine.state.windows.values.first { $0.binding == terminal11 }?.key
        #expect(leftAtParkPoint.windows == [terminal11Key])
    }

    @Test(.timeLimit(.minutes(1)))
    func `a window whose restore is under way during the scan is not reported`() async {
        let engine = await launchedEngine()
        await engine.process(.newWorkspace)
        await engine.waitForEffects()
        scheduler.advance(by: .seconds(1))
        windowSystem.holdsCalls = true
        await engine.process(.switchTo(WorkspaceID(rawValue: 1)))
        await yield { windowSystem.heldCallCount == 1 }
        #expect(windowSystem.frame(of: 11) == Frame(x: 1511, y: 941, width: 800, height: 500))

        await engine.process(.observed(await observation()))

        #expect(leftAtParkPoint.windows.isEmpty)
        windowSystem.releaseCalls()
        await engine.waitForEffects()
    }

    @Test func `a parked window that a comeback's switch restores is not reported`() async {
        let engine = await launchedEngine()
        await engine.process(.activated(pid: 501, focusedWindow: 11))
        setTerminal11Minimized(true)
        await engine.process(.observed(await observation()))
        await engine.process(.newWorkspace)
        await engine.waitForEffects()
        #expect(windowSystem.frame(of: 12) == Frame(x: 1511, y: 941, width: 800, height: 500))
        // Window 12's park landed before the scan, so it is not being moved.
        scheduler.advance(by: .seconds(1))

        // Window 11 restored from the Dock switches to workspace 1, which
        // restores window 12, seen at its park point by the same scan.
        setTerminal11Minimized(false)
        await engine.process(.observed(await observation()))
        await engine.waitForEffects()

        #expect(engine.state.desk.shown[laptop.id] == WorkspaceID(rawValue: 1))
        #expect(windowSystem.frame(of: 12) == vimFrame)
        #expect(leftAtParkPoint.windows.isEmpty)
    }

    // MARK: ⌘Tab and the Dock

    /// Minimizes Terminal's window 11 in the window table, or restores it.
    private func setTerminal11Minimized(_ isMinimized: Bool) {
        guard case .answered(var windows) = windowSystem.apps[0].answer else {
            Issue.record("Terminal's fixture answer is not .answered")
            return
        }
        windows[0].isMinimized = isMinimized
        windowSystem.apps[0].answer = .answered(windows)
    }

    @Test func `after a switch, the activation that koko's own focus causes starts no further switch`() async {
        let engine = await launchedEngine()
        await engine.process(.activated(pid: 501, focusedWindow: 11))
        windowSystem.apps.append(notes())
        await engine.process(.newWorkspace)
        await engine.process(.observed(await observation()))
        await engine.process(.setBuildMode(false))
        await engine.process(.activated(pid: 502, focusedWindow: 21))
        await engine.process(.switchTo(WorkspaceID(rawValue: 1)))
        await engine.waitForEffects()
        #expect(windowSystem.calls.contains(.focus(terminal11)))
        let calls = windowSystem.calls

        // macOS reports the activation: NSWorkspace's, through a scan, and the app's focus change.
        windowSystem.frontmostWindow = terminal11.windowID
        await engine.process(.observed(await observation()))
        await engine.process(.activated(pid: 501, focusedWindow: windowSystem.lastObservation?.frontmostWindow))
        await engine.process(.activated(pid: 501, focusedWindow: terminal11.windowID))
        await engine.waitForEffects()

        #expect(windowSystem.calls == calls)
        #expect(engine.state.desk.shown[laptop.id] == WorkspaceID(rawValue: 1))
    }

    @Test
    func `a window restored from the Dock takes the desk to its workspace even when the parks before it landed late`()
        async
    {
        let engine = await launchedEngine()
        await engine.process(.activated(pid: 501, focusedWindow: 11))
        setTerminal11Minimized(true)
        await engine.process(.observed(await observation()))
        await engine.process(.newWorkspace)
        await engine.waitForEffects()
        #expect(windowSystem.calls == [.park(terminal12, parkPoint)])

        // The scheduler's time stands still, so window 12's park landed no
        // earlier than the next observation was taken.
        setTerminal11Minimized(false)
        await engine.process(.observed(await observation()))
        await engine.waitForEffects()

        #expect(engine.state.desk.shown[laptop.id] == WorkspaceID(rawValue: 1))
        #expect(
            windowSystem.calls == [
                .park(terminal12, parkPoint), .restore(terminal12, vimFrame), .focus(terminal11),
            ])
    }

    @Test
    func `a window restored from the Dock parks the workspace it leaves even when that workspace's moves landed late`()
        async
    {
        let engine = await launchedEngine()
        await engine.process(.activated(pid: 501, focusedWindow: 11))
        setTerminal11Minimized(true)
        await engine.process(.observed(await observation()))
        await engine.process(.newWorkspace)
        windowSystem.apps.append(notes())
        await engine.process(.observed(await observation()))
        await engine.process(.setBuildMode(false))
        await engine.process(.switchTo(WorkspaceID(rawValue: 1)))
        await engine.process(.switchTo(WorkspaceID(rawValue: 2)))
        await engine.waitForEffects()
        #expect(windowSystem.frame(of: 21) == notesFrame)

        // The scheduler's time stands still, so window 21's moves landed no
        // earlier than the next observation was taken.
        setTerminal11Minimized(false)
        await engine.process(.observed(await observation()))
        await engine.waitForEffects()

        #expect(engine.state.desk.shown[laptop.id] == WorkspaceID(rawValue: 1))
        #expect(calls(of: 502).last.map { if case .park = $0 { true } else { false } } == true)
        #expect(windowSystem.frame(of: 21) != notesFrame)
        #expect(cappedReparks.windows.isEmpty)
    }

    // MARK: Quit and logout

    @Test func `on quit every restore reaches the window system before the clean-shutdown write`() async throws {
        let engine = await launchedEngine()
        await engine.process(.newWorkspace)
        await engine.waitForEffects()
        var flagsAtRestore: [Bool?] = []
        windowSystem.willCall = { [file] _ in flagsAtRestore.append(try? file.writtenState()?.cleanShutdown) }

        await engine.process(.quit(at: .distantPast))

        #expect(windowSystem.calls.suffix(2) == [.restore(terminal11, terminalFrame), .restore(terminal12, vimFrame)])
        #expect(flagsAtRestore == [false, false])
        #expect(try file.writtenState()?.cleanShutdown == true)
    }

    @Test(.timeLimit(.minutes(1)))
    func `at logout termination is answered only once the quit restores have completed`() async throws {
        let engine = await trustedEngine()
        engine.start()
        engine.send(.newWorkspace)
        windowSystem.holdsCalls = true
        var replies = 0

        engine.terminate { replies += 1 }
        await yield { windowSystem.heldCallCount > 0 }
        scheduler.advance(by: .seconds(1))
        #expect(replies == 0)

        windowSystem.releaseCalls()
        await engine.terminating?.value

        #expect(replies == 1)
        #expect(windowSystem.frame(of: 11) == terminalFrame)
        #expect(windowSystem.frame(of: 12) == vimFrame)
        #expect(try file.writtenState()?.cleanShutdown == true)
        scheduler.advance(by: Engine.terminationTimeout)
        #expect(replies == 1)
    }

    @Test(.timeLimit(.minutes(1)))
    func `at logout with one app hung, termination is answered at the timeout`() async throws {
        let engine = await trustedEngine()
        engine.start()
        windowSystem.hungPIDs = [501]
        engine.send(.newWorkspace)
        var replies = 0

        engine.terminate { replies += 1 }
        await yield { !windowSystem.calls.isEmpty }
        scheduler.advance(by: Engine.terminationTimeout - .milliseconds(1))
        #expect(replies == 0)

        scheduler.advance(by: .milliseconds(1))
        #expect(replies == 1)
        #expect(try file.writtenState()?.cleanShutdown == false)
    }

    @Test(.timeLimit(.minutes(1)))
    func `a quit cut short by a hung app names the windows still queued or in flight and the time it waited`()
        async throws
    {
        let logFile = EventLogFile(folder: logFolder)
        let engine = await trustedEngine(loggingTo: logFile)
        engine.start()
        windowSystem.hungPIDs = [501]
        engine.send(.newWorkspace)

        engine.terminate {}
        await yield { !windowSystem.calls.isEmpty }
        scheduler.advance(by: Engine.terminationTimeout)

        let lines = await records(in: logFile).filter { $0.category == .termination }
        #expect(
            lines.map(\.text) == [
                "quit restores unfinished at the timeout after 3000 ms, windows 1,2 queued or in flight; terminating"
            ])
        #expect(lines.map(\.level) == [.notice])
    }

    @Test(.timeLimit(.minutes(1)))
    func `a title write pending at a quit cut short by a hung app does not write the quit's state`() async throws {
        let engine = await trustedEngine()
        engine.start()
        engine.send(.newWorkspace)
        await yield { engine.queuedEventCount == 0 }
        await engine.waitForEffects()
        guard case .answered(var windows) = windowSystem.apps[0].answer else {
            Issue.record("Terminal's fixture answer is not .answered")
            return
        }
        windows[0].title = "make"
        windowSystem.apps[0].answer = .answered(windows)
        engine.send(.observed(await observation()))
        await yield { engine.queuedEventCount == 0 }
        scheduler.advance(by: .seconds(1))
        windowSystem.hungPIDs = [501]
        var replies = 0

        engine.terminate { replies += 1 }
        await yield { windowSystem.calls.contains { if case .restore = $0 { true } else { false } } }
        scheduler.advance(by: max(Engine.titleWriteDelay, Engine.terminationTimeout))
        await engine.writing?.value

        #expect(replies == 1)
        let written = try #require(try file.writtenState())
        #expect(!written.cleanShutdown)
        #expect(written.windows.values.allSatisfy { if case .parked = $0.visibility { true } else { false } })
        #expect(written.windows.count == 2)
    }

    @Test(.timeLimit(.minutes(1)))
    func `at quit the last line logged is in the day file when termination is answered`() async throws {
        let logFile = EventLogFile(folder: logFolder)
        defer { try? FileManager.default.removeItem(at: logFolder) }
        let flushLogFile = EventLogFile(folder: flushLogFolder)
        var flushed = false
        var queued: Int?
        let engine = await trustedEngine(loggingTo: logFile, flushLog: EventLog(.termination, file: flushLogFile)) {
            queued = await logFile.finish()
            flushed = true
            return queued ?? 0
        }
        engine.start()
        engine.send(.newWorkspace)
        var flushedAtReply: Bool?
        var recordsAtReply: [EventLogRecord] = []

        engine.terminate {
            flushedAtReply = flushed
            recordsAtReply = EventLogRecord.records(in: (try? EventLogFile.read(folder: logFolder)) ?? Data())
        }
        await engine.terminating?.value
        await engine.flushingEventLog?.value
        scheduler.advance(by: Engine.flushTimeout)

        #expect(flushedAtReply == true)
        #expect(recordsAtReply.contains { $0.text.hasSuffix(" quit") || $0.text.contains(" quit ") })
        // The file is closed after the flush, so a reply before the writer
        // drained it would have seen fewer records than the file ends with.
        let recordsAtEnd = EventLogRecord.records(in: (try? EventLogFile.read(folder: logFolder)) ?? Data())
        #expect(!recordsAtReply.isEmpty)
        #expect(recordsAtReply.map(\.seq) == recordsAtEnd.map(\.seq))
        let k = try #require(queued)
        #expect(await flushLines(in: flushLogFile) == ["quit flushed \(k) records in 0 ms"])
    }

    @Test(.timeLimit(.minutes(1)))
    func `a flush that never returns still lets termination be answered 1 s later`() async throws {
        var gate: CheckedContinuation<Void, Never>?
        let flushLogFile = EventLogFile(folder: flushLogFolder)
        let engine = await trustedEngine(flushLog: EventLog(.termination, file: flushLogFile)) {
            await withCheckedContinuation { gate = $0 }
            return 0
        }
        engine.start()
        engine.send(.newWorkspace)
        var replies = 0

        engine.terminate { replies += 1 }
        await engine.terminating?.value
        await yield { gate != nil }
        let release = try #require(gate)
        scheduler.advance(by: Engine.flushTimeout - .milliseconds(1))
        #expect(replies == 0)

        scheduler.advance(by: .milliseconds(1))
        #expect(replies == 1)
        release.resume()
        await engine.flushingEventLog?.value
        scheduler.advance(by: Engine.terminationTimeout)
        #expect(replies == 1)
        #expect(await flushLines(in: flushLogFile) == ["quit flush unfinished after 1 s; terminating"])
    }

    @Test(.timeLimit(.minutes(1)))
    func `with one app hung, termination is answered 1 s after the timeout, not before`() async throws {
        var gate: CheckedContinuation<Void, Never>?
        let engine = await trustedEngine {
            await withCheckedContinuation { gate = $0 }
            return 0
        }
        engine.start()
        windowSystem.hungPIDs = [501]
        engine.send(.newWorkspace)
        var replies = 0

        engine.terminate { replies += 1 }
        await yield { !windowSystem.calls.isEmpty }
        scheduler.advance(by: Engine.terminationTimeout)
        #expect(replies == 0)
        scheduler.advance(by: Engine.flushTimeout - .milliseconds(1))
        #expect(replies == 0)

        scheduler.advance(by: .milliseconds(1))
        #expect(replies == 1)
        await yield { gate != nil }
        gate?.resume()
        await engine.flushingEventLog?.value
        #expect(replies == 1)
    }

    // MARK: Two displays

    @Test(.timeLimit(.minutes(1)))
    func
        `a send to the AW2724HF's workspace then a switch on the MacBook keeps one pending move per window and dispatches one focus`()
        async throws
    {
        let displays = OwnerDisplays.arrangementA
        windowSystem.apps.append(
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.Notes"), pid: 502, processStart: 5_020,
                activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(
                        role: "AXWindow", subrole: "AXStandardWindow", windowID: 21,
                        frame: Frame(x: -142, y: -950, width: 960, height: 630))
                ])))
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: displays), windowSystem: windowSystem,
            runtimeStateFile: file, bootSession: BootSessionID(rawValue: 1),
            trustSource: FakeTrustSource(initial: true), nativeTilingDetector: FakeNativeTilingDetector(initial: false),
            services: [], hud: FakeHUD(), scheduler: scheduler)
        engine.watchTrustAndTiling()
        await engine.launching?.value
        await engine.process(
            .launched(
                persisted: nil, observation: await windowSystem.observe(displays: displays, time: scheduler.now),
                bootSession: BootSessionID(rawValue: 1)))
        // A hidden Workspace 3 for the MacBook to switch to, then Terminal 11 in front.
        await engine.process(.newWorkspace)
        await engine.process(.switchTo(WorkspaceID(rawValue: 1)))
        await engine.process(.activated(pid: 501, focusedWindow: 12))
        await engine.process(.activated(pid: 501, focusedWindow: 11))
        await engine.waitForEffects()
        let terminalKey = try #require(engine.state.windows.values.first { $0.binding == terminal11 }?.key)
        let beforeTheRestore = await windowSystem.observe(displays: displays, time: scheduler.now)
        let callsBefore = windowSystem.calls.count
        windowSystem.holdsCalls = true

        // Terminal 11 goes to the AW2724HF and Terminal 12 gets the focus;
        // then the MacBook switches to Workspace 3, which parks Terminal 12
        // and, with no window there, activates koko.
        await engine.process(.sendFrontWindow(toNumber: 2))
        await engine.process(.switchToNumber(3, display: nil))
        await yield { windowSystem.heldCallCount == 1 }
        windowSystem.releaseCalls()
        await engine.waitForEffects()

        // Terminal 11's frame mapped from the MacBook's visible frame into the AW2724HF's.
        let mapped = Frame(
            x: -242 + 40 * 1920 / 1470, y: -1050 + (60 - 33) * 1050 / 857, width: 800 * 1920 / 1470,
            height: 500 * 1050 / 857)
        let batch = Array(windowSystem.calls.dropFirst(callsBefore))
        #expect(batch.count { if case .restore(terminal11, _) = $0 { true } else { false } } == 1)
        #expect(batch.count { if case .park(terminal12, _) = $0 { true } else { false } } == 1)
        #expect(batch.contains(.restore(terminal11, mapped)))
        #expect(batch.count { if case .focus = $0 { true } else { $0 == .activateKoko } } == 1)
        #expect(batch.contains(.activateKoko))
        #expect(engine.state.invariantViolations() == [])

        await engine.process(.observed(beforeTheRestore))

        #expect(engine.state.windows[terminalKey]?.display == OwnerDisplays.externalID)
        #expect(
            engine.state.workspaces.first { $0.id == engine.state.desk.shown[OwnerDisplays.externalID] }?.members
                .values.contains { $0.window == terminalKey } == true)
        #expect(recordedFrame(of: terminal11, in: engine) == mapped)
    }
}
