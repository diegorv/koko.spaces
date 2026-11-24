import CoreGraphics
import KokoCore
import KokoPlatform
import Testing

/// The Engine's request path: a mutation or a read queued on the loop like
/// an event, answered after the state write (ADR-0005) with the revision.
@MainActor
struct EngineRequestTests {
    private let laptop = Display(
        id: DisplayID(uuid: "37D8832A-2D66-02CA-B9F7-8F30A301B230", index: 0),
        frame: Frame(x: 0, y: 0, width: 1512, height: 982),
        visibleFrame: Frame(x: 0, y: 33, width: 1512, height: 949),
        isMain: true)
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private let bootSession = BootSessionID(rawValue: 1)
    private let scheduler = FakeScheduler()
    private let log = CallLog()
    private let file: FakeRuntimeStateFile
    private let windowSystem: FakeWindowSystem

    init() {
        file = FakeRuntimeStateFile(log: log)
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

    private func makeEngine(
        displays: [Display]? = nil, trustSource: FakeTrustSource = FakeTrustSource(initial: true)
    ) -> Engine {
        Engine(
            displayProvider: FakeDisplayProvider(displays: displays ?? [laptop]), windowSystem: windowSystem,
            runtimeStateFile: file, bootSession: bootSession, trustSource: trustSource,
            nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: FakeHUD(),
            scheduler: scheduler, pid: 68_444)
    }

    /// A trusted Engine whose loop runs and has handled its launch:
    /// Terminal's windows 11 and 12 are workspace 1, and the revision is
    /// `68444:1`. The caller ends the loop with `finish()`.
    private func launchedEngine(
        displays: [Display]? = nil, trustSource: FakeTrustSource = FakeTrustSource(initial: true)
    ) async -> Engine {
        let engine = makeEngine(displays: displays, trustSource: trustSource)
        engine.start()
        await engine.launching?.value
        // Queued behind the launch, so it returns once the launch is handled.
        _ = await engine.read { _, _ in 0 }
        return engine
    }

    /// A mutation whose resolution is `events`, with 7 as its payload.
    private func mutation(
        _ events: [Event], ifRevision: String? = nil, isDryRun: Bool = false
    ) -> EngineMutation<Int> {
        EngineMutation(ifRevision: ifRevision, isDryRun: isDryRun) { _ in
            .success(EngineResolution(events: events, payload: 7))
        }
    }

    private func changed(_ isChanged: Bool, revision: String, messages: [String] = []) -> EngineReply<Int> {
        EngineReply(
            revision: revision, result: .success(EngineOutcome(changed: isChanged, messages: messages, payload: 7)))
    }

    private func observation(displays: [Display]? = nil) async -> Observation {
        await windowSystem.observe(displays: displays ?? [laptop], time: scheduler.now)
    }

    /// Yields until `condition` holds, a bounded number of times.
    private func yield(until condition: () -> Bool) async {
        for _ in 0..<10_000 where !condition() {
            await Task.yield()
        }
    }

    // MARK: Reply order

    @Test(.timeLimit(.minutes(1)))
    func `perform answers after state.json is written and does not wait for the effects`() async {
        let engine = await launchedEngine()
        defer { engine.finish() }
        _ = await engine.perform(mutation([.newWorkspace]))
        await engine.waitForEffects()
        windowSystem.hungPIDs = [501]
        file.holdsWrites = true
        let (writes, start) = (file.writeCount, log.calls.count)

        let replying = Task {
            let reply = await engine.perform(mutation([.switchTo(WorkspaceID(rawValue: 1))]))
            log.record(.replied)
            return reply
        }
        await yield { file.writeCount > writes }
        await yield { log.calls.contains(.replied) }
        #expect(file.writeCount == writes + 1)
        #expect(!log.calls.contains(.replied))

        file.release()
        let reply = await replying.value

        #expect(reply == changed(true, revision: "68444:3"))
        #expect(Array(log.calls[start...]) == [.stateWritten, .replied])
        // Terminal is hung: its restore was asked for and has not moved the window.
        await yield { windowSystem.calls.contains(.restore(terminal11, terminalFrame)) }
        #expect(windowSystem.calls.contains(.restore(terminal11, terminalFrame)))
        #expect(windowSystem.frame(of: 11) != terminalFrame)
    }

    // MARK: Revision

    @Test func `a switch that changes the desk moves the revision by one and says changed`() async throws {
        let engine = await launchedEngine()
        defer { engine.finish() }
        // The parks never land, so no landed park is folded into the switch's step.
        windowSystem.holdsCalls = true
        defer { windowSystem.releaseCalls() }
        engine.send(.newWorkspace)
        let (before, revision) = try #require(await engine.read { ($0, $1) })
        var expected = before
        _ = expected.handle(.switchTo(WorkspaceID(rawValue: 1)))

        let reply = await engine.perform(mutation([.switchTo(WorkspaceID(rawValue: 1))]))

        #expect(revision == "68444:2")
        #expect(reply == changed(true, revision: "68444:3"))
        #expect(engine.state == expected)
    }

    @Test func `an event that changes nothing keeps the revision and says not changed`() async {
        let engine = await launchedEngine()
        defer { engine.finish() }

        let reply = await engine.perform(mutation([.switchToPrevious]))

        #expect(reply == changed(false, revision: "68444:1"))
    }

    @Test func `a title-only change keeps the revision`() async {
        let engine = await launchedEngine()
        defer { engine.finish() }
        windowSystem.apps = [Self.terminal(title: "make")]

        engine.send(.observed(await observation()))
        let seen = await engine.read { state, revision in
            (state.windows.values.compactMap(\.fingerprint.title), revision)
        }

        #expect(seen?.0 == ["make"])
        #expect(seen?.1 == "68444:1")
    }

    /// Arrangement A: a click on the AW2724HF's bare desktop focuses that
    /// display and changes nothing the revision key holds.
    @Test func `a click that moves only the focused display keeps the revision`() async throws {
        let displays = OwnerDisplays.arrangementA
        let engine = await launchedEngine(displays: displays)
        defer { engine.finish() }
        let before = try #require(await engine.read { ($0.focusedDisplay, $1) })
        #expect(before.0 != OwnerDisplays.externalID)

        let bareDesktop = CGPoint(x: displays[1].frame.x + 1700, y: displays[1].frame.y + 900)
        engine.send(.pointer(.down(location: bareDesktop, window: nil)))
        let after = try #require(await engine.read { ($0.focusedDisplay, $1) })

        #expect(after.0 == OwnerDisplays.externalID)
        #expect(after.1 == before.1)
    }

    @Test func `events sent with send move the revision, so a later perform sees it`() async {
        let engine = await launchedEngine()
        defer { engine.finish() }

        engine.send(.newWorkspace)
        let reply = await engine.perform(mutation([]))

        #expect(reply == changed(false, revision: "68444:2"))
    }

    /// A landed park sets only the window's park point, which the read model
    /// does not show: folded in at the start of the next step, it moves nothing.
    @Test func `a landed park keeps the revision, because the key shows no park point`() async {
        let engine = await launchedEngine()
        defer { engine.finish() }
        _ = await engine.perform(mutation([.newWorkspace]))
        await engine.waitForEffects()
        #expect(engine.state.windows.values.allSatisfy { $0.parkedTopLeft == nil })

        let reply = await engine.perform(mutation([.appRulesChanged(rules: [], preferredDisplays: [:])]))

        #expect(engine.state.windows.count == 2)
        #expect(engine.state.windows.values.allSatisfy { $0.parkedTopLeft != nil })
        #expect(reply == changed(false, revision: "68444:2"))
    }

    // MARK: If-revision

    @Test func `a stale if-revision is refused with the current revision and the events are not handled`() async {
        let engine = await launchedEngine()
        defer { engine.finish() }
        _ = await engine.perform(mutation([.newWorkspace]))
        await engine.waitForEffects()
        var handled: [Event] = []
        engine.didHandle = { event, _ in handled.append(event) }
        let (writes, calls) = (file.writeCount, windowSystem.calls)

        let reply = await engine.perform(mutation([.switchToPrevious], ifRevision: "68444:1"))
        await engine.waitForEffects()

        #expect(reply == EngineReply(revision: "68444:2", result: .failure(.revisionConflict(current: "68444:2"))))
        #expect(handled == [])
        #expect(file.writeCount == writes)
        #expect(windowSystem.calls == calls)
    }

    @Test func `if-revision is checked when the request is handled, after the events queued before it`() async throws {
        let engine = await launchedEngine()
        defer { engine.finish() }
        let revision = try #require(await engine.read { $1 })

        engine.send(.newWorkspace)
        let reply = await engine.perform(mutation([.switchToPrevious], ifRevision: revision))

        #expect(revision == "68444:1")
        #expect(reply == EngineReply(revision: "68444:2", result: .failure(.revisionConflict(current: "68444:2"))))
    }

    // MARK: Dry run

    @Test func `a dry run says would-change, writes nothing, dispatches nothing and keeps the revision`() async {
        let engine = await launchedEngine()
        defer { engine.finish() }
        await engine.waitForEffects()
        let (writes, calls, state) = (file.writeCount, windowSystem.calls, engine.state)

        let wouldChange = await engine.perform(
            mutation([.switchToNumber(7, display: nil), .newWorkspace], isDryRun: true))
        let wouldNotChange = await engine.perform(mutation([.switchToNumber(7, display: nil)], isDryRun: true))
        await engine.waitForEffects()

        #expect(wouldChange == changed(true, revision: "68444:1", messages: ["No workspace 7"]))
        #expect(wouldNotChange == changed(false, revision: "68444:1", messages: ["No workspace 7"]))
        #expect(file.writeCount == writes)
        #expect(windowSystem.calls == calls)
        #expect(engine.state == state)
        #expect(await engine.read { $1 } == "68444:1")
    }

    // MARK: Refusals

    /// How a mutation finds the Engine not able to act.
    enum Gate: String, CaseIterable, Sendable {
        /// Never granted: no launch starts.
        case untrusted
        /// Granted, launched, then revoked.
        case revoked
        /// Trusted, with the launch's scan held, so `launched` is not handled.
        case notLaunched
    }

    @Test(arguments: Gate.allCases)
    func `before launched a mutation is refused not ready, and while untrusted or revoked not trusted`(
        _ gate: Gate
    ) async {
        let trustSource = FakeTrustSource(initial: gate != .untrusted)
        let engine: Engine
        let expected: EngineReply<Int>
        switch gate {
        case .untrusted:
            engine = makeEngine(trustSource: trustSource)
            engine.start()
            expected = EngineReply(revision: "68444:0", result: .failure(.notTrusted))
        case .revoked:
            engine = await launchedEngine(trustSource: trustSource)
            trustSource.report(false)
            expected = EngineReply(revision: "68444:1", result: .failure(.notTrusted))
        case .notLaunched:
            windowSystem.holdsObservations = true
            engine = makeEngine(trustSource: trustSource)
            engine.start()
            await yield { windowSystem.heldCount == 1 }
            expected = EngineReply(revision: "68444:0", result: .failure(.notReady))
        }
        defer { engine.finish() }
        var handled: [Event] = []
        engine.didHandle = { event, _ in handled.append(event) }

        let reply = await engine.perform(mutation([.newWorkspace]))

        #expect(reply == expected)
        #expect(!handled.contains(.newWorkspace))
        if gate == .notLaunched {
            windowSystem.releaseObservation(0)
            await engine.launching?.value
        }
    }

    // MARK: Reads

    @Test func `a read is answered between events with the state and its revision`() async throws {
        let engine = await launchedEngine()
        defer { engine.finish() }
        // The first event's write is held, so the loop waits inside its step
        // while the read and the second event are queued behind it.
        file.holdsWrites = true
        engine.send(.newWorkspace)
        let reading = Task { await engine.read { ($0.desk.shown.values.map(\.rawValue), $1) } }
        await yield { engine.queuedEventCount == 2 }
        #expect(engine.queuedEventCount == 2)
        engine.send(.switchToPrevious)
        file.release()

        let seen = try #require(await reading.value)
        let last = await engine.read { ($0.desk.shown.values.map(\.rawValue), $1) }

        #expect(seen.0 == [2])
        #expect(seen.1 == "68444:2")
        #expect(last?.0 == [1])
        #expect(last?.1 == "68444:3")
    }

    @Test func `perform after finish answers shutting down at once`() async {
        let engine = await launchedEngine()
        engine.finish()

        let reply = await engine.perform(mutation([.newWorkspace]))
        let read = await engine.read { _, revision in revision }

        #expect(reply == EngineReply(revision: "68444:1", result: .failure(.shuttingDown)))
        #expect(read == nil)
    }

    // MARK: Payload

    @Test func `the payload and messages set by resolve come back in the reply, for a real run and a dry run`() async {
        let engine = await launchedEngine()
        defer { engine.finish() }
        func resolved(isDryRun: Bool) -> EngineMutation<Int> {
            EngineMutation(ifRevision: nil, isDryRun: isDryRun) { _ in
                .success(
                    EngineResolution(
                        events: [.switchToNumber(7, display: nil)], messages: ["From the resolver"], payload: 42))
            }
        }
        let expected = EngineReply(
            revision: "68444:1",
            result: .success(
                EngineOutcome(changed: false, messages: ["From the resolver", "No workspace 7"], payload: 42)))

        let dryRun = await engine.perform(resolved(isDryRun: true))
        let realRun = await engine.perform(resolved(isDryRun: false))

        #expect(dryRun == expected)
        #expect(realRun == expected)
    }

    @Test func `refine sees the state before and after the events, for a real run and a dry run`() async {
        let engine = await launchedEngine()
        defer { engine.finish() }
        func counting(isDryRun: Bool) -> EngineMutation<Int> {
            EngineMutation(ifRevision: nil, isDryRun: isDryRun) { _ in
                .success(
                    EngineResolution(events: [.newWorkspace], payload: 0) { _, before, after in
                        after.workspaces.count - before.workspaces.count
                    })
            }
        }
        let state = engine.state

        let dryRun = await engine.perform(counting(isDryRun: true))
        #expect(engine.state == state)
        let realRun = await engine.perform(counting(isDryRun: false))

        #expect(dryRun == EngineReply(revision: "68444:1", result: .success(EngineOutcome(changed: true, payload: 1))))
        #expect(realRun == EngineReply(revision: "68444:2", result: .success(EngineOutcome(changed: true, payload: 1))))
    }

    @Test func `a refusal from resolve is returned as is and handles nothing`() async {
        let engine = await launchedEngine()
        defer { engine.finish() }
        var handled: [Event] = []
        engine.didHandle = { event, _ in handled.append(event) }
        let refusal = EngineRefusal.refused(code: .noSuchWorkspace, message: "No workspace 7", choices: ["1"])

        let reply = await engine.perform(
            EngineMutation<Int>(ifRevision: nil, isDryRun: false) { _ in .failure(refusal) })

        #expect(reply == EngineReply(revision: "68444:1", result: .failure(refusal)))
        #expect(handled == [])
    }

    // MARK: State and ping

    @Test func `a state read carries the revision perform returned and the current trust`() async throws {
        let engine = await launchedEngine()
        defer { engine.finish() }
        let reply = await engine.perform(mutation([.newWorkspace]))

        let model = try #require(await engine.readModel())

        #expect(reply.revision == "68444:2")
        #expect(model.revision == reply.revision)
        #expect(model.pid == 68_444)
        #expect(model.trust == .trusted)
        #expect(model.source == .live)
        #expect(model.ready)
        #expect(model.focusedDisplay != nil)
        #expect(model.focusedDisplay == engine.state.targetDisplay?.key)
    }

    @Test func `ping reads readiness, trust and the revision between two loop steps`() async {
        let engine = await launchedEngine()
        defer { engine.finish() }
        engine.send(.newWorkspace)

        let reply = await engine.reply(to: .ping, app: "0.4.0 (57)")

        #expect(reply == .ping(app: "0.4.0 (57)", pid: 68_444, isReady: true, trust: .trusted, revision: "68444:2"))
    }

    @Test func `a state read after finish gives nil and the socket answers shutting_down`() async {
        let engine = await launchedEngine()
        engine.finish()

        let model = await engine.readModel()
        let state = await engine.reply(to: .state, app: "0.4.0 (57)")
        let ping = await engine.reply(to: .ping, app: "0.4.0 (57)")

        #expect(model == nil)
        #expect(state == .shuttingDown(app: "0.4.0 (57)"))
        #expect(ping == .shuttingDown(app: "0.4.0 (57)"))
        #expect(CommandTransportResult.reply(state).exitStatus == 4)
    }

    /// The two ways koko can be untrusted when an agent asks for the state.
    enum Untrusted: String, CaseIterable, Sendable {
        /// Never granted: no launch starts.
        case beforeLaunch
        /// Granted, launched, then revoked.
        case revokedAfterLaunch
    }

    @Test(arguments: Untrusted.allCases)
    func `state answers while untrusted with ready false`(_ situation: Untrusted) async throws {
        let trustSource = FakeTrustSource(initial: situation == .revokedAfterLaunch)
        let engine: Engine
        switch situation {
        case .beforeLaunch:
            engine = makeEngine(trustSource: trustSource)
            engine.start()
        case .revokedAfterLaunch:
            engine = await launchedEngine(trustSource: trustSource)
            trustSource.report(false)
        }
        defer { engine.finish() }

        let model = try #require(await engine.readModel())

        switch situation {
        case .beforeLaunch:
            #expect(model.trust == .untrusted)
            #expect(!model.ready)
            #expect(model.displays.isEmpty)
            #expect(model.workspaces.isEmpty)
        case .revokedAfterLaunch:
            #expect(model.trust == .revoked)
            #expect(model.ready)
        }
        #expect(model.source == .live)
    }

    // MARK: koko switch

    private let app = "0.4.0 (57)"

    private func switching(
        _ workspace: String, display: String? = nil, isDryRun: Bool = false, ifRevision: String? = nil
    ) -> CommandRequest {
        .switch(workspace: workspace, display: display, isDryRun: isDryRun, ifRevision: ifRevision)
    }

    private func switched(
        changed: Bool, revision: String, display: DisplayID, isDryRun: Bool = false, isFocusOnly: Bool = false
    ) -> CommandReply {
        CommandReply(
            app: app,
            outcome: .mutation(
                .init(
                    changed: changed, revision: revision, isDryRun: isDryRun, isFocusOnly: isFocusOnly,
                    display: display.key, messages: [], workspace: nil)))
    }

    /// Arrangement A launched: Workspace 1 on the MacBook with Terminal's
    /// windows, Workspace 2 on the AW2724HF, and Workspace 3, empty and
    /// hidden; the focus is on the MacBook and the revision is `68444:3`.
    private func arrangementAWithAHiddenWorkspace() async throws -> Engine {
        let engine = await launchedEngine(displays: OwnerDisplays.arrangementA)
        engine.send(.newWorkspace)
        engine.send(.switchToNumber(1, display: nil))
        let (state, revision) = try #require(await engine.read { ($0, $1) })
        await engine.waitForEffects()
        #expect(
            state.desk.shown == [
                OwnerDisplays.macBookID: WorkspaceID(rawValue: 1),
                OwnerDisplays.externalID: WorkspaceID(rawValue: 2),
            ])
        #expect(state.workspaces.count == 3)
        #expect(state.targetDisplay == OwnerDisplays.macBookID)
        #expect(revision == "68444:3")
        return engine
    }

    @Test(.timeLimit(.minutes(1)))
    func `a switch is answered after state.json is written, with the new revision and the display used`() async throws {
        let engine = try await arrangementAWithAHiddenWorkspace()
        defer { engine.finish() }
        file.holdsWrites = true
        let (writes, start) = (file.writeCount, log.calls.count)

        let replying = Task {
            let reply = await engine.reply(to: switching("3", display: "main"), app: app)
            log.record(.replied)
            return reply
        }
        await yield { file.writeCount > writes }
        await yield { log.calls.contains(.replied) }
        #expect(!log.calls.contains(.replied))
        file.release()
        let reply = await replying.value

        #expect(reply == switched(changed: true, revision: "68444:4", display: OwnerDisplays.macBookID))
        #expect(Array(log.calls[start...]) == [.stateWritten, .replied])
        #expect(engine.state.desk.shown[OwnerDisplays.macBookID] == WorkspaceID(rawValue: 3))
        #expect(CommandTransportResult.reply(reply).exitStatus == 0)
    }

    @Test func `a switch to the workspace the display already shows is ok and unchanged`() async throws {
        let engine = try await arrangementAWithAHiddenWorkspace()
        defer { engine.finish() }
        let shown = engine.state.desk.shown

        let reply = await engine.reply(to: switching("1"), app: app)

        #expect(reply == switched(changed: false, revision: "68444:3", display: OwnerDisplays.macBookID))
        #expect(engine.state.desk.shown == shown)
        #expect(CommandTransportResult.reply(reply).exitStatus == 0)
    }

    @Test func `a switch to a workspace the other display shows answers focusOnly and moves no window`() async throws {
        let engine = try await arrangementAWithAHiddenWorkspace()
        defer { engine.finish() }
        let (calls, shown) = (windowSystem.calls.count, engine.state.desk.shown)

        let reply = await engine.reply(to: switching("2"), app: app)
        await engine.waitForEffects()

        #expect(
            reply
                == switched(changed: false, revision: "68444:3", display: OwnerDisplays.externalID, isFocusOnly: true))
        #expect(engine.state.focusedDisplay == OwnerDisplays.externalID)
        #expect(engine.state.desk.shown == shown)
        let moves = windowSystem.calls[calls...].filter {
            switch $0 {
            case .restore, .park: true
            case .focus, .activateKoko: false
            }
        }
        #expect(moves.isEmpty)
    }

    /// Show all is in the read model, so ending it moves the revision.
    @Test func `a focus-only switch that ends show all says changed`() async throws {
        let engine = try await arrangementAWithAHiddenWorkspace()
        defer { engine.finish() }
        engine.send(.showAll)
        let revision = try #require(await engine.read { $1 })

        let reply = await engine.reply(to: switching("2"), app: app)

        #expect(revision == "68444:4")
        #expect(
            reply
                == switched(changed: true, revision: "68444:5", display: OwnerDisplays.externalID, isFocusOnly: true))
        #expect(engine.state.desk.view == .normal)
    }

    @Test func `a dry-run switch moves no window and keeps the revision`() async throws {
        let engine = try await arrangementAWithAHiddenWorkspace()
        defer { engine.finish() }
        let (writes, calls, state) = (file.writeCount, windowSystem.calls, engine.state)

        let reply = await engine.reply(to: switching("3", isDryRun: true), app: app)
        await engine.waitForEffects()

        #expect(
            reply == switched(changed: true, revision: "68444:3", display: OwnerDisplays.macBookID, isDryRun: true))
        #expect(file.writeCount == writes)
        #expect(windowSystem.calls == calls)
        #expect(engine.state == state)
        #expect(await engine.read { $1 } == "68444:3")
    }

    @Test func `a switch with a stale --if-rev is refused with the current revision`() async throws {
        let engine = try await arrangementAWithAHiddenWorkspace()
        defer { engine.finish() }
        let state = engine.state

        let reply = await engine.reply(to: switching("3", ifRevision: "68444:2"), app: app)

        guard case .failure(let failure, let revision) = reply.outcome else {
            Issue.record("not refused: \(reply)")
            return
        }
        #expect(failure.code == .revisionConflict)
        #expect(revision == "68444:3")
        #expect(engine.state == state)
        #expect(CommandTransportResult.reply(reply).exitStatus == 5)
    }

    @Test func `a switch to a workspace that does not exist is refused with the choices and the revision`() async throws
    {
        let engine = try await arrangementAWithAHiddenWorkspace()
        defer { engine.finish() }

        let reply = await engine.reply(to: switching("7"), app: app)

        #expect(
            reply
                == CommandReply(
                    app: app,
                    outcome: .failure(
                        .init(code: .noSuchWorkspace, message: "No workspace 7", choices: ["1", "2", "3"]),
                        revision: "68444:3")))
    }

    @Test func `a switch while the name prompt is open closes it, as the hotkey does`() async throws {
        let engine = await launchedEngine(displays: OwnerDisplays.arrangementA)
        defer { engine.finish() }
        engine.send(.newWorkspace)
        var hotkey = try #require(await engine.read { state, _ in state })
        #expect(hotkey.namePrompt != nil)
        _ = hotkey.handle(.switchToNumber(1, display: nil))

        let reply = await engine.reply(to: switching("1"), app: app)

        #expect(engine.state.namePrompt == nil)
        #expect(engine.state.desk == hotkey.desk)
        #expect(engine.state.workspaces == hotkey.workspaces)
        guard case .mutation(let mutation) = reply.outcome else {
            Issue.record("not a mutation reply: \(reply)")
            return
        }
        #expect(mutation.changed)
        #expect(mutation.display == OwnerDisplays.macBookID.key)
    }

    // MARK: koko send and koko zone

    @Test(.timeLimit(.minutes(1)))
    func `koko zone 1 snaps the front window and answers after the write`() async throws {
        let engine = await launchedEngine()
        defer { engine.finish() }
        engine.send(.activated(pid: 501, focusedWindow: 11))
        let before = try #require(await engine.read { _, revision in revision })
        await engine.waitForEffects()
        let leftHalf = Frame(x: 0, y: 33, width: 756, height: 949)
        file.holdsWrites = true
        let (writes, start) = (file.writeCount, log.calls.count)

        let replying = Task {
            let reply = await engine.reply(to: .zone(number: 1, isDryRun: false, ifRevision: nil), app: app)
            log.record(.replied)
            return reply
        }
        await yield { file.writeCount > writes }
        await yield { log.calls.contains(.replied) }
        #expect(!log.calls.contains(.replied))
        file.release()
        let reply = await replying.value
        await engine.waitForEffects()

        guard case .mutation(let mutation) = reply.outcome else {
            Issue.record("not a mutation reply: \(reply)")
            return
        }
        #expect(mutation.changed)
        #expect(mutation.revision != before)
        #expect(mutation.display == laptop.id.key)
        #expect(mutation.messages == [])
        #expect(!mutation.isDryRun && !mutation.isFocusOnly)
        #expect(Array(log.calls[start...]) == [.stateWritten, .replied])
        #expect(windowSystem.calls.suffix(2) == [.restore(terminal11, leftHalf), .focus(terminal11)])
        #expect(windowSystem.frame(of: 11) == leftHalf)
    }

    @Test(.timeLimit(.minutes(1)))
    func `koko send 2 sends the front window and answers after the write`() async throws {
        let engine = await launchedEngine()
        defer { engine.finish() }
        engine.send(.newWorkspace)
        engine.send(.switchTo(WorkspaceID(rawValue: 1)))
        engine.send(.activated(pid: 501, focusedWindow: 11))
        let before = try #require(await engine.read { _, revision in revision })
        await engine.waitForEffects()
        file.holdsWrites = true
        let (writes, start, effects) = (file.writeCount, log.calls.count, windowSystem.calls.count)

        let replying = Task {
            let reply = await engine.reply(to: .send(workspace: "2", isDryRun: false, ifRevision: nil), app: app)
            log.record(.replied)
            return reply
        }
        await yield { file.writeCount > writes }
        await yield { log.calls.contains(.replied) }
        #expect(!log.calls.contains(.replied))
        file.release()
        let reply = await replying.value
        await engine.waitForEffects()

        guard case .mutation(let mutation) = reply.outcome else {
            Issue.record("not a mutation reply: \(reply)")
            return
        }
        #expect(mutation.changed)
        #expect(mutation.revision != before)
        #expect(mutation.display == laptop.id.key)
        #expect(mutation.messages == [])
        #expect(!mutation.isDryRun && !mutation.isFocusOnly)
        #expect(Array(log.calls[start...]) == [.stateWritten, .replied])
        #expect(windowSystem.calls[effects...].contains { if case .park(terminal11, _) = $0 { true } else { false } })
    }

    // MARK: koko rename, delete and show-all

    /// The reply of a command that changed the desk, or would have.
    private func mutated(
        changed: Bool, revision: String, display: DisplayID?, isDryRun: Bool = false, messages: [String] = []
    ) -> CommandReply {
        CommandReply(
            app: app,
            outcome: .mutation(
                .init(
                    changed: changed, revision: revision, isDryRun: isDryRun, isFocusOnly: false,
                    display: display?.key, messages: messages, workspace: nil)))
    }

    /// The window system's restores and parks, without the focus calls.
    private func moves(_ calls: ArraySlice<FakeWindowSystem.Call>) -> [FakeWindowSystem.Call] {
        calls.filter {
            switch $0 {
            case .restore, .park: true
            case .focus, .activateKoko: false
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `koko delete moves the windows to the destination and answers after the write`() async throws {
        let engine = try await arrangementAWithAHiddenWorkspace()
        defer { engine.finish() }
        let (workspace1, workspace3) = (WorkspaceID(rawValue: 1), WorkspaceID(rawValue: 3))
        let before = engine.state
        let model = try #require(DeleteConfirmationModel(before, deleting: workspace1, on: OwnerDisplays.macBookID))
        #expect(model.destination == workspace3)
        #expect(model.detail.hasPrefix("Its windows stay on screen and move to “"))
        let members = try #require(before.workspaces.first { $0.id == workspace1 }).members
        #expect(members.count == 2)
        let (dryWrites, dryCalls) = (file.writeCount, windowSystem.calls)

        // The dry run first: it must leave the desk as a fresh engine's.
        let dryRun = await engine.reply(
            to: .delete(workspace: "1", display: nil, isDryRun: true, ifRevision: nil), app: app)
        await engine.waitForEffects()

        #expect(
            dryRun
                == mutated(
                    changed: true, revision: "68444:3", display: OwnerDisplays.macBookID, isDryRun: true,
                    messages: [model.detail]))
        #expect(engine.state == before)
        #expect(file.writeCount == dryWrites)
        #expect(windowSystem.calls == dryCalls)

        file.holdsWrites = true
        let (writes, start) = (file.writeCount, log.calls.count)
        let replying = Task {
            let reply = await engine.reply(
                to: .delete(workspace: "1", display: nil, isDryRun: false, ifRevision: nil), app: app)
            log.record(.replied)
            return reply
        }
        await yield { file.writeCount > writes }
        await yield { log.calls.contains(.replied) }
        #expect(!log.calls.contains(.replied))
        file.release()
        let reply = await replying.value

        #expect(
            reply
                == mutated(
                    changed: true, revision: "68444:4", display: OwnerDisplays.macBookID, messages: [model.detail]))
        #expect(Array(log.calls[start...]) == [.stateWritten, .replied])
        let state = engine.state
        #expect(!state.workspaces.contains { $0.id == workspace1 })
        let destination = try #require(state.workspaces.first { $0.id == workspace3 })
        let placements = destination.arrangements[state.currentConfiguration]?.placements ?? [:]
        for (id, member) in members {
            #expect(destination.members[id] == member)
            #expect(placements[id].map { if case .free = $0 { true } else { false } } == true)
        }
    }

    @Test func `koko show-all restores every parked window and a second show-all changes nothing`() async throws {
        let engine = await launchedEngine()
        defer { engine.finish() }
        engine.send(.newWorkspace)
        let revision = try #require(await engine.read { $1 })
        await engine.waitForEffects()
        #expect(revision == "68444:2")
        #expect(engine.state.windows.values.allSatisfy { if case .parked = $0.visibility { true } else { false } })
        let calls = windowSystem.calls.count
        let terminal12 = LiveBinding(pid: 501, processStart: 5_010, windowID: 12)

        let first = await engine.reply(to: .showAll(isDryRun: false, ifRevision: nil), app: app)
        await engine.waitForEffects()

        #expect(first == mutated(changed: true, revision: "68444:3", display: nil))
        #expect(await engine.readModel()?.showingAll == true)
        #expect(
            moves(windowSystem.calls[calls...]) == [
                .restore(terminal11, terminalFrame),
                .restore(terminal12, Frame(x: 600, y: 200, width: 800, height: 500)),
            ])

        let afterFirst = windowSystem.calls.count
        let second = await engine.reply(to: .showAll(isDryRun: false, ifRevision: nil), app: app)
        await engine.waitForEffects()

        #expect(second == mutated(changed: false, revision: "68444:3", display: nil))
        #expect(windowSystem.calls.count == afterFirst)
    }

    @Test func `koko rename to the name it has answers changed false`() async throws {
        let engine = await launchedEngine()
        defer { engine.finish() }
        let name = try #require(engine.state.workspaces.first?.name)

        let same = await engine.reply(
            to: .rename(workspace: "1", name: name, isDryRun: false, ifRevision: nil), app: app)
        let renamed = await engine.reply(
            to: .rename(workspace: "1", name: " Deep work ", isDryRun: false, ifRevision: nil), app: app)

        #expect(same == mutated(changed: false, revision: "68444:1", display: nil))
        #expect(renamed == mutated(changed: true, revision: "68444:2", display: nil))
        #expect(engine.state.workspaces.first?.name == "Deep work")
    }

    // MARK: koko new

    private func creating(isDryRun: Bool = false) -> CommandRequest {
        .new(name: "Mail", display: nil, isDryRun: isDryRun, ifRevision: nil)
    }

    /// The reply of a `new` that created `workspace`, or would have.
    private func created(revision: String, isDryRun: Bool = false, workspace: CommandReply.Workspace) -> CommandReply {
        CommandReply(
            app: app,
            outcome: .mutation(
                .init(
                    changed: true, revision: revision, isDryRun: isDryRun, isFocusOnly: false, display: laptop.id.key,
                    messages: [], workspace: workspace)))
    }

    @Test(.timeLimit(.minutes(1)))
    func `koko new answers with the new workspace's id, number and name`() async throws {
        let engine = await launchedEngine()
        defer { engine.finish() }
        file.holdsWrites = true
        let (writes, start) = (file.writeCount, log.calls.count)

        let replying = Task {
            let reply = await engine.reply(to: creating(), app: app)
            log.record(.replied)
            return reply
        }
        await yield { file.writeCount > writes }
        await yield { log.calls.contains(.replied) }
        #expect(!log.calls.contains(.replied))
        file.release()
        let reply = await replying.value

        #expect(
            reply == created(revision: "68444:2", workspace: CommandReply.Workspace(id: 2, number: 2, name: "Mail")))
        #expect(Array(log.calls[start...]) == [.stateWritten, .replied])
        #expect(engine.state.desk.shown[laptop.id] == WorkspaceID(rawValue: 2))
        #expect(engine.state.desk.view == .normal)
        #expect(engine.state.namePrompt == nil)
    }

    @Test func `a dry-run koko new answers with the id and number it would get and creates nothing`() async throws {
        let engine = await launchedEngine()
        defer { engine.finish() }
        await engine.waitForEffects()
        let (writes, calls, state) = (file.writeCount, windowSystem.calls.count, engine.state)

        let dryRun = await engine.reply(to: creating(isDryRun: true), app: app)
        await engine.waitForEffects()

        let workspace = CommandReply.Workspace(id: 2, number: 2, name: "Mail")
        #expect(dryRun == created(revision: "68444:1", isDryRun: true, workspace: workspace))
        #expect(engine.state.workspaces == state.workspaces)
        #expect(engine.state == state)
        #expect(file.writeCount == writes)
        #expect(windowSystem.calls[calls...].isEmpty)

        let real = await engine.reply(to: creating(), app: app)

        #expect(real == created(revision: "68444:2", workspace: workspace))
    }
}
