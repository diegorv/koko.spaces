import CoreGraphics
import Foundation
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
    private let terminal12 = LiveBinding(pid: 501, processStart: 5_010, windowID: 12)
    private let bootSession = BootSessionID(rawValue: 1)
    private let scheduler = FakeScheduler()
    private let log = CallLog()
    private let file: FakeRuntimeStateFile
    private let windowSystem: FakeWindowSystem
    private let hud = FakeHUD()

    init() {
        file = FakeRuntimeStateFile(log: log)
        windowSystem = FakeWindowSystem(apps: [Self.terminal(title: "~")])
    }

    /// Terminal with windows 11 and 12; 11 has `title`. With `isHidden`, the
    /// owner has hidden Terminal (⌘H).
    private static func terminal(title: String, isHidden: Bool = false) -> ObservedApp {
        ObservedApp(
            bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: 501, processStart: 5_010,
            activationPolicy: .regular, isKoko: false,
            answer: .answered([
                WindowCandidate(
                    role: "AXWindow", subrole: "AXStandardWindow", windowID: 11,
                    frame: Frame(x: 40, y: 60, width: 800, height: 500), isAppHidden: isHidden, title: title),
                WindowCandidate(
                    role: "AXWindow", subrole: "AXStandardWindow", windowID: 12,
                    frame: Frame(x: 600, y: 200, width: 800, height: 500), isAppHidden: isHidden),
            ]))
    }

    private func makeEngine(
        displays: [Display]? = nil, trustSource: FakeTrustSource = FakeTrustSource(initial: true),
        settings: UserSettings = UserSettings(),
        saveSettings: @escaping @MainActor (UserSettings, Set<SettingsField>) async throws -> Void = { _, _ in }
    ) -> Engine {
        Engine(
            displayProvider: FakeDisplayProvider(displays: displays ?? [laptop]), windowSystem: windowSystem,
            runtimeStateFile: file, bootSession: bootSession, trustSource: trustSource,
            nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: hud,
            scheduler: scheduler, pid: 68_444, settings: settings, saveSettings: saveSettings)
    }

    /// A trusted Engine whose loop runs and has handled its launch:
    /// Terminal's windows 11 and 12 are workspace 1, and the revision is
    /// `68444:1`. The caller ends the loop with `finish()`.
    private func launchedEngine(
        displays: [Display]? = nil, trustSource: FakeTrustSource = FakeTrustSource(initial: true),
        settings: UserSettings = UserSettings(),
        saveSettings: @escaping @MainActor (UserSettings, Set<SettingsField>) async throws -> Void = { _, _ in }
    ) async -> Engine {
        let engine = makeEngine(
            displays: displays, trustSource: trustSource, settings: settings, saveSettings: saveSettings)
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

        let reply = await engine.perform(mutation([.appRulesChanged(rules: [])]))

        #expect(engine.state.windows.count == 2)
        #expect(engine.state.windows.values.allSatisfy { $0.parkedTopLeft != nil })
        #expect(reply == changed(false, revision: "68444:2"))
    }

    // MARK: If-revision

    /// What a `newWorkspace` from the launched desk changes: it is shown in
    /// workspace 1's place, which hides 1's windows and zones.
    private let switchedToANewWorkspace = ["displays", "workspaces", "workspace:id:1.windows", "workspace:id:1.zones"]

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

        #expect(
            reply
                == EngineReply(
                    revision: "68444:2",
                    result: .failure(.revisionConflict(current: "68444:2", changed: switchedToANewWorkspace))))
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
        #expect(
            reply
                == EngineReply(
                    revision: "68444:2",
                    result: .failure(.revisionConflict(current: "68444:2", changed: switchedToANewWorkspace))))
    }

    /// Hides Terminal, then shows it again, each seen by an observation.
    private func hideAndShowTerminal(_ engine: Engine) async {
        for isHidden in [true, false] {
            windowSystem.apps = [Self.terminal(title: "~", isHidden: isHidden)]
            engine.send(.observed(await observation()))
        }
    }

    @Test func `a change undone before the request keeps an if-revision that saw the same desk`() async throws {
        let engine = await launchedEngine()
        defer { engine.finish() }
        let revision = try #require(await engine.read { $1 })
        await hideAndShowTerminal(engine)
        let undone = try #require(await engine.read { $1 })

        let reply = await engine.perform(mutation([.newWorkspace], ifRevision: revision))

        #expect(revision == "68444:1")
        #expect(undone == "68444:3")
        #expect(reply == changed(true, revision: "68444:4"))
    }

    @Test func `an if-revision whose desk differs is refused, naming the part that changed`() async throws {
        let engine = await launchedEngine()
        defer { engine.finish() }
        let revision = try #require(await engine.read { $1 })
        var handled: [Event] = []
        windowSystem.apps = [Self.terminal(title: "~", isHidden: true)]
        engine.send(.observed(await observation()))
        _ = await engine.read { _, _ in 0 }
        engine.didHandle = { event, _ in handled.append(event) }

        let reply = await engine.perform(mutation([.newWorkspace], ifRevision: revision))

        #expect(
            reply
                == EngineReply(
                    revision: "68444:2",
                    result: .failure(.revisionConflict(current: "68444:2", changed: ["workspace:id:1.windows"]))))
        #expect(handled == [])
    }

    /// 32 changes, alternating hidden and shown, end on the desk revision 1
    /// saw; the Engine keeps the keys of the last 32 revisions only.
    @Test func `an if-revision from another run, or older than the last 32 revisions, is refused naming nothing`()
        async throws
    {
        let engine = await launchedEngine()
        defer { engine.finish() }
        for _ in 0..<16 { await hideAndShowTerminal(engine) }
        let current = try #require(await engine.read { $1 })
        let unknown = EngineReply<Int>(
            revision: current, result: .failure(.revisionConflict(current: current, changed: nil)))

        let third = await engine.perform(mutation([.newWorkspace], ifRevision: "68444:3", isDryRun: true))
        let first = await engine.perform(mutation([.newWorkspace], ifRevision: "68444:1"))
        let otherRun = await engine.perform(mutation([.newWorkspace], ifRevision: "501:33"))
        let malformed = await engine.perform(mutation([.newWorkspace], ifRevision: "68444:+33"))

        #expect(current == "68444:33")
        #expect(third == changed(true, revision: "68444:33"))
        #expect(first == unknown)
        #expect(otherRun == unknown)
        #expect(malformed == unknown)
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

    @Test func `templates answers untrusted and before launch, and shutting_down after finish`() async {
        let engine = makeEngine(trustSource: FakeTrustSource(initial: false))
        engine.start()

        let listed = await engine.reply(to: .templates, app: "0.4.0 (57)")

        #expect(
            listed
                == CommandReply(
                    app: "0.4.0 (57)",
                    outcome: .templates(BuiltInTemplates.all.map { .init($0, isBuiltIn: true) })))

        engine.finish()
        let finished = await engine.reply(to: .templates, app: "0.4.0 (57)")

        #expect(finished == .shuttingDown(app: "0.4.0 (57)"))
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
        changed: Bool, revision: String, display: DisplayID, isDryRun: Bool = false, isFocusOnly: Bool = false,
        acted: CommandReply.Acted
    ) -> CommandReply {
        CommandReply(
            app: app,
            outcome: .mutation(
                .init(
                    changed: changed, revision: revision, isDryRun: isDryRun, isFocusOnly: isFocusOnly,
                    display: display.key, messages: [], workspace: nil, acted: acted)))
    }

    /// The `acted` naming "Workspace `number`", whose id is its number, with
    /// `window` and `variant` when given.
    private func on(
        workspace number: Int, window: CommandReply.Window? = nil, variant: CommandReply.Variant? = nil
    ) -> CommandReply.Acted {
        CommandReply.Acted(
            workspace: CommandReply.Workspace(id: number, number: number, name: "Workspace \(number)"), window: window,
            variant: variant)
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

        #expect(
            reply
                == switched(
                    changed: true, revision: "68444:4", display: OwnerDisplays.macBookID, acted: on(workspace: 3)))
        #expect(Array(log.calls[start...]) == [.stateWritten, .replied])
        #expect(engine.state.desk.shown[OwnerDisplays.macBookID] == WorkspaceID(rawValue: 3))
        #expect(CommandTransportResult.reply(reply).exitStatus == 0)
    }

    @Test func `a switch to the workspace the display already shows is ok and unchanged`() async throws {
        let engine = try await arrangementAWithAHiddenWorkspace()
        defer { engine.finish() }
        let shown = engine.state.desk.shown

        let reply = await engine.reply(to: switching("1"), app: app)

        #expect(
            reply
                == switched(
                    changed: false, revision: "68444:3", display: OwnerDisplays.macBookID, acted: on(workspace: 1)))
        #expect(engine.state.desk.shown == shown)
        #expect(CommandTransportResult.reply(reply).exitStatus == 0)
    }

    /// The refusal of a switch of the MacBook to Workspace 2, which the
    /// AW2724HF shows; arrangement A's displays have no names, so their keys
    /// name them.
    private func shownOnTheAW(revision: String) -> CommandReply {
        let (macBook, external) = (OwnerDisplays.macBookID.key, OwnerDisplays.externalID.key)
        return CommandReply(
            app: app,
            outcome: .failure(
                .init(
                    code: .refused,
                    message:
                        "Workspace 2 is shown on \(external); use koko move-workspace or koko swap to bring it to \(macBook), or koko focus-display '\(external)' to go there",
                    choices: []),
                revision: revision))
    }

    @Test(.timeLimit(.minutes(1)), arguments: [false, true])
    func `a switch to a workspace the other display shows is refused and handles nothing`(isDryRun: Bool)
        async throws
    {
        let engine = try await arrangementAWithAHiddenWorkspace()
        defer { engine.finish() }
        let (writes, calls, state) = (file.writeCount, windowSystem.calls, engine.state)

        let reply = await engine.reply(to: switching("2", display: "main", isDryRun: isDryRun), app: app)
        await engine.waitForEffects()

        #expect(reply == shownOnTheAW(revision: "68444:3"))
        #expect(engine.state == state)
        #expect(engine.state.focusedDisplay == OwnerDisplays.macBookID)
        #expect(windowSystem.calls == calls)
        #expect(file.writeCount == writes)
        #expect(CommandTransportResult.reply(reply).exitStatus == 4)
    }

    /// A CLI command that would move windows, as sent during show all.
    enum MoveRequest: CaseIterable, Sendable {
        case `switch`, moveWorkspace, swap, send, sendWindow, new, delete, template, variant, variantDeleteActive,
            zone, zoneWindow

        func request(isDryRun: Bool) -> CommandRequest {
            switch self {
            case .switch: .switch(workspace: "3", display: nil, isDryRun: isDryRun, ifRevision: nil)
            case .moveWorkspace: .moveWorkspace(workspace: "3", display: "main", isDryRun: isDryRun, ifRevision: nil)
            case .swap: .swap(workspace: "2", display: "main", isDryRun: isDryRun, ifRevision: nil)
            case .send: .send(workspace: "3", isDryRun: isDryRun, ifRevision: nil)
            case .sendWindow: .send(workspace: "3", window: 1, isDryRun: isDryRun, ifRevision: nil)
            case .new: .new(name: "Mail", display: nil, isDryRun: isDryRun, ifRevision: nil)
            case .delete: .delete(workspace: "3", into: "1", display: nil, isDryRun: isDryRun, ifRevision: nil)
            case .template: .template(name: "Halves", workspace: "1", isDryRun: isDryRun, ifRevision: nil)
            case .variant: .variant(variant: "1", workspace: "1", isDryRun: isDryRun, ifRevision: nil)
            case .variantDeleteActive:
                .variantDelete(variant: "wide", workspace: "1", isDryRun: isDryRun, ifRevision: nil)
            case .zone: .zone(number: 1, isDryRun: isDryRun, ifRevision: nil)
            case .zoneWindow: .zone(number: 1, window: 1, isDryRun: isDryRun, ifRevision: nil)
            }
        }
    }

    /// The hotkeys still end show all; the CLI refuses instead and sends no
    /// event, so show all stays on and no window moves.
    @Test(.timeLimit(.minutes(1)), arguments: MoveRequest.allCases, [false, true])
    func `a command that would move windows during show all is refused, names the way out and sends no event`(
        _ command: MoveRequest, isDryRun: Bool
    ) async throws {
        let engine = try await arrangementAWithAHiddenWorkspace()
        defer { engine.finish() }
        // Only a workspace with a second variant can delete its active one;
        // variant-add makes the new variant, "wide", the active one.
        let hasSecondVariant = command == .variantDeleteActive
        if hasSecondVariant {
            _ = await engine.reply(
                to: .variantAdd(name: "wide", workspace: "1", isDryRun: false, ifRevision: nil), app: app)
        }
        engine.send(.showAll)
        let revision = try #require(await engine.read { $1 })
        await engine.waitForEffects()
        let (writes, calls, state) = (file.writeCount, windowSystem.calls, engine.state)

        let reply = await engine.reply(to: command.request(isDryRun: isDryRun), app: app)
        await engine.waitForEffects()

        #expect(revision == (hasSecondVariant ? "68444:5" : "68444:4"))
        let workspace1 = engine.state.workspaces.first { $0.id == WorkspaceID(rawValue: 1) }
        #expect(workspace1?.variants.count == (hasSecondVariant ? 2 : 1))
        #expect(
            reply
                == CommandReply(
                    app: app,
                    outcome: .failure(
                        .init(code: .refused, message: "show all is on; run koko show-all --off first", choices: []),
                        revision: revision)))
        #expect(engine.state == state)
        #expect(engine.state.desk.view == .showingAll)
        #expect(windowSystem.calls == calls)
        #expect(file.writeCount == writes)
        #expect(CommandTransportResult.reply(reply).exitStatus == 4)
    }

    @Test func `a dry-run switch moves no window and keeps the revision`() async throws {
        let engine = try await arrangementAWithAHiddenWorkspace()
        defer { engine.finish() }
        let (writes, calls, state) = (file.writeCount, windowSystem.calls, engine.state)

        let reply = await engine.reply(to: switching("3", isDryRun: true), app: app)
        await engine.waitForEffects()

        #expect(
            reply
                == switched(
                    changed: true, revision: "68444:3", display: OwnerDisplays.macBookID, isDryRun: true,
                    acted: on(workspace: 3)))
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

        guard case .failure(let failure, let revision, _) = reply.outcome else {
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
    func `koko zone 1 --window front snaps the front window and answers after the write`() async throws {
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
    func `koko send 2 --window front sends the front window and answers after the write`() async throws {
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

    @Test(.timeLimit(.minutes(1)))
    func `koko zone with a window key restores that window at the zone's frame`() async throws {
        let engine = await launchedEngine()
        defer { engine.finish() }
        engine.send(.activated(pid: 501, focusedWindow: 11))
        let found = await engine.read { state, _ in state.windows.values.first { $0.binding == terminal12 }?.key }
        let key = try #require(found ?? nil)
        await engine.waitForEffects()
        let rightHalf = Frame(x: 756, y: 33, width: 756, height: 949)
        file.holdsWrites = true
        let (writes, start, effects) = (file.writeCount, log.calls.count, windowSystem.calls.count)

        let replying = Task {
            let reply = await engine.reply(
                to: .zone(number: 2, window: key.rawValue, isDryRun: false, ifRevision: nil), app: app)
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
        #expect(mutation.display == laptop.id.key)
        #expect(!mutation.isDryRun && !mutation.isFocusOnly)
        #expect(mutation.messages == [])
        #expect(mutation.acted.variant == nil)
        #expect(engine.state.workspaces.first?.arrangements[engine.state.currentConfiguration]?.seats == [:])
        #expect(Array(log.calls[start...]) == [.stateWritten, .replied])
        #expect(Array(windowSystem.calls[effects...]) == [.restore(terminal12, rightHalf)])
        #expect(windowSystem.frame(of: 12) == rightHalf)
        #expect(engine.state.focusedWindow == engine.state.windows.values.first { $0.binding == terminal11 }?.key)
    }

    @Test(.timeLimit(.minutes(1)))
    func `koko zone with a window key and --seat places the window, seats its app and names the variant`()
        async throws
    {
        let engine = await launchedEngine()
        defer { engine.finish() }
        engine.send(.activated(pid: 501, focusedWindow: 11))
        let found = await engine.read { state, _ in state.windows.values.first { $0.binding == terminal12 }?.key }
        let key = try #require(found ?? nil)
        await engine.waitForEffects()
        let rightHalf = Frame(x: 756, y: 33, width: 756, height: 949)
        let effects = windowSystem.calls.count

        let reply = await engine.reply(
            to: .zone(number: 2, window: key.rawValue, seats: true, isDryRun: false, ifRevision: nil), app: app)
        await engine.waitForEffects()

        guard case .mutation(let mutation) = reply.outcome else {
            Issue.record("not a mutation reply: \(reply)")
            return
        }
        #expect(mutation.changed)
        #expect(mutation.messages == [])
        #expect(
            mutation.acted
                == on(
                    workspace: 1, window: CommandReply.Window(key: key.rawValue, app: "com.apple.Terminal"),
                    variant: CommandReply.Variant(number: 1, name: "Variant 1")))
        #expect(Array(windowSystem.calls[effects...]) == [.restore(terminal12, rightHalf)])
        let arrangement = try #require(engine.state.workspaces.first?.arrangements[engine.state.currentConfiguration])
        let zone = try #require(arrangement.zoneLayout?.zones[1].id)
        #expect(arrangement.seats == [zone: [BundleID(rawValue: "com.apple.Terminal")]])
    }

    @Test(.timeLimit(.minutes(1)))
    func `koko send with a window key to a hidden workspace parks it and answers display null`() async throws {
        let engine = await launchedEngine()
        defer { engine.finish() }
        engine.send(.newWorkspace)
        engine.send(.switchTo(WorkspaceID(rawValue: 1)))
        engine.send(.activated(pid: 501, focusedWindow: 11))
        let found = await engine.read { state, _ in state.windows.values.first { $0.binding == terminal12 }?.key }
        let key = try #require(found ?? nil)
        await engine.waitForEffects()
        let effects = windowSystem.calls.count

        let reply = await engine.reply(
            to: .send(workspace: "2", window: key.rawValue, isDryRun: false, ifRevision: nil), app: app)
        await engine.waitForEffects()

        guard case .mutation(let mutation) = reply.outcome else {
            Issue.record("not a mutation reply: \(reply)")
            return
        }
        #expect(mutation.changed)
        #expect(mutation.display == nil)
        let calls = Array(windowSystem.calls[effects...])
        #expect(calls.count == 1)
        #expect(calls.allSatisfy { if case .park(terminal12, _) = $0 { true } else { false } })
        #expect(
            engine.state.workspaces.first { $0.id == WorkspaceID(rawValue: 2) }?.members.values.map(\.window) == [key])
    }

    @Test(.timeLimit(.minutes(1)), arguments: [false, true])
    func `koko send to a workspace another display shows says the window moved there, dry run too`(isDryRun: Bool)
        async throws
    {
        let engine = try await swapEngine()
        defer { engine.finish() }
        let found = await engine.read { state, _ in state.windows.values.first { $0.binding == terminal11 }?.key }
        let key = try #require(found ?? nil)
        let before = try #require(await engine.read { $1 })
        let count = try #require(before.split(separator: ":").last.flatMap { Int($0) })
        let calls = windowSystem.calls.count

        let moved = "com.apple.Terminal moved to AW2724HF"

        let byKey = await engine.reply(
            to: .send(workspace: "2", window: key.rawValue, isDryRun: isDryRun, ifRevision: nil), app: app)
        await engine.waitForEffects()

        let terminal = CommandReply.Window(key: key.rawValue, app: "com.apple.Terminal")
        #expect(
            byKey
                == CommandReply(
                    app: app,
                    outcome: .mutation(
                        .init(
                            changed: true, revision: isDryRun ? before : "68444:\(count + 1)", isDryRun: isDryRun,
                            isFocusOnly: false, display: OwnerDisplays.externalID.key,
                            messages: [moved], workspace: nil, acted: on(workspace: 2, window: terminal)))))
        #expect(windowSystem.calls.count == calls + (isDryRun ? 0 : 1))
        // The rule's announce, which the HUD shows for a real run only.
        #expect(hud.announcements.filter { $0 == moved }.count == (isDryRun ? 0 : 1))
        guard isDryRun else { return }

        let front = await engine.reply(to: .send(workspace: "2", isDryRun: true, ifRevision: nil), app: app)

        guard case .mutation(let mutation) = front.outcome else {
            Issue.record("not a mutation reply: \(front)")
            return
        }
        #expect(mutation.messages == [moved])
        #expect(mutation.acted == on(workspace: 2, window: terminal))
    }

    @Test(.timeLimit(.minutes(1)), arguments: [false, true])
    func `koko send into a seat on another display says where it moved and that the seat placed it, dry run too`(
        isDryRun: Bool
    ) async throws {
        let engine = try await swapEngine()
        defer { engine.finish() }
        engine.send(
            .seatApp(BundleID(rawValue: "com.apple.Terminal"), zone: 2, variant: 0, in: WorkspaceID(rawValue: 2)))
        let found = await engine.read { state, _ in state.windows.values.first { $0.binding == terminal11 }?.key }
        let key = try #require(found ?? nil)
        await engine.waitForEffects()
        let said = [
            "com.apple.Terminal moved to AW2724HF", "com.apple.Terminal went to zone 2 (seat) of Workspace 2",
        ]

        let byKey = await engine.reply(
            to: .send(workspace: "2", window: key.rawValue, isDryRun: isDryRun, ifRevision: nil), app: app)
        await engine.waitForEffects()

        guard case .mutation(let mutation) = byKey.outcome else {
            Issue.record("not a mutation reply: \(byKey)")
            return
        }
        #expect(mutation.messages == said)
        guard isDryRun else { return }

        let front = await engine.reply(to: .send(workspace: "2", isDryRun: true, ifRevision: nil), app: app)

        guard case .mutation(let mutation) = front.outcome else {
            Issue.record("not a mutation reply: \(front)")
            return
        }
        #expect(mutation.messages == said)
    }

    // MARK: koko focus

    /// The reply `koko focus` gives for a window on the laptop.
    private func focused(_ key: WindowKey, revision: String, isDryRun: Bool = false) -> CommandReply {
        CommandReply(
            app: app,
            outcome: .mutation(
                .init(
                    changed: false, revision: revision, isDryRun: isDryRun, isFocusOnly: true,
                    display: laptop.id.key, messages: [], workspace: nil,
                    acted: CommandReply.Acted(
                        window: CommandReply.Window(key: key.rawValue, app: "com.apple.Terminal")),
                    ended: [])))
    }

    /// A launched Engine with window 12 focused, and window 11's key.
    private func focusingEngine() async throws -> (Engine, WindowKey) {
        let engine = await launchedEngine()
        engine.send(.activated(pid: 501, focusedWindow: 12))
        let found = await engine.read { state, _ in state.windows.values.first { $0.binding == terminal11 }?.key }
        let key = try #require(found ?? nil)
        await engine.waitForEffects()
        return (engine, key)
    }

    @Test(.timeLimit(.minutes(1)))
    func `koko focus calls the window system's focus and replies focusOnly with the window's display`() async throws {
        let (engine, key) = try await focusingEngine()
        defer { engine.finish() }
        let before = try #require(await engine.read { _, revision in revision })
        let (writes, effects) = (file.writeCount, windowSystem.calls.count)

        let reply = await engine.reply(to: .focus(window: key.rawValue, isDryRun: false, ifRevision: nil), app: app)
        await engine.waitForEffects()

        #expect(reply == focused(key, revision: before))
        #expect(Array(windowSystem.calls[effects...]) == [.focus(terminal11)])
        #expect(file.writeCount == writes)
    }

    @Test(.timeLimit(.minutes(1)))
    func `a dry-run koko focus calls nothing and replies as the real run would`() async throws {
        let (engine, key) = try await focusingEngine()
        defer { engine.finish() }
        let before = try #require(await engine.read { _, revision in revision })
        let effects = windowSystem.calls.count

        let reply = await engine.reply(to: .focus(window: key.rawValue, isDryRun: true, ifRevision: nil), app: app)
        await engine.waitForEffects()

        #expect(reply == focused(key, revision: before, isDryRun: true))
        #expect(windowSystem.calls.count == effects)
    }

    @Test(.timeLimit(.minutes(1)))
    func `koko focus on a window of a hidden workspace is refused and calls nothing`() async throws {
        let engine = await launchedEngine()
        defer { engine.finish() }
        engine.send(.newWorkspace)
        engine.send(.switchTo(WorkspaceID(rawValue: 1)))
        engine.send(.activated(pid: 501, focusedWindow: 11))
        let found = await engine.read { state, _ in state.windows.values.first { $0.binding == terminal12 }?.key }
        let key = try #require(found ?? nil)
        engine.send(.sendWindow(key, to: WorkspaceID(rawValue: 2)))
        let before = try #require(await engine.read { _, revision in revision })
        await engine.waitForEffects()
        let effects = windowSystem.calls.count

        let reply = await engine.reply(to: .focus(window: key.rawValue, isDryRun: false, ifRevision: nil), app: app)
        await engine.waitForEffects()

        #expect(
            reply
                == CommandReply(
                    app: app,
                    outcome: .failure(
                        .init(
                            code: .refused,
                            message: "window \(key.rawValue) is not shown; switch to its workspace first",
                            choices: []),
                        revision: before)))
        #expect(windowSystem.calls.count == effects)
        #expect(CommandTransportResult.reply(reply).exitStatus == 4)
    }

    // MARK: koko move-workspace and koko swap

    private let textEdit21 = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)

    private func movingWorkspace(_ workspace: String, to display: String, isDryRun: Bool = false) -> CommandRequest {
        .moveWorkspace(workspace: workspace, display: display, isDryRun: isDryRun, ifRevision: nil)
    }

    private func swapping(_ workspace: String, to display: String, isDryRun: Bool = false) -> CommandRequest {
        .swap(workspace: workspace, display: display, isDryRun: isDryRun, ifRevision: nil)
    }

    /// Arrangement A with the names macOS gives the two displays.
    private static let namedA = OwnerDisplays.arrangementA.map { display in
        var display = display
        display.name = display.isMain ? "Built-in Retina Display" : "AW2724HF"
        return display
    }

    /// Arrangement A, named, launched as `EngineHotkeyTests`' ⌃⌥⌘⇧→ case
    /// builds it: Terminal's window 11 on the MacBook, active, so the
    /// MacBook is the focused display, and TextEdit's window 21 on the
    /// AW2724HF; the launch shows Workspace 1 on the MacBook and Workspace 2
    /// on the AW2724HF.
    private func swapEngine() async throws -> Engine {
        windowSystem.apps = [
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: 501, processStart: 5_010,
                activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 11, frame: terminalFrame)
                ])),
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.TextEdit"), pid: 502, processStart: 5_020,
                activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(
                        role: "AXWindow", subrole: "AXStandardWindow", windowID: 21,
                        frame: Frame(x: -100, y: -900, width: 800, height: 500))
                ])),
        ]
        let engine = await launchedEngine(displays: Self.namedA)
        engine.send(.activated(pid: 501, focusedWindow: 11))
        let state = try #require(await engine.read { state, _ in state })
        await engine.waitForEffects()
        #expect(
            state.desk.shown == [
                OwnerDisplays.macBookID: WorkspaceID(rawValue: 1),
                OwnerDisplays.externalID: WorkspaceID(rawValue: 2),
            ])
        #expect(state.targetDisplay == OwnerDisplays.macBookID)
        return engine
    }

    /// The reply of the move of Workspace 2 to the MacBook: the AW2724HF
    /// then shows Workspace 3, minted.
    private func movedTwoToTheMacBook(revision: String, isDryRun: Bool = false) -> CommandReply {
        CommandReply(
            app: app,
            outcome: .mutation(
                .init(
                    changed: true, revision: revision, isDryRun: isDryRun, isFocusOnly: false,
                    display: OwnerDisplays.macBookID.key, messages: ["AW2724HF now shows Workspace 3 (new)"],
                    workspace: CommandReply.Workspace(id: 3, number: 3, name: "Workspace 3"), acted: on(workspace: 2))))
    }

    @Test(.timeLimit(.minutes(1)))
    func
        `koko move-workspace of a workspace the AW shows puts it on the MacBook, hides the MacBook's, mints one for the AW and says so after the write`()
        async throws
    {
        let engine = try await swapEngine()
        defer { engine.finish() }
        let before = try #require(await engine.read { $1 })
        let count = try #require(before.split(separator: ":").last.flatMap { Int($0) })
        let macBook = Self.namedA[0]
        file.holdsWrites = true
        let (writes, start, calls) = (file.writeCount, log.calls.count, windowSystem.calls.count)

        let replying = Task {
            let reply = await engine.reply(to: movingWorkspace("2", to: "main"), app: app)
            log.record(.replied)
            return reply
        }
        await yield { file.writeCount > writes }
        await yield { log.calls.contains(.replied) }
        #expect(!log.calls.contains(.replied))
        file.release()
        let reply = await replying.value
        await engine.waitForEffects()

        #expect(reply == movedTwoToTheMacBook(revision: "68444:\(count + 1)"))
        #expect(Array(log.calls[start...]) == [.stateWritten, .replied])
        #expect(
            engine.state.desk.shown == [
                macBook.id: WorkspaceID(rawValue: 2), OwnerDisplays.externalID: WorkspaceID(rawValue: 3),
            ])
        #expect(engine.state.desk.previous[macBook.id] == WorkspaceID(rawValue: 1))
        #expect(macBook.frame.rect.contains(try #require(windowSystem.frame(of: 21)).center))
        #expect(
            windowSystem.calls[calls...].contains {
                if case .park(let binding, _) = $0 { binding == terminal11 } else { false }
            })
        #expect(
            windowSystem.calls[calls...].filter { if case .focus = $0 { true } else { false } } == [.focus(textEdit21)])
        #expect(CommandTransportResult.reply(reply).exitStatus == 0)
    }

    @Test(.timeLimit(.minutes(1)))
    func `a dry-run move-workspace replies as the move would, with its message and new workspace, and moves nothing`()
        async throws
    {
        let engine = try await swapEngine()
        defer { engine.finish() }
        let before = try #require(await engine.read { $1 })
        let (writes, calls, state) = (file.writeCount, windowSystem.calls, engine.state)

        let reply = await engine.reply(to: movingWorkspace("2", to: "main", isDryRun: true), app: app)
        await engine.waitForEffects()

        #expect(reply == movedTwoToTheMacBook(revision: before, isDryRun: true))
        #expect(file.writeCount == writes)
        #expect(windowSystem.calls == calls)
        #expect(engine.state == state)
        #expect(await engine.read { $1 } == before)
    }

    @Test(.timeLimit(.minutes(1)))
    func `koko swap swaps the two displays' workspaces after the write and replies with the destination`()
        async throws
    {
        let engine = try await swapEngine()
        defer { engine.finish() }
        let before = try #require(await engine.read { $1 })
        let count = try #require(before.split(separator: ":").last.flatMap { Int($0) })
        let (macBook, external) = (Self.namedA[0], Self.namedA[1])
        file.holdsWrites = true
        let (writes, start, calls) = (file.writeCount, log.calls.count, windowSystem.calls.count)

        let replying = Task {
            let reply = await engine.reply(to: swapping("2", to: "main"), app: app)
            log.record(.replied)
            return reply
        }
        await yield { file.writeCount > writes }
        await yield { log.calls.contains(.replied) }
        #expect(!log.calls.contains(.replied))
        file.release()
        let reply = await replying.value
        await engine.waitForEffects()

        #expect(
            reply
                == mutated(changed: true, revision: "68444:\(count + 1)", display: macBook.id, acted: on(workspace: 2)))
        #expect(Array(log.calls[start...]) == [.stateWritten, .replied])
        #expect(
            engine.state.desk.shown == [macBook.id: WorkspaceID(rawValue: 2), external.id: WorkspaceID(rawValue: 1)])
        #expect(macBook.frame.rect.contains(try #require(windowSystem.frame(of: 21)).center))
        #expect(external.frame.rect.contains(try #require(windowSystem.frame(of: 11)).center))
        // Each app's calls run in its own lane, so Terminal's restore may
        // land after TextEdit's focus; within TextEdit's lane the focus is last.
        let textEditCalls = windowSystem.calls[calls...].filter {
            switch $0 {
            case .restore(let binding, _), .park(let binding, _), .focus(let binding): binding == textEdit21
            case .activateKoko: false
            }
        }
        #expect(textEditCalls.count == 2)
        #expect(textEditCalls.last == .focus(textEdit21))
        #expect(
            windowSystem.calls[calls...].filter { if case .focus = $0 { true } else { false } } == [.focus(textEdit21)])
        #expect(CommandTransportResult.reply(reply).exitStatus == 0)
    }

    @Test(.timeLimit(.minutes(1)))
    func `a dry-run swap replies changed true and moves nothing`() async throws {
        let engine = try await swapEngine()
        defer { engine.finish() }
        let before = try #require(await engine.read { $1 })
        let (writes, calls, state) = (file.writeCount, windowSystem.calls, engine.state)

        let reply = await engine.reply(to: swapping("2", to: "main", isDryRun: true), app: app)
        await engine.waitForEffects()

        #expect(
            reply
                == mutated(
                    changed: true, revision: before, display: OwnerDisplays.macBookID, isDryRun: true,
                    acted: on(workspace: 2)))
        #expect(file.writeCount == writes)
        #expect(windowSystem.calls == calls)
        #expect(engine.state == state)
        #expect(await engine.read { $1 } == before)
    }

    @Test(.timeLimit(.minutes(1)), arguments: [false, true])
    func `koko swap of the workspace the display already shows replies changed false`(isDryRun: Bool) async throws {
        let engine = try await swapEngine()
        defer { engine.finish() }
        let before = try #require(await engine.read { $1 })
        let calls = windowSystem.calls

        let reply = await engine.reply(to: swapping("1", to: "main", isDryRun: isDryRun), app: app)
        await engine.waitForEffects()

        #expect(
            reply
                == mutated(
                    changed: false, revision: before, display: OwnerDisplays.macBookID, isDryRun: isDryRun,
                    acted: on(workspace: 1)))
        #expect(windowSystem.calls == calls)
    }

    @Test(.timeLimit(.minutes(1)), arguments: [false, true])
    func `koko swap of a hidden workspace is refused and names move-workspace`(isDryRun: Bool) async throws {
        let engine = try await swapEngine()
        defer { engine.finish() }
        engine.send(.createWorkspace(name: "Mail", display: OwnerDisplays.macBookID))
        engine.send(.switchTo(WorkspaceID(rawValue: 1), display: OwnerDisplays.macBookID))
        let before = try #require(await engine.read { $1 })
        await engine.waitForEffects()
        let (calls, state) = (windowSystem.calls, engine.state)

        let reply = await engine.reply(to: swapping("3", to: "2", isDryRun: isDryRun), app: app)
        await engine.waitForEffects()

        #expect(
            reply
                == CommandReply(
                    app: app,
                    outcome: .failure(
                        .init(
                            code: .refused,
                            message: "workspace Mail is not shown on any display; use koko move-workspace",
                            choices: []),
                        revision: before)))
        #expect(windowSystem.calls == calls)
        #expect(engine.state == state)
        #expect(CommandTransportResult.reply(reply).exitStatus == 4)
    }

    // MARK: koko focus-display

    /// The reply `koko focus-display` gives for the AW2724HF.
    private func focusedTheAW(revision: String, isDryRun: Bool = false) -> CommandReply {
        CommandReply(
            app: app,
            outcome: .mutation(
                .init(
                    changed: false, revision: revision, isDryRun: isDryRun, isFocusOnly: true,
                    display: OwnerDisplays.externalID.key, messages: [], workspace: nil, acted: CommandReply.Acted())))
    }

    @Test(.timeLimit(.minutes(1)))
    func `koko focus-display focuses that display's front window, moves none and replies focusOnly with it`()
        async throws
    {
        let engine = try await swapEngine()
        defer { engine.finish() }
        let before = try #require(await engine.read { $1 })
        let (shown, calls) = (engine.state.desk.shown, windowSystem.calls.count)

        let reply = await engine.reply(
            to: .focusDisplay(display: OwnerDisplays.externalID.key, isDryRun: false, ifRevision: before), app: app)
        await engine.waitForEffects()

        #expect(reply == focusedTheAW(revision: before))
        #expect(Array(windowSystem.calls[calls...]) == [.focus(textEdit21)])
        #expect(engine.state.focusedDisplay == OwnerDisplays.externalID)
        #expect(engine.state.desk.shown == shown)
        #expect(CommandTransportResult.reply(reply).exitStatus == 0)
    }

    @Test(.timeLimit(.minutes(1)))
    func `a dry-run koko focus-display calls nothing and replies as the real run would`() async throws {
        let engine = try await swapEngine()
        defer { engine.finish() }
        let before = try #require(await engine.read { $1 })
        let (calls, state) = (windowSystem.calls, engine.state)

        let reply = await engine.reply(to: .focusDisplay(display: "2", isDryRun: true, ifRevision: nil), app: app)
        await engine.waitForEffects()

        #expect(reply == focusedTheAW(revision: before, isDryRun: true))
        #expect(windowSystem.calls == calls)
        #expect(engine.state == state)
    }

    @Test(.timeLimit(.minutes(1)))
    func `koko focus-display during show all keeps show all and moves no window`() async throws {
        let engine = try await swapEngine()
        defer { engine.finish() }
        engine.send(.showAll)
        let before = try #require(await engine.read { $1 })
        await engine.waitForEffects()
        let calls = windowSystem.calls.count

        let reply = await engine.reply(to: .focusDisplay(display: "2", isDryRun: false, ifRevision: nil), app: app)
        await engine.waitForEffects()

        #expect(reply == focusedTheAW(revision: before))
        #expect(engine.state.desk.view == .showingAll)
        #expect(Array(windowSystem.calls[calls...]) == [.focus(textEdit21)])
    }

    @Test(.timeLimit(.minutes(1)))
    func `koko focus-display of a display that is not connected is no such display with the choices`()
        async throws
    {
        let engine = try await swapEngine()
        defer { engine.finish() }
        let before = try #require(await engine.read { $1 })
        let (calls, state) = (windowSystem.calls, engine.state)

        let reply = await engine.reply(to: .focusDisplay(display: "GONE#0", isDryRun: false, ifRevision: nil), app: app)
        await engine.waitForEffects()

        #expect(
            reply
                == CommandReply(
                    app: app,
                    outcome: .failure(
                        .init(
                            code: .noSuchDisplay, message: "No display GONE#0",
                            choices: [OwnerDisplays.macBookID.key, OwnerDisplays.externalID.key]),
                        revision: before)))
        #expect(windowSystem.calls == calls)
        #expect(engine.state == state)
        #expect(CommandTransportResult.reply(reply).exitStatus == 3)
    }

    // MARK: koko rename, delete and show-all

    /// The reply of a command that changed the desk, or would have.
    private func mutated(
        changed: Bool, revision: String, display: DisplayID?, isDryRun: Bool = false, messages: [String] = [],
        acted: CommandReply.Acted = CommandReply.Acted(), ended: [String] = []
    ) -> CommandReply {
        CommandReply(
            app: app,
            outcome: .mutation(
                .init(
                    changed: changed, revision: revision, isDryRun: isDryRun, isFocusOnly: false,
                    display: display?.key, messages: messages, workspace: nil, acted: acted, ended: ended)))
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
    func `koko delete moves the windows into the workspace --into names and answers after the write`() async throws {
        let engine = try await arrangementAWithAHiddenWorkspace()
        defer { engine.finish() }
        let (workspace1, workspace2, workspace3) = (
            WorkspaceID(rawValue: 1), WorkspaceID(rawValue: 2), WorkspaceID(rawValue: 3)
        )
        let before = engine.state
        // The MacBook switches to Workspace 3, its delete destination; the windows go to 2, on the AW2724HF.
        #expect(before.deleteDestination(of: workspace1, on: OwnerDisplays.macBookID) == workspace3)
        let members = try #require(before.workspaces.first { $0.id == workspace1 }).members
        #expect(members.count == 2)
        let (dryWrites, dryCalls) = (file.writeCount, windowSystem.calls)
        let line = "2 windows moved to Workspace 2"

        // The dry run first: it must leave the desk as a fresh engine's.
        let dryRun = await engine.reply(to: deleting("1", into: "2", isDryRun: true), app: app)
        await engine.waitForEffects()

        #expect(
            dryRun
                == mutated(
                    changed: true, revision: "68444:3", display: OwnerDisplays.macBookID, isDryRun: true,
                    messages: [line], acted: on(workspace: 1)))
        #expect(engine.state == before)
        #expect(file.writeCount == dryWrites)
        #expect(windowSystem.calls == dryCalls)

        file.holdsWrites = true
        let (writes, start) = (file.writeCount, log.calls.count)
        let replying = Task {
            let reply = await engine.reply(to: deleting("1", into: "2"), app: app)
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
                    changed: true, revision: "68444:4", display: OwnerDisplays.macBookID, messages: [line],
                    acted: on(workspace: 1)))
        #expect(Array(log.calls[start...]) == [.stateWritten, .replied])
        let state = engine.state
        #expect(!state.workspaces.contains { $0.id == workspace1 })
        #expect(
            state.desk.shown == [OwnerDisplays.macBookID: workspace3, OwnerDisplays.externalID: workspace2])
        let destination = try #require(state.workspaces.first { $0.id == workspace2 })
        let placements = destination.arrangements[state.currentConfiguration]?.placements ?? [:]
        for (id, member) in members {
            #expect(destination.members[id] == member)
            #expect(placements[id].map { if case .free = $0 { true } else { false } } == true)
            let window = try #require(member.window.flatMap { state.windows[$0] })
            #expect(window.display == OwnerDisplays.externalID)
        }
    }

    @Test
    func
        `koko show-all restores every parked window, a second show-all changes nothing, and --off ends it once`()
        async throws
    {
        let engine = await launchedEngine()
        defer { engine.finish() }
        // `koko new`, not ⌃⌥⌘N: show all is refused while building.
        engine.send(.createWorkspace(name: nil, display: nil))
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

        let dryOff = await engine.reply(to: .showAll(off: true, isDryRun: true, ifRevision: nil), app: app)
        await engine.waitForEffects()

        #expect(
            dryOff == mutated(changed: true, revision: "68444:3", display: nil, isDryRun: true, ended: ["showAll"]))
        #expect(windowSystem.calls.count == afterFirst)

        let off = await engine.reply(to: .showAll(off: true, isDryRun: false, ifRevision: nil), app: app)
        await engine.waitForEffects()

        #expect(off == mutated(changed: true, revision: "68444:4", display: nil, ended: ["showAll"]))
        #expect(await engine.readModel()?.showingAll == false)
        let parked = moves(windowSystem.calls[afterFirst...]).map { call -> LiveBinding? in
            if case .park(let binding, _) = call { binding } else { nil }
        }
        #expect(parked == [terminal11, terminal12])

        let afterOff = windowSystem.calls.count
        let again = await engine.reply(to: .showAll(off: true, isDryRun: false, ifRevision: nil), app: app)
        await engine.waitForEffects()

        #expect(again == mutated(changed: false, revision: "68444:4", display: nil))
        #expect(windowSystem.calls.count == afterOff)
    }

    @Test func `koko rename to the name it has answers changed false`() async throws {
        let engine = await launchedEngine()
        defer { engine.finish() }
        let name = try #require(engine.state.workspaces.first?.name)

        let same = await engine.reply(
            to: .rename(workspace: "1", name: name, isDryRun: false, ifRevision: nil), app: app)
        let renamed = await engine.reply(
            to: .rename(workspace: "1", name: " Deep work ", isDryRun: false, ifRevision: nil), app: app)

        // Both name the workspace as it was before the rename.
        #expect(same == mutated(changed: false, revision: "68444:1", display: nil, acted: on(workspace: 1)))
        #expect(renamed == mutated(changed: true, revision: "68444:2", display: nil, acted: on(workspace: 1)))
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
                    messages: [], workspace: workspace, acted: CommandReply.Acted(workspace: workspace))))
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

    // MARK: koko template, variant, save and templates

    private let zoneIDsChanged = "Zone ids changed; read koko state again."
    private let thirds = [
        ZoneRect(0, 0, 1.0 / 3, 1), ZoneRect(1.0 / 3, 0, 1.0 / 3, 1), ZoneRect(2.0 / 3, 0, 1.0 / 3, 1),
    ]

    @Test(.timeLimit(.minutes(1)))
    func `koko template answers with the zone ids changed message`() async throws {
        let engine = await launchedEngine()
        defer { engine.finish() }
        engine.send(.activated(pid: 501, focusedWindow: 11))
        engine.send(.putFrontWindowInZone(2))
        let revision = try #require(await engine.read { $1 })
        await engine.waitForEffects()
        #expect(revision == "68444:2")
        file.holdsWrites = true
        let (writes, start, calls) = (file.writeCount, log.calls.count, windowSystem.calls.count)

        let replying = Task {
            let reply = await engine.reply(
                to: .template(name: "thirds", workspace: "1", isDryRun: false, ifRevision: nil), app: app)
            log.record(.replied)
            return reply
        }
        await yield { file.writeCount > writes }
        await yield { log.calls.contains(.replied) }
        #expect(!log.calls.contains(.replied))
        file.release()
        let reply = await replying.value
        await engine.waitForEffects()

        #expect(
            reply
                == mutated(
                    changed: true, revision: "68444:3", display: laptop.id, messages: [zoneIDsChanged],
                    acted: on(workspace: 1)))
        #expect(Array(log.calls[start...]) == [.stateWritten, .replied])
        #expect(
            moves(windowSystem.calls[calls...]) == [
                .restore(terminal11, Frame(x: 1_008, y: 33, width: 504, height: 949))
            ])
        #expect(engine.state.activeZones(on: laptop.id) == thirds)
        #expect(engine.state.desk.view == .normal)
        #expect(!hud.announcements.contains(zoneIDsChanged))
    }

    @Test(
        .timeLimit(.minutes(1)),
        arguments: [(1, OwnerDisplays.macBookID), (2, OwnerDisplays.externalID), (3, nil)] as [(Int, DisplayID?)])
    func
        `koko template and save reply the workspace named and the display that shows it, none when hidden, dry run included`(
            number: Int, display: DisplayID?
        ) async throws
    {
        let engine = try await arrangementAWithAHiddenWorkspace()
        defer { engine.finish() }
        let template = { (isDryRun: Bool) in
            CommandRequest.template(name: "Thirds", workspace: "\(number)", isDryRun: isDryRun, ifRevision: nil)
        }
        let acted = on(workspace: number)

        let dryRun = await engine.reply(to: template(true), app: app)

        #expect(
            dryRun
                == mutated(
                    changed: true, revision: "68444:3", display: display, isDryRun: true, messages: [zoneIDsChanged],
                    acted: acted))

        let reply = await engine.reply(to: template(false), app: app)
        await engine.waitForEffects()

        let (state, revision) = try #require(await engine.read { ($0, $1) })
        #expect(
            reply
                == mutated(
                    changed: true, revision: revision, display: display, messages: [zoneIDsChanged], acted: acted))
        let named = try #require(state.workspaces.first { $0.id == WorkspaceID(rawValue: number) })
        #expect(named.arrangements[state.currentConfiguration]?.zoneLayout?.zones.map(\.rect) == thirds)
        #expect(
            state.desk.shown == [
                OwnerDisplays.macBookID: WorkspaceID(rawValue: 1), OwnerDisplays.externalID: WorkspaceID(rawValue: 2),
            ])

        let save = await engine.reply(to: saving("Mine", isDryRun: true, workspace: "\(number)"), app: app)

        #expect(save == mutated(changed: true, revision: revision, display: display, isDryRun: true, acted: acted))
    }

    @Test(.timeLimit(.minutes(1)))
    func
        `koko variant gathers nothing, and with --gather it takes a seated app's parked window from a hidden workspace and lists it, dry run included`()
        async throws
    {
        let engine = await launchedEngine()
        defer { engine.finish() }
        let terminal = BundleID(rawValue: "com.apple.Terminal")
        engine.send(.newWorkspace)
        engine.send(.switchTo(WorkspaceID(rawValue: 1)))
        let found = await engine.read { state, _ in
            [terminal11, terminal12].compactMap { binding in state.windows.values.first { $0.binding == binding }?.key }
        }
        let keys = try #require(found)
        for key in keys { engine.send(.sendWindow(key, to: WorkspaceID(rawValue: 2))) }
        engine.send(.seatApp(terminal, zone: 1, variant: 0, in: WorkspaceID(rawValue: 1)))
        let seated = try #require(await engine.read { ($0, $1) })
        await engine.waitForEffects()
        #expect(seated.0.workspaces.first?.members.isEmpty == true)
        #expect(seated.0.workspaces.last?.members.count == 2)
        let acted = on(workspace: 1, variant: CommandReply.Variant(number: 1, name: "Variant 1"))
        let variant = { (gathers: Bool, isDryRun: Bool) in
            CommandRequest.variant(variant: "1", workspace: "1", gathers: gathers, isDryRun: isDryRun, ifRevision: nil)
        }

        let alone = await engine.reply(to: variant(false, false), app: app)

        #expect(
            alone
                == mutated(
                    changed: false, revision: seated.1, display: laptop.id, messages: [zoneIDsChanged], acted: acted))
        #expect(engine.state == seated.0)

        let gathered = "gathered window \(keys[0].rawValue) (com.apple.Terminal) from Workspace 2"
        let dryRun = await engine.reply(to: variant(true, true), app: app)

        #expect(
            dryRun
                == mutated(
                    changed: true, revision: seated.1, display: laptop.id, isDryRun: true,
                    messages: [zoneIDsChanged, gathered], acted: acted))
        #expect(engine.state == seated.0)
        let calls = windowSystem.calls.count

        let reply = await engine.reply(to: variant(true, false), app: app)
        await engine.waitForEffects()

        let revision = try #require(await engine.read { $1 })
        #expect(revision != seated.1)
        #expect(
            reply
                == mutated(
                    changed: true, revision: revision, display: laptop.id, messages: [zoneIDsChanged, gathered],
                    acted: acted))
        #expect(
            moves(windowSystem.calls[calls...]) == [.restore(terminal11, Frame(x: 0, y: 33, width: 756, height: 949))])
        #expect(engine.state.workspaces.first?.members.values.map(\.window) == [keys[0]])
        #expect(!hud.announcements.contains(gathered))
    }

    @Test(.timeLimit(.minutes(1)))
    func `the gather request restores two arriving apps once each at their final accordion frames`() async throws {
        let notes = BundleID(rawValue: "com.apple.Notes")
        let notesBinding = LiveBinding(pid: 601, processStart: 6010, windowID: 21)
        windowSystem.apps.append(
            ObservedApp(
                bundleID: notes, pid: 601, processStart: 6010,
                activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 21, frame: terminalFrame)
                ])))
        let engine = await launchedEngine()
        defer { engine.finish() }
        engine.send(.newWorkspace)
        engine.send(.switchTo(WorkspaceID(rawValue: 1)))
        for w in engine.state.windows.keys { engine.send(.sendWindow(w, to: WorkspaceID(rawValue: 2))) }
        engine.send(.setBuildMode(true))
        let shown = try #require(await engine.read { state, _ in state.workspaces.first })
        let zone = try #require(shown?.arrangements[engine.state.currentConfiguration]?.zoneLayout?.zones.first)
        engine.send(.setAccordion(.horizontal, zone: zone.id, on: laptop.id))
        engine.send(.setAccordionPadding(20))
        for app in [notes, BundleID(rawValue: "com.apple.Terminal")] {
            engine.send(.seatApp(app, zone: 1, variant: 0, in: WorkspaceID(rawValue: 1)))
        }
        _ = await engine.read { _, _ in 0 }
        await engine.waitForEffects()
        let before = windowSystem.calls.count
        _ = await engine.reply(
            to: .variant(variant: "1", workspace: "1", gathers: true, isDryRun: false, ifRevision: nil), app: app)
        await engine.waitForEffects()
        let calls = moves(windowSystem.calls[before...])
        #expect(calls.count == 2)
        #expect(calls.contains(.restore(terminal11, Frame(x: 0, y: 33, width: 736, height: 949))))
        #expect(calls.contains(.restore(notesBinding, Frame(x: 20, y: 33, width: 736, height: 949))))
    }

    @Test(arguments: [Int.min, -1, 0, 3, Int.max], [true, false])
    func `an invalid seat zone returns the variant zones without changing state, files or windows`(
        zone: Int, dryRun: Bool
    ) async throws {
        let saved = SavedSettings()
        let engine = await launchedEngine(saveSettings: { settings, _ in saved.all.append(settings) })
        defer { engine.finish() }
        await engine.settingsWriting?.value
        await engine.waitForEffects()
        let state = engine.state
        let calls = windowSystem.calls
        let writes = file.writeCount
        let saves = saved.all.count
        let seat = CommandRequest.seat(
            app: "com.apple.Notes", zone: zone, variant: nil, workspace: "1",
            isDryRun: dryRun, ifRevision: nil)
        guard case .request(let decoded) = CommandRequest.decode(line: try seat.line()) else {
            Issue.record("seat request did not decode")
            return
        }
        let reply = await engine.reply(to: decoded, app: app)
        guard case .failure(let failure, _, _) = reply.outcome else {
            Issue.record("expected a no-such-zone reply")
            return
        }
        #expect(failure.code == .noSuchZone)
        #expect(failure.choices == ["1", "2"])
        await engine.settingsWriting?.value
        await engine.waitForEffects()
        #expect(engine.state == state)
        #expect(file.writeCount == writes)
        #expect(saved.all.count == saves)
        #expect(windowSystem.calls == calls)
    }

    /// The settings each save was handed, and the fields it was to write, in order.
    @MainActor
    private final class SavedSettings {
        var all: [UserSettings] = []
        var fields: [Set<SettingsField>] = []
    }

    /// Arrangement A launched with `settings`, whose variants give the
    /// AW2724HF's Workspace 2 `externalVariant`, each save recorded in
    /// `saved` from after the launch's own writes on.
    private func savingEngine(
        settings: UserSettings, externalVariant: VariantDefinition, saved: SavedSettings
    ) async -> Engine {
        var settings = settings
        settings.variants = [2: [externalVariant]]
        let engine = await launchedEngine(
            displays: OwnerDisplays.arrangementA, settings: settings,
            saveSettings: { settings, fields in
                saved.all.append(settings)
                saved.fields.append(fields)
            })
        await engine.settingsWriting?.value
        saved.all = []
        saved.fields = []
        return engine
    }

    private func saving(
        _ name: String, overwrite: Bool = false, isDryRun: Bool = false, workspace: String = "2"
    ) -> CommandRequest {
        .save(name: name, overwrite: overwrite, workspace: workspace, isDryRun: isDryRun, ifRevision: nil)
    }

    private func refusedReply(_ message: String, revision: String) -> CommandReply {
        CommandReply(
            app: app,
            outcome: .failure(CommandReply.Failure(code: .refused, message: message, choices: []), revision: revision))
    }

    @Test func `koko save adds the display's zones as a user template and writes the settings`() async throws {
        let saved = SavedSettings()
        let engine = await savingEngine(
            settings: UserSettings(), externalVariant: VariantDefinition(name: "Variant 1", zones: thirds),
            saved: saved)
        defer { engine.finish() }
        let (revision, state) = try #require(await engine.read { ($1, $0) })
        #expect(state.desk.view == .normal)
        #expect(state.activeZones(on: OwnerDisplays.externalID) == thirds)

        let dryRun = await engine.reply(to: saving("Wide", isDryRun: true), app: app)
        await engine.settingsWriting?.value

        #expect(
            dryRun
                == mutated(
                    changed: true, revision: revision, display: OwnerDisplays.externalID, isDryRun: true,
                    acted: on(workspace: 2)))
        #expect(engine.settings.templates == [])
        #expect(saved.fields == [])

        let reply = await engine.reply(to: saving(" Wide "), app: app)
        await engine.settingsWriting?.value

        let wide = Template(name: "Wide", zones: thirds)
        #expect(
            reply
                == mutated(
                    changed: true, revision: revision, display: OwnerDisplays.externalID, acted: on(workspace: 2)))
        #expect(engine.settings.templates == [wide])
        #expect(saved.fields == [[.templates]])
        #expect(saved.all.map(\.templates) == [[wide]])
        #expect(engine.state == state)

        let listed = await engine.reply(to: .templates, app: app)
        #expect(
            listed
                == CommandReply(
                    app: app,
                    outcome: .templates(
                        BuiltInTemplates.all.map { .init($0, isBuiltIn: true) } + [.init(wide, isBuiltIn: false)])))
    }

    @Test func `koko save with a taken name or no zones is refused and writes nothing`() async throws {
        let saved = SavedSettings()
        let reading = Template(name: "Reading", zones: [ZoneRect(0.2, 0, 0.6, 1)])
        let engine = await savingEngine(
            settings: UserSettings(templates: [reading]),
            externalVariant: VariantDefinition(name: "Variant 1", zones: []), saved: saved)
        defer { engine.finish() }
        let revision = try #require(await engine.read { $1 })
        #expect(engine.state.activeZones(on: OwnerDisplays.externalID) == nil)

        let halves = await engine.reply(to: saving("Halves", workspace: "1"), app: app)
        let other = await engine.reply(to: saving("READING", workspace: "1"), app: app)
        let bare = await engine.reply(to: saving("Wide"), app: app)
        await engine.settingsWriting?.value

        #expect(halves == refusedReply("template Halves exists", revision: revision))
        #expect(other == refusedReply("template READING exists", revision: revision))
        #expect(bare == refusedReply("no zones to save", revision: revision))
        #expect(CommandTransportResult.reply(halves).exitStatus == 4)
        #expect(engine.settings.templates == [reading])
        #expect(saved.fields == [])
    }

    @Test func `koko save --overwrite replaces a user template in place and refuses a built-in`() async throws {
        let saved = SavedSettings()
        let notes = Template(name: "Notes", zones: [ZoneRect(0, 0, 1, 1)])
        let reading = Template(name: "Reading", zones: [ZoneRect(0.2, 0, 0.6, 1)])
        let mark = [TemplateAccordion(zone: 3, direction: .vertical)]
        let engine = await savingEngine(
            settings: UserSettings(templates: [notes, reading]),
            externalVariant: VariantDefinition(name: "Variant 1", zones: thirds, accordions: mark), saved: saved)
        defer { engine.finish() }
        let revision = try #require(await engine.read { $1 })
        #expect(engine.state.activeAccordions(on: OwnerDisplays.externalID) == mark)

        let overwritten = await engine.reply(to: saving("reading", overwrite: true), app: app)
        await engine.settingsWriting?.value

        let replaced = Template(name: "Reading", zones: thirds, accordions: mark)
        #expect(
            overwritten
                == mutated(
                    changed: true, revision: revision, display: OwnerDisplays.externalID, acted: on(workspace: 2)))
        #expect(engine.settings.templates == [notes, replaced])
        #expect(saved.fields == [[.templates]])

        let builtIn = await engine.reply(to: saving("Halves", overwrite: true), app: app)
        await engine.settingsWriting?.value

        #expect(builtIn == refusedReply("a built-in template cannot be overwritten", revision: revision))
        #expect(CommandTransportResult.reply(builtIn).exitStatus == 4)
        #expect(engine.settings.templates == [notes, replaced])
        #expect(saved.fields == [[.templates]])

        let new = await engine.reply(to: saving("Wide", overwrite: true), app: app)
        await engine.settingsWriting?.value

        #expect(
            new
                == mutated(
                    changed: true, revision: revision, display: OwnerDisplays.externalID, acted: on(workspace: 2)))
        #expect(
            engine.settings.templates == [notes, replaced, Template(name: "Wide", zones: thirds, accordions: mark)])
        #expect(saved.fields == [[.templates], [.templates]])
    }

    // MARK: koko rules, rule-set, rule-remove and prefer

    private let chrome = BundleID(rawValue: "com.google.Chrome")

    /// Arrangement A launched with `settings`, so Workspace 1 on the
    /// MacBook and Workspace 2 on the AW2724HF, each save recorded in
    /// `saved` from after the launch's own writes on.
    private func rulingEngine(settings: UserSettings = UserSettings(), saved: SavedSettings) async -> Engine {
        let engine = await launchedEngine(
            displays: OwnerDisplays.arrangementA, settings: settings,
            saveSettings: { settings, fields in
                saved.all.append(settings)
                saved.fields.append(fields)
            })
        await engine.settingsWriting?.value
        saved.all = []
        saved.fields = []
        return engine
    }

    /// The profile the preference tests make active: the MacBook is the
    /// slot `mac` and the AW2724HF `aw`, with `preferred` by number.
    private static func trabalho(_ preferred: [Int: String] = [:]) -> DisplayProfile {
        DisplayProfile(
            name: "trabalho",
            rules: [
                SlotRule(slot: "mac", uuids: [OwnerDisplays.macBookID.uuid]),
                SlotRule(slot: "aw", uuids: [OwnerDisplays.externalID.uuid]),
            ], preferredDisplays: preferred)
    }

    enum NumberChange: CaseIterable, Sendable { case reorder, renumber, delete }

    @Test(.timeLimit(.minutes(1)), arguments: NumberChange.allCases)
    func `a queued number change and CLI and Settings edits route the next window using the saved rules`(
        change: NumberChange
    ) async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let disk = LiveSettingsFile(folder: folder)
        let external = OwnerDisplays.externalID
        let mac = OwnerDisplays.macBookID
        let three = WorkspaceID(rawValue: 3)
        let settings = UserSettings(
            appRules: [AppRule(app: chrome, workspace: 3, switch: true)],
            profiles: [Self.trabalho([3: change == .delete ? "mac" : "aw"])], activeProfile: "trabalho")
        let engine = await launchedEngine(
            displays: OwnerDisplays.arrangementA, settings: settings,
            saveSettings: { try await disk.save($0, fields: $1) })
        defer { engine.finish() }
        engine.send(.createWorkspace(name: "Hidden", display: external))
        engine.send(.createWorkspace(name: "Spare", display: external))
        engine.send(.switchTo(WorkspaceID(rawValue: 2), display: external))
        engine.send(.focusDisplay(mac))
        _ = await engine.read { _, _ in 0 }
        await engine.waitForEffects()
        let writes = file.writeCount
        file.holdsWrites = true
        engine.send(.rename(WorkspaceID(rawValue: 1), to: "Desk"))
        await yield { file.writeCount > writes }
        #expect(file.writeCount > writes)

        let request: CommandRequest
        switch change {
        case .reorder:
            engine.send(.reorderWorkspace(.right))
            request = .ruleSet(app: chrome.rawValue, workspace: "3", switches: true, isDryRun: false, ifRevision: nil)
        case .renumber:
            engine.send(.renumberWorkspace(WorkspaceID(rawValue: 1), to: 2))
            request = .ruleRemove(app: chrome.rawValue, isDryRun: false, ifRevision: nil)
        case .delete:
            engine.send(.delete(WorkspaceID(rawValue: 4), display: external, into: WorkspaceID(rawValue: 2)))
            request = .prefer(workspace: "3", slot: "aw", isDryRun: false, ifRevision: nil)
        }
        let queued = engine.queuedEventCount
        let command = Task { await engine.reply(to: request, app: app) }
        await yield { engine.queuedEventCount > queued }
        engine.setAppRule(for: BundleID(rawValue: "com.apple.Notes"), workspace: 3)
        if change == .reorder { engine.setAppRule(for: chrome, workspace: 1) }
        windowSystem.apps.append(
            ObservedApp(
                bundleID: chrome, pid: 601, processStart: 6010,
                activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(
                        role: "AXWindow", subrole: "AXStandardWindow", windowID: 31,
                        frame: Frame(x: 200, y: 100, width: 800, height: 500))
                ])))
        engine.send(.observed(await observation(displays: OwnerDisplays.arrangementA)))
        file.release()
        let reply = await command.value
        guard case .mutation = reply.outcome else {
            Issue.record("request was refused: \(reply)")
            return
        }
        _ = await engine.read { _, _ in 0 }
        await engine.settingsWriting?.value
        await engine.waitForEffects()
        let persisted = try SettingsCodec.decode(Data(contentsOf: disk.url))
        #expect(persisted.appRules == engine.settings.appRules)
        #expect(persisted.appRules == engine.state.appRules)
        #expect(persisted.profiles == engine.state.displayProfiles)
        #expect(persisted.profiles.first?.preferredDisplays[3] == "aw")
        #expect(engine.state.preferredDisplays[3] == external)
        let key = try #require(engine.state.windows.values.first { $0.binding.windowID == 31 }?.key)
        let owner = engine.state.workspaces.first { $0.members.values.contains { $0.window == key } }?.id
        let shouldSwitch = change != .renumber
        #expect(owner == (shouldSwitch ? three : engine.state.desk.shown[mac]))
        #expect((engine.state.desk.shown[external] == three) == shouldSwitch)
        #expect(
            windowSystem.calls.contains(.focus(LiveBinding(pid: 601, processStart: 6010, windowID: 31))) == shouldSwitch
        )
    }

    @Test func `rule-set writes the app rules once and the core has them when the reply returns`() async throws {
        let saved = SavedSettings()
        let engine = await rulingEngine(saved: saved)
        defer { engine.finish() }
        let revision = try #require(await engine.read { $1 })
        await engine.waitForEffects()
        let calls = windowSystem.calls.count

        let reply = await engine.reply(
            to: .ruleSet(app: chrome.rawValue, workspace: "2", isDryRun: false, ifRevision: nil), app: app)

        #expect(reply == mutated(changed: true, revision: revision, display: nil))
        #expect(engine.state.appRules == [AppRule(app: chrome, workspace: 2)])
        #expect(engine.settings.appRules == [AppRule(app: chrome, workspace: 2)])
        await engine.settingsWriting?.value
        await engine.waitForEffects()
        #expect(saved.fields == [[.appRules]])
        #expect(saved.all.map(\.appRules) == [[AppRule(app: chrome, workspace: 2)]])
        #expect(windowSystem.calls.count == calls)
        #expect(try #require(await engine.read { $1 }) == revision)
    }

    @Test func `rule-set --switch writes a switch rule that koko rules lists, and rule-set without it clears it`()
        async throws
    {
        let saved = SavedSettings()
        let engine = await rulingEngine(saved: saved)
        defer { engine.finish() }
        let revision = try #require(await engine.read { $1 })
        let switching = AppRule(app: chrome, workspace: 2, switch: true)

        let set = await engine.reply(
            to: .ruleSet(app: chrome.rawValue, workspace: "2", switches: true, isDryRun: false, ifRevision: nil),
            app: app)
        await engine.settingsWriting?.value

        #expect(set == mutated(changed: true, revision: revision, display: nil))
        #expect(engine.state.appRules == [switching])
        #expect(saved.all.map(\.appRules) == [[switching]])
        let written = try SettingsCodec.encode(try #require(saved.all.last))
        let object = try #require(try JSONSerialization.jsonObject(with: written) as? [String: Any])
        #expect(
            object["appRules"] as? NSArray == [["app": chrome.rawValue, "workspace": 2, "switch": true]] as NSArray)
        let listed = await engine.reply(to: .rules, app: app)
        #expect(
            listed.outcome
                == .rules(
                    CommandReply.RulesListing(
                        appRules: [switching], preferredDisplays: [:],
                        displays: [OwnerDisplays.macBookID, OwnerDisplays.externalID].map {
                            CommandReply.DisplaySlot(display: $0.key, slot: "unclassified", uuid: $0.uuid)
                        })))

        let cleared = await engine.reply(
            to: .ruleSet(app: chrome.rawValue, workspace: "2", isDryRun: false, ifRevision: nil), app: app)
        await engine.settingsWriting?.value

        #expect(cleared == mutated(changed: true, revision: revision, display: nil))
        #expect(engine.state.appRules == [AppRule(app: chrome, workspace: 2)])
        #expect(saved.all.map(\.appRules) == [[switching], [AppRule(app: chrome, workspace: 2)]])
    }

    @Test(arguments: [
        CommandRequest.ruleSet(app: "com.google.Chrome", workspace: "2", isDryRun: true, ifRevision: nil),
        .ruleRemove(app: "com.google.Chrome", isDryRun: true, ifRevision: nil),
        .prefer(workspace: "1", slot: "aw", isDryRun: true, ifRevision: nil),
        .prefer(workspace: "2", slot: nil, isDryRun: true, ifRevision: nil),
    ])
    func `a dry-run rule-set or prefer replies changed true and writes and changes nothing`(
        request: CommandRequest
    ) async throws {
        let saved = SavedSettings()
        let settings = UserSettings(
            appRules: [AppRule(app: chrome, workspace: 1)], profiles: [Self.trabalho([2: "mac"])],
            activeProfile: "trabalho")
        let engine = await rulingEngine(settings: settings, saved: saved)
        defer { engine.finish() }
        let (revision, state) = try #require(await engine.read { ($1, $0) })
        let before = engine.settings
        #expect(state.appRules == settings.appRules)

        let reply = await engine.reply(to: request, app: app)
        await engine.settingsWriting?.value

        #expect(reply == mutated(changed: true, revision: revision, display: nil, isDryRun: true))
        #expect(saved.fields == [])
        #expect(engine.settings == before)
        #expect(engine.state.appRules == state.appRules)
        #expect(engine.state.displayProfiles == state.displayProfiles)
        #expect(try #require(await engine.read { $1 }) == revision)
    }

    @Test func `prefer --clear and rule-remove write their own field once, and a no-op writes nothing`() async throws {
        let saved = SavedSettings()
        let engine = await rulingEngine(
            settings: UserSettings(
                appRules: [AppRule(app: chrome, workspace: 2)], profiles: [Self.trabalho([2: "aw"])],
                activeProfile: "trabalho"),
            saved: saved)
        defer { engine.finish() }
        let revision = try #require(await engine.read { $1 })
        let clear = CommandRequest.prefer(workspace: "2", slot: nil, isDryRun: false, ifRevision: nil)
        let remove = CommandRequest.ruleRemove(app: chrome.rawValue, isDryRun: false, ifRevision: nil)

        let cleared = await engine.reply(to: clear, app: app)
        await engine.settingsWriting?.value
        // Clearing a preferred display moves the revision: the key holds the preferred displays.
        let moved = try #require(await engine.read { $1 })
        #expect(moved != revision)
        #expect(cleared == mutated(changed: true, revision: moved, display: nil))
        #expect(saved.fields == [[.profiles]])

        let removed = await engine.reply(to: remove, app: app)
        await engine.settingsWriting?.value
        #expect(removed == mutated(changed: true, revision: moved, display: nil))
        #expect(saved.fields == [[.profiles], [.appRules]])
        #expect(engine.settings.appRules == [])
        #expect(engine.settings.profiles == [Self.trabalho()])
        #expect(engine.state.appRules == [])
        #expect(engine.state.preferredDisplays == [:])

        let clearedAgain = await engine.reply(to: clear, app: app)
        let removedAgain = await engine.reply(to: remove, app: app)
        await engine.settingsWriting?.value
        #expect(clearedAgain == mutated(changed: false, revision: moved, display: nil))
        #expect(removedAgain == mutated(changed: false, revision: moved, display: nil))
        #expect(saved.fields == [[.profiles], [.appRules]])
    }

    @Test func `prefer moves the revision; a move with the if-revision from before the prefer is refused`() async throws
    {
        let saved = SavedSettings()
        let engine = await rulingEngine(
            settings: UserSettings(profiles: [Self.trabalho()], activeProfile: "trabalho"), saved: saved)
        defer { engine.finish() }
        let before = try #require(await engine.read { $1 })

        let preferred = await engine.reply(
            to: .prefer(workspace: "1", slot: "aw", isDryRun: false, ifRevision: nil),
            app: app)
        let after = try #require(await engine.read { $1 })
        guard case .mutation(let mutation) = preferred.outcome else {
            Issue.record("not a mutation reply: \(preferred)")
            return
        }
        #expect(mutation.changed)
        #expect(mutation.revision == after)
        #expect(after != before)

        let moved = await engine.reply(
            to: .moveWorkspace(
                workspace: "1", display: OwnerDisplays.externalID.key, isDryRun: false, ifRevision: before),
            app: app)
        guard case .failure(let failure, _, let conflict) = moved.outcome else {
            Issue.record("the move was not refused: \(moved)")
            return
        }
        #expect(failure.code == .revisionConflict)
        #expect(conflict == CommandReply.Conflict(changed: ["workspace:id:1"]))
    }

    @Test func `rule-set and rule-remove keep the revision, with a preferred display set`() async throws {
        let saved = SavedSettings()
        let engine = await rulingEngine(
            settings: UserSettings(
                appRules: [AppRule(app: chrome, workspace: 1)], profiles: [Self.trabalho([2: "mac"])],
                activeProfile: "trabalho"),
            saved: saved)
        defer { engine.finish() }
        let revision = try #require(await engine.read { $1 })

        let set = await engine.reply(
            to: .ruleSet(app: chrome.rawValue, workspace: "2", switches: true, isDryRun: false, ifRevision: revision),
            app: app)
        let removed = await engine.reply(
            to: .ruleRemove(app: chrome.rawValue, isDryRun: false, ifRevision: revision), app: app)
        await engine.settingsWriting?.value

        #expect(set == mutated(changed: true, revision: revision, display: nil))
        #expect(removed == mutated(changed: true, revision: revision, display: nil))
        #expect(try #require(await engine.read { $1 }) == revision)
    }

    @Test func `prefer stores the slot in the active profile, and the core has it when the reply returns`()
        async throws
    {
        let saved = SavedSettings()
        let engine = await rulingEngine(
            settings: UserSettings(profiles: [Self.trabalho()], activeProfile: "trabalho"), saved: saved)
        defer { engine.finish() }

        let reply = await engine.reply(
            to: .prefer(workspace: "1", slot: "AW", isDryRun: false, ifRevision: nil), app: app)

        guard case .mutation(let mutation) = reply.outcome else {
            Issue.record("not a mutation reply: \(reply)")
            return
        }
        #expect(mutation.changed)
        #expect(mutation.display == nil)
        #expect(engine.settings.profiles == [Self.trabalho([1: "aw"])])
        #expect(engine.state.preferredDisplays == [1: OwnerDisplays.externalID])
        await engine.settingsWriting?.value
        #expect(saved.fields == [[.profiles]])
    }

    @Test func `an exchange by ⌃⌥⌘→ writes the rules, preferred displays and variants of both numbers swapped`()
        async throws
    {
        let saved = SavedSettings()
        let spotify = BundleID(rawValue: "com.spotify.client")
        let engine = await rulingEngine(
            settings: UserSettings(
                appRules: [AppRule(app: chrome, workspace: 1), AppRule(app: spotify, workspace: 2)],
                profiles: [Self.trabalho([1: "mac", 2: "aw"])], activeProfile: "trabalho"),
            saved: saved)
        defer { engine.finish() }
        engine.send(.createVariant(named: "stacked", in: WorkspaceID(rawValue: 1)))
        let before = try #require(await engine.read { state, _ in state })
        #expect(before.shownWorkspace(on: OwnerDisplays.macBookID)?.number == 1)
        #expect(before.shownWorkspace(on: OwnerDisplays.externalID)?.number == 2)
        await engine.settingsWriting?.value
        let variants = engine.settings.variants
        #expect(variants[1]?.map(\.name) == ["Variant 1", "stacked"])
        saved.all = []
        saved.fields = []

        engine.send(.reorderWorkspace(.right))
        let state = try #require(await engine.read { state, _ in state })
        await engine.settingsWriting?.value

        #expect(state.shownWorkspace(on: OwnerDisplays.macBookID)?.number == 2)
        #expect(state.shownWorkspace(on: OwnerDisplays.externalID)?.number == 1)
        let written = try #require(saved.all.last)
        #expect(written.appRules == [AppRule(app: chrome, workspace: 2), AppRule(app: spotify, workspace: 1)])
        #expect(written.profiles.first?.preferredDisplays == [2: "mac", 1: "aw"])
        #expect(written.variants == [1: variants[2], 2: variants[1]])
        #expect(Set(saved.fields.flatMap { $0 }) == [.appRules, .profiles, .variants])
        #expect(engine.settings == written)
        #expect(state.appRules == written.appRules)
        #expect(state.displayProfiles == written.profiles)
    }

    @Test func `a reorder into a free number writes the rule, preferred display and variants under it`() async throws {
        let saved = SavedSettings()
        let spotify = BundleID(rawValue: "com.spotify.client")
        let engine = await rulingEngine(
            settings: UserSettings(
                appRules: [AppRule(app: chrome, workspace: 2), AppRule(app: spotify, workspace: 3)],
                profiles: [Self.trabalho([2: "aw"])], activeProfile: "trabalho"),
            saved: saved)
        defer { engine.finish() }
        engine.send(.focusDisplay(OwnerDisplays.externalID))
        _ = await engine.read { _, _ in 0 }
        await engine.settingsWriting?.value
        let variants = engine.settings.variants
        saved.all = []
        saved.fields = []

        engine.send(.reorderWorkspace(.right))
        let state = try #require(await engine.read { state, _ in state })
        await engine.settingsWriting?.value

        #expect(state.workspaces.map(\.number) == [1, 3])
        #expect(state.shownWorkspace(on: OwnerDisplays.externalID)?.name == "Workspace 3")
        let written = try #require(saved.all.last)
        #expect(written.appRules == [AppRule(app: chrome, workspace: 3), AppRule(app: spotify, workspace: 2)])
        #expect(written.profiles.first?.preferredDisplays == [3: "aw"])
        #expect(written.variants == [1: variants[1], 3: variants[2]])
        #expect(Set(saved.fields.flatMap { $0 }) == [.appRules, .profiles, .variants])
    }

    @Test func `a reorder that changes nothing writes nothing`() async throws {
        let saved = SavedSettings()
        let engine = await rulingEngine(
            settings: UserSettings(appRules: [AppRule(app: chrome, workspace: 1)]), saved: saved)
        defer { engine.finish() }

        engine.send(.reorderWorkspace(.left))
        _ = await engine.read { _, _ in 0 }
        await engine.settingsWriting?.value

        #expect(saved.fields == [])
        #expect(engine.settings.appRules == [AppRule(app: chrome, workspace: 1)])
    }

    @Test func `a reorder handled before the launch keeps the saved rules and preferred displays`() async throws {
        let saved = SavedSettings()
        let settings = UserSettings(
            appRules: [AppRule(app: chrome, workspace: 1)], profiles: [Self.trabalho([1: "mac"])],
            activeProfile: "trabalho")
        let engine = makeEngine(
            displays: OwnerDisplays.arrangementA, settings: settings,
            saveSettings: { settings, fields in
                saved.all.append(settings)
                saved.fields.append(fields)
            })
        defer { engine.finish() }
        engine.start()
        // Queued while the launch still reads the runtime state, so handled before `launched`.
        engine.send(.reorderWorkspace(.right))
        await engine.launching?.value
        _ = await engine.read { _, _ in 0 }
        await engine.settingsWriting?.value

        #expect(engine.settings.appRules == settings.appRules)
        #expect(engine.settings.profiles == settings.profiles)
        #expect(saved.fields.allSatisfy { !$0.contains(.appRules) && !$0.contains(.profiles) })
        #expect(engine.state.appRules == settings.appRules)
    }

    @Test func `a reorder that changes nothing keeps a rule the Settings window set while it was queued`() async throws
    {
        let saved = SavedSettings()
        let engine = await rulingEngine(
            settings: UserSettings(appRules: [AppRule(app: chrome, workspace: 1)]), saved: saved)
        defer { engine.finish() }
        let spotify = BundleID(rawValue: "com.spotify.client")

        engine.send(.reorderWorkspace(.left))
        engine.setAppRule(for: spotify, workspace: 2)
        let state = try #require(await engine.read { state, _ in state })
        await engine.settingsWriting?.value

        let rules = [AppRule(app: chrome, workspace: 1), AppRule(app: spotify, workspace: 2)]
        #expect(engine.settings.appRules == rules)
        #expect(saved.all.last?.appRules == rules)
        #expect(state.appRules == rules)
    }

    @Test func `an exchange renumbers a rule the Settings window set while it was queued`() async throws {
        let saved = SavedSettings()
        let engine = await rulingEngine(
            settings: UserSettings(appRules: [AppRule(app: chrome, workspace: 1)]), saved: saved)
        defer { engine.finish() }
        let spotify = BundleID(rawValue: "com.spotify.client")

        engine.send(.reorderWorkspace(.right))
        engine.setAppRule(for: spotify, workspace: 2)
        let state = try #require(await engine.read { state, _ in state })
        await engine.settingsWriting?.value

        let rules = [AppRule(app: chrome, workspace: 2), AppRule(app: spotify, workspace: 1)]
        #expect(engine.settings.appRules == rules)
        #expect(saved.all.last?.appRules == rules)
        #expect(state.appRules == rules)
    }

    // MARK: koko renumber

    private func renumbering(_ workspace: String, to number: Int, isDryRun: Bool = false) -> CommandRequest {
        .renumber(workspace: workspace, number: number, isDryRun: isDryRun, ifRevision: nil)
    }

    /// Arrangement A launched with Chrome ruled to 1 and Spotify to 2, 1
    /// preferring the MacBook and 2 the AW2724HF, and Workspace 1 holding a
    /// second variant, "stacked", so the two numbers' variants differ.
    private func renumberingEngine(saved: SavedSettings) async throws -> Engine {
        let spotify = BundleID(rawValue: "com.spotify.client")
        let engine = await rulingEngine(
            settings: UserSettings(
                appRules: [AppRule(app: chrome, workspace: 1), AppRule(app: spotify, workspace: 2)],
                profiles: [Self.trabalho([1: "mac", 2: "aw"])], activeProfile: "trabalho"),
            saved: saved)
        engine.send(.createVariant(named: "stacked", in: WorkspaceID(rawValue: 1)))
        _ = await engine.read { _, _ in 0 }
        await engine.settingsWriting?.value
        #expect(engine.settings.variants[1]?.map(\.name) == ["Variant 1", "stacked"])
        saved.all = []
        saved.fields = []
        return engine
    }

    @Test func `koko renumber exchanges the numbers and writes the rules, preferred displays and variants of both`()
        async throws
    {
        let saved = SavedSettings()
        let engine = try await renumberingEngine(saved: saved)
        defer { engine.finish() }
        let spotify = BundleID(rawValue: "com.spotify.client")
        let variants = engine.settings.variants
        let revision = try #require(await engine.read { $1 })

        let reply = await engine.reply(to: renumbering("1", to: 2), app: app)
        await engine.settingsWriting?.value

        let after = try #require(await engine.read { $1 })
        #expect(after != revision)
        #expect(
            reply
                == mutated(
                    changed: true, revision: after, display: nil,
                    messages: ["Workspace 1 is now 2 · Workspace 2 is now 1"], acted: on(workspace: 1)))
        #expect(engine.state.shownWorkspace(on: OwnerDisplays.macBookID)?.number == 2)
        #expect(engine.state.shownWorkspace(on: OwnerDisplays.externalID)?.number == 1)
        let written = try #require(saved.all.last)
        #expect(written.appRules == [AppRule(app: chrome, workspace: 2), AppRule(app: spotify, workspace: 1)])
        #expect(written.profiles.first?.preferredDisplays == [2: "mac", 1: "aw"])
        #expect(written.variants == [1: variants[2], 2: variants[1]])
        #expect(Set(saved.fields.flatMap { $0 }) == [.appRules, .profiles, .variants])
        #expect(engine.settings == written)
        #expect(engine.state.appRules == written.appRules)
    }

    @Test func `a dry-run renumber says what it would do and writes no settings`() async throws {
        let saved = SavedSettings()
        let engine = try await renumberingEngine(saved: saved)
        defer { engine.finish() }
        let settings = engine.settings
        let numbers = engine.state.workspaces.map(\.number)
        let revision = try #require(await engine.read { $1 })

        let reply = await engine.reply(to: renumbering("1", to: 2, isDryRun: true), app: app)
        await engine.settingsWriting?.value

        #expect(
            reply
                == mutated(
                    changed: true, revision: revision, display: nil, isDryRun: true,
                    messages: ["Workspace 1 is now 2 · Workspace 2 is now 1"], acted: on(workspace: 1)))
        #expect(engine.state.workspaces.map(\.number) == numbers)
        #expect(saved.fields == [])
        #expect(engine.settings == settings)
    }

    @Test(arguments: [false, true])
    func `koko renumber to the number the workspace has replies changed false`(isDryRun: Bool) async throws {
        let saved = SavedSettings()
        let engine = try await renumberingEngine(saved: saved)
        defer { engine.finish() }
        let revision = try #require(await engine.read { $1 })

        let reply = await engine.reply(to: renumbering("2", to: 2, isDryRun: isDryRun), app: app)
        await engine.settingsWriting?.value

        #expect(
            reply
                == mutated(
                    changed: false, revision: revision, display: nil, isDryRun: isDryRun, acted: on(workspace: 2)))
        #expect(saved.fields == [])
    }

    @Test func `koko renumber of an unknown workspace names the workspaces there are`() async throws {
        let saved = SavedSettings()
        let engine = try await renumberingEngine(saved: saved)
        defer { engine.finish() }
        let revision = try #require(await engine.read { $1 })

        let reply = await engine.reply(to: renumbering("Mail", to: 3), app: app)

        #expect(
            reply
                == CommandReply(
                    app: app,
                    outcome: .failure(
                        .init(code: .noSuchWorkspace, message: "No workspace Mail", choices: ["1", "2"]),
                        revision: revision)))
    }

    @Test func `an unnumbered workspace renumbered into a held number drops that number's rule and preference`()
        async throws
    {
        let saved = SavedSettings()
        let engine = try await renumberingEngine(saved: saved)
        defer { engine.finish() }
        for _ in 3...9 { engine.send(.createWorkspace(name: nil, display: OwnerDisplays.externalID)) }
        engine.send(.createWorkspace(name: "Scratch", display: OwnerDisplays.externalID))
        let scratch = try #require(await engine.read { state, _ in state.desk.shown[OwnerDisplays.externalID] } ?? nil)
        engine.send(.createVariant(named: "scratchy", in: scratch))
        let before = try #require(await engine.read { state, _ in state })
        #expect(before.workspaces.last?.number == nil)
        await engine.settingsWriting?.value
        let variants = engine.settings.variants
        saved.all = []
        saved.fields = []

        let reply = await engine.reply(to: renumbering("Scratch", to: 2), app: app)
        await engine.settingsWriting?.value

        guard case .mutation(let mutation) = reply.outcome else {
            Issue.record("not a mutation reply: \(reply)")
            return
        }
        #expect(mutation.messages == ["Scratch is now 2 · Workspace 2 now has no number"])
        #expect(engine.state.workspaces.first { $0.name == "Scratch" }?.number == 2)
        let written = try #require(saved.all.last)
        #expect(written.appRules == [AppRule(app: chrome, workspace: 1)])
        #expect(written.profiles.first?.preferredDisplays == [1: "mac"])
        #expect(written.variants[2]?.map(\.name) == ["Variant 1", "scratchy"])
        #expect(written.variants[1] == variants[1])
    }

    // MARK: koko delete removes the number's rules

    private func deleting(_ workspace: String, into: String = "1", isDryRun: Bool = false) -> CommandRequest {
        .delete(workspace: workspace, into: into, display: nil, isDryRun: isDryRun, ifRevision: nil)
    }

    /// Arrangement A with Workspace 3 on the AW2724HF, Slack and Spotify
    /// ruled to 3 and Chrome to 1, 3 preferring the AW2724HF and 1 the
    /// MacBook.
    private func deletingEngine(saved: SavedSettings) async throws -> Engine {
        let slack = BundleID(rawValue: "com.tinyspeck.slackmacgap")
        let spotify = BundleID(rawValue: "com.spotify.client")
        let engine = await rulingEngine(
            settings: UserSettings(
                appRules: [
                    AppRule(app: slack, workspace: 3), AppRule(app: chrome, workspace: 1),
                    AppRule(app: spotify, workspace: 3),
                ],
                profiles: [Self.trabalho([3: "aw", 1: "mac"])], activeProfile: "trabalho"),
            saved: saved)
        engine.send(.createWorkspace(name: nil, display: OwnerDisplays.externalID))
        _ = await engine.read { _, _ in 0 }
        await engine.settingsWriting?.value
        #expect(engine.state.shownWorkspace(on: OwnerDisplays.externalID)?.number == 3)
        #expect(engine.settings.variants[3] != nil)
        #expect(engine.state.appRules == engine.settings.appRules)
        saved.all = []
        saved.fields = []
        return engine
    }

    private var removedFromThree: [String] {
        [
            "removed rule com.tinyspeck.slackmacgap → 3", "removed rule com.spotify.client → 3",
            "removed preferred display aw for 3 in trabalho",
        ]
    }

    @Test func `koko delete writes the settings without the number's rules, preferred display and variants`()
        async throws
    {
        let saved = SavedSettings()
        let engine = try await deletingEngine(saved: saved)
        defer { engine.finish() }
        let variants = engine.settings.variants

        let reply = await engine.reply(to: deleting("3"), app: app)
        // The core's copy follows through the `appRulesChanged` queued behind the delete.
        _ = await engine.read { _, _ in 0 }
        await engine.settingsWriting?.value

        guard case .mutation(let mutation) = reply.outcome else {
            Issue.record("not a mutation reply: \(reply)")
            return
        }
        #expect(mutation.changed)
        #expect(Array(mutation.messages.dropFirst()) == removedFromThree)
        #expect(!engine.state.workspaces.contains { $0.number == 3 })
        let written = try #require(saved.all.last)
        #expect(written.appRules == [AppRule(app: chrome, workspace: 1)])
        #expect(written.profiles.first?.preferredDisplays == [1: "mac"])
        #expect(written.variants[3] == nil)
        #expect(written.variants[1] == variants[1])
        #expect(Set(saved.fields.flatMap { $0 }) == [.appRules, .profiles, .variants])
        #expect(engine.settings == written)
        #expect(engine.state.appRules == written.appRules)
        #expect(engine.state.displayProfiles == written.profiles)

        // The next workspace takes number 3 with none of them.
        _ = await engine.reply(to: .new(name: nil, display: nil, isDryRun: false, ifRevision: nil), app: app)
        await engine.settingsWriting?.value
        #expect(engine.state.workspaces.contains { $0.number == 3 })
        #expect(!engine.settings.appRules.contains { $0.workspace == 3 })
        #expect(engine.settings.profiles.first?.preferredDisplays[3] == nil)
        #expect(!engine.state.appRules.contains { $0.workspace == 3 })
        #expect(engine.state.preferredDisplays[3] == nil)
    }

    @Test func `a dry-run delete lists what it would remove and writes no settings`() async throws {
        let saved = SavedSettings()
        let engine = try await deletingEngine(saved: saved)
        defer { engine.finish() }
        let settings = engine.settings

        let reply = await engine.reply(to: deleting("3", isDryRun: true), app: app)
        await engine.settingsWriting?.value

        guard case .mutation(let mutation) = reply.outcome else {
            Issue.record("not a mutation reply: \(reply)")
            return
        }
        #expect(mutation.isDryRun)
        #expect(Array(mutation.messages.dropFirst()) == removedFromThree)
        #expect(engine.state.workspaces.contains { $0.number == 3 })
        #expect(saved.fields == [])
        #expect(engine.settings == settings)
        #expect(engine.state.appRules == settings.appRules)
    }

    @Test func `the menu alert's delete removes the number's rules and preferred display too`() async throws {
        let saved = SavedSettings()
        let engine = try await deletingEngine(saved: saved)
        defer { engine.finish() }
        let workspace3 = try #require(engine.state.shownWorkspace(on: OwnerDisplays.externalID)).id

        engine.send(.delete(workspace3, display: OwnerDisplays.externalID))
        _ = await engine.read { _, _ in 0 }
        // The core's copy follows through the `appRulesChanged` the delete queued.
        _ = await engine.read { _, _ in 0 }
        await engine.settingsWriting?.value

        #expect(!engine.state.workspaces.contains { $0.id == workspace3 })
        let written = try #require(saved.all.last)
        #expect(written.appRules == [AppRule(app: chrome, workspace: 1)])
        #expect(written.profiles.first?.preferredDisplays == [1: "mac"])
        #expect(engine.state.appRules == written.appRules)
    }

    @Test func `deleting an unnumbered workspace removes no rule and writes no rule fields`() async throws {
        let saved = SavedSettings()
        let engine = try await deletingEngine(saved: saved)
        defer { engine.finish() }
        for _ in 4...9 { engine.send(.createWorkspace(name: nil, display: OwnerDisplays.externalID)) }
        engine.send(.createWorkspace(name: "Scratch", display: OwnerDisplays.externalID))
        _ = await engine.read { _, _ in 0 }
        await engine.settingsWriting?.value
        #expect(engine.state.workspaces.first { $0.name == "Scratch" }?.number == nil)
        let settings = engine.settings
        saved.all = []
        saved.fields = []

        let reply = await engine.reply(to: deleting("Scratch"), app: app)
        _ = await engine.read { _, _ in 0 }
        await engine.settingsWriting?.value

        guard case .mutation(let mutation) = reply.outcome else {
            Issue.record("not a mutation reply: \(reply)")
            return
        }
        #expect(mutation.changed)
        #expect(mutation.messages.count == 1)
        #expect(!engine.state.workspaces.contains { $0.name == "Scratch" })
        let fields = Set(saved.fields.flatMap { $0 })
        #expect(!fields.contains(.appRules))
        #expect(!fields.contains(.profiles))
        #expect(engine.settings.appRules == settings.appRules)
        #expect(engine.settings.profiles == settings.profiles)
        #expect(engine.state.appRules == settings.appRules)
    }

    @Test func `an unnumbered workspace renumbered into a freed number drops the rule left on it`()
        async throws
    {
        let saved = SavedSettings()
        let engine = try await renumberingEngine(saved: saved)
        defer { engine.finish() }
        let spotify = BundleID(rawValue: "com.spotify.client")
        for _ in 3...9 { engine.send(.createWorkspace(name: nil, display: OwnerDisplays.externalID)) }
        engine.send(.createWorkspace(name: "Scratch", display: OwnerDisplays.externalID))
        _ = await engine.reply(to: deleting("2"), app: app)
        // A delete removes 2's rule and preference: the Settings window can
        // still leave a rule on a number no workspace has.
        engine.setAppRule(for: spotify, workspace: 2)
        _ = await engine.read { _, _ in 0 }
        await engine.settingsWriting?.value
        #expect(engine.state.workspaces.contains { $0.number == 2 } == false)
        #expect(engine.settings.appRules.contains(AppRule(app: spotify, workspace: 2)))
        #expect(engine.settings.profiles.first?.preferredDisplays[2] == nil)
        saved.all = []
        saved.fields = []

        let reply = await engine.reply(to: renumbering("Scratch", to: 2), app: app)
        await engine.settingsWriting?.value

        guard case .mutation(let mutation) = reply.outcome else {
            Issue.record("not a mutation reply: \(reply)")
            return
        }
        #expect(mutation.messages == ["Scratch is now 2"])
        #expect(engine.state.workspaces.first { $0.name == "Scratch" }?.number == 2)
        let written = try #require(saved.all.last)
        #expect(written.appRules == [AppRule(app: chrome, workspace: 1)])
        #expect(written.profiles.first?.preferredDisplays == [1: "mac"])
        #expect(engine.state.appRules == written.appRules)
    }

    @Test(.timeLimit(.minutes(1)))
    func `a rule set from the CLI sends the app's next new window to its workspace`() async throws {
        let engine = await launchedEngine(displays: OwnerDisplays.arrangementA)
        defer { engine.finish() }

        let reply = await engine.reply(
            to: .ruleSet(app: chrome.rawValue, workspace: "2", isDryRun: false, ifRevision: nil), app: app)
        guard case .mutation(let mutation) = reply.outcome else {
            Issue.record("not a mutation reply: \(reply)")
            return
        }
        #expect(mutation.changed)
        windowSystem.apps.append(
            ObservedApp(
                bundleID: chrome, pid: 601, processStart: 6_010, activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(
                        role: "AXWindow", subrole: "AXStandardWindow", windowID: 31,
                        frame: Frame(x: 200, y: 100, width: 800, height: 500))
                ])))
        engine.requestScan()
        await engine.scanning?.value
        while engine.queuedEventCount > 0 { await Task.yield() }

        let key = try #require(engine.state.windows.values.first { $0.binding.windowID == 31 }?.key)
        let workspace = engine.state.workspaces.first { $0.members.values.contains { $0.window == key } }
        #expect(workspace?.id == WorkspaceID(rawValue: 2))
    }

    @Test func `rule-set with a stale if-revision is refused and writes nothing`() async throws {
        let saved = SavedSettings()
        let engine = await rulingEngine(saved: saved)
        defer { engine.finish() }
        let revision = try #require(await engine.read { $1 })
        let before = engine.settings

        let reply = await engine.reply(
            to: .ruleSet(app: chrome.rawValue, workspace: "2", isDryRun: false, ifRevision: "0:0"), app: app)
        await engine.settingsWriting?.value

        #expect(
            reply
                == CommandReply(
                    app: app,
                    outcome: .failure(
                        CommandReply.Failure(
                            code: .revisionConflict, message: "the desk changed: its revision is now \(revision)",
                            choices: []),
                        revision: revision, conflict: CommandReply.Conflict(changed: nil))))
        #expect(saved.fields == [])
        #expect(engine.settings == before)
    }

    @Test func `koko rules reads the live settings before launch and while untrusted, and after finish gives no value`()
        async
    {
        let rules = [
            AppRule(app: chrome, workspace: 2), AppRule(app: BundleID(rawValue: "com.spotify.client"), workspace: 5),
        ]
        let displays = [4: "aw", 1: "mac"]
        let engine = makeEngine(
            trustSource: FakeTrustSource(initial: false),
            settings: UserSettings(appRules: rules, profiles: [Self.trabalho(displays)], activeProfile: "trabalho"))
        engine.start()

        let listed = await engine.reply(to: .rules, app: app)

        #expect(
            listed
                == CommandReply(
                    app: app, outcome: .rules(CommandReply.RulesListing(appRules: rules, preferredDisplays: displays))))
        if case .rules(let listing) = listed.outcome {
            #expect(listing.preferredDisplays.map(\.workspace) == [1, 4])
        }

        engine.finish()
        let finished = await engine.reply(to: .rules, app: app)

        #expect(finished == .shuttingDown(app: app))
        #expect(CommandTransportResult.reply(finished).exitStatus == 4)
    }

    // MARK: koko variant-add, variant-rename and variant-delete

    /// The laptop alone, launched outside build mode, each save recorded
    /// in `saved` from after the launch's own writes on.
    private func variantEngine(saved: SavedSettings) async -> Engine {
        let engine = await launchedEngine(saveSettings: { settings, fields in
            saved.all.append(settings)
            saved.fields.append(fields)
        })
        await engine.settingsWriting?.value
        saved.all = []
        saved.fields = []
        return engine
    }

    private func adding(_ name: String, isDryRun: Bool = false) -> CommandRequest {
        .variantAdd(name: name, workspace: "1", isDryRun: isDryRun, ifRevision: nil)
    }

    @Test(.timeLimit(.minutes(1)))
    func `variant-add writes the variants copy once and moves the revision`() async throws {
        let saved = SavedSettings()
        let dryEngine = await variantEngine(saved: saved)
        let (dryState, dryWrites, dryCalls) = (dryEngine.state, file.writeCount, windowSystem.calls)
        #expect(dryState.desk.view == .normal)

        let dryRun = await dryEngine.reply(to: adding("wide", isDryRun: true), app: app)
        await dryEngine.settingsWriting?.value
        await dryEngine.waitForEffects()

        let wide = on(workspace: 1, variant: CommandReply.Variant(number: 2, name: "wide"))
        #expect(dryRun == mutated(changed: true, revision: "68444:1", display: laptop.id, isDryRun: true, acted: wide))
        #expect(dryEngine.state == dryState)
        #expect(file.writeCount == dryWrites)
        #expect(saved.fields == [])
        #expect(windowSystem.calls == dryCalls)
        dryEngine.finish()

        let engine = await variantEngine(saved: saved)
        defer { engine.finish() }
        await engine.waitForEffects()
        file.holdsWrites = true
        let (writes, start, calls) = (file.writeCount, log.calls.count, windowSystem.calls.count)

        let replying = Task {
            let reply = await engine.reply(to: adding(" wide "), app: app)
            log.record(.replied)
            return reply
        }
        await yield { file.writeCount > writes }
        await yield { log.calls.contains(.replied) }
        #expect(!log.calls.contains(.replied))
        file.release()
        let reply = await replying.value
        await engine.settingsWriting?.value
        await engine.waitForEffects()

        #expect(reply == mutated(changed: true, revision: "68444:2", display: laptop.id, acted: wide))
        #expect(Array(log.calls[start...]) == [.stateWritten, .replied])
        #expect(engine.state.workspaces.first?.variants.map(\.name) == ["Variant 1", "wide"])
        #expect(saved.fields == [[.variants]])
        #expect(saved.all.map { $0.variants[1]?.map(\.name) } == [["Variant 1", "wide"]])
        #expect(windowSystem.calls.count == calls)
    }

    @Test func `variant-delete of the active variant restores the windows to the first and says zone ids changed`()
        async throws
    {
        let saved = SavedSettings()
        let engine = await variantEngine(saved: saved)
        defer { engine.finish() }
        engine.send(.activated(pid: 501, focusedWindow: 11))
        engine.send(.putFrontWindowInZone(2))
        _ = await engine.reply(to: adding("stacked"), app: app)
        _ = await engine.reply(
            to: .template(name: "Full", workspace: "1", isDryRun: false, ifRevision: nil), app: app)
        await engine.waitForEffects()
        #expect(engine.state.workspaces.first?.activeVariant == 1)
        #expect(engine.state.activeZones(on: laptop.id) == [ZoneRect(0, 0, 1, 1)])
        let (revision, calls) = (try #require(await engine.read { $1 }), windowSystem.calls.count)

        let reply = await engine.reply(
            to: .variantDelete(variant: "stacked", workspace: "1", isDryRun: false, ifRevision: revision), app: app)
        await engine.waitForEffects()

        #expect(revision == "68444:4")
        #expect(
            reply
                == mutated(
                    changed: true, revision: "68444:5", display: laptop.id, messages: [zoneIDsChanged],
                    acted: on(workspace: 1, variant: CommandReply.Variant(number: 2, name: "stacked"))))
        #expect(engine.state.workspaces.first?.variants.map(\.name) == ["Variant 1"])
        #expect(engine.state.activeZones(on: laptop.id) == [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)])
        #expect(
            moves(windowSystem.calls[calls...]) == [
                .restore(terminal11, Frame(x: 756, y: 33, width: 756, height: 949)),
                .restore(terminal12, Frame(x: 600, y: 200, width: 800, height: 500)),
            ])
        #expect(!hud.announcements.contains(zoneIDsChanged))
    }

    // MARK: koko seat and unseat

    @Test(.timeLimit(.minutes(1)))
    func `koko seat on an inactive variant writes its seat to the settings and moves no window`() async throws {
        let saved = SavedSettings()
        let engine = await variantEngine(saved: saved)
        defer { engine.finish() }
        _ = await engine.reply(to: adding("B"), app: app)
        await engine.settingsWriting?.value
        await engine.waitForEffects()
        #expect(engine.state.workspaces.first?.activeVariant == 1)
        saved.all = []
        saved.fields = []
        let slack = BundleID(rawValue: "com.tinyspeck.slackmacgap")
        let seat = { (isDryRun: Bool) in
            CommandRequest.seat(
                app: slack.rawValue, zone: 2, variant: "1", workspace: "1", isDryRun: isDryRun, ifRevision: nil)
        }
        let unseat = CommandRequest.unseat(
            app: slack.rawValue, variant: "1", workspace: "1", isDryRun: false, ifRevision: nil)
        let (state, writes, calls) = (engine.state, file.writeCount, windowSystem.calls.count)
        let revision = try #require(await engine.read { $1 })
        #expect(revision == "68444:2")

        let dryRun = await engine.reply(to: seat(true), app: app)
        await engine.settingsWriting?.value
        await engine.waitForEffects()

        let first = on(workspace: 1, variant: CommandReply.Variant(number: 1, name: "Variant 1"))
        #expect(dryRun == mutated(changed: true, revision: revision, display: laptop.id, isDryRun: true, acted: first))
        #expect(engine.state == state)
        #expect(file.writeCount == writes)
        #expect(saved.fields == [])

        file.holdsWrites = true
        let start = log.calls.count
        let replying = Task {
            let reply = await engine.reply(to: seat(false), app: app)
            log.record(.replied)
            return reply
        }
        await yield { file.writeCount > writes }
        await yield { log.calls.contains(.replied) }
        #expect(!log.calls.contains(.replied))
        file.release()
        let reply = await replying.value
        await engine.settingsWriting?.value
        await engine.waitForEffects()

        #expect(reply == mutated(changed: true, revision: "68444:3", display: laptop.id, acted: first))
        #expect(Array(log.calls[start...]) == [.stateWritten, .replied])
        #expect(saved.fields == [[.variants]])
        #expect(saved.all.last?.variants[1]?[0].seats == [VariantSeat(zone: 2, apps: [slack])])
        #expect(saved.all.last?.variants[1]?[1].seats == [])
        #expect(windowSystem.calls.count == calls)

        file.holdsWrites = false
        let unseated = await engine.reply(to: unseat, app: app)
        await engine.settingsWriting?.value
        let again = await engine.reply(to: unseat, app: app)
        await engine.settingsWriting?.value
        await engine.waitForEffects()

        #expect(unseated == mutated(changed: true, revision: "68444:4", display: laptop.id, acted: first))
        #expect(again == mutated(changed: false, revision: "68444:4", display: laptop.id, acted: first))
        #expect(saved.fields == [[.variants], [.variants]])
        #expect(saved.all.last?.variants[1]?[0].seats == [])
        #expect(windowSystem.calls.count == calls)
    }

    @Test func `variant-rename to the name it has answers changed false`() async throws {
        let engine = await launchedEngine()
        defer { engine.finish() }

        let same = await engine.reply(
            to: .variantRename(variant: "1", name: "Variant 1", workspace: "1", isDryRun: false, ifRevision: nil),
            app: app)
        let renamed = await engine.reply(
            to: .variantRename(variant: "1", name: " side by side ", workspace: "1", isDryRun: false, ifRevision: nil),
            app: app)

        let first = on(workspace: 1, variant: CommandReply.Variant(number: 1, name: "Variant 1"))
        #expect(same == mutated(changed: false, revision: "68444:1", display: laptop.id, acted: first))
        #expect(renamed == mutated(changed: true, revision: "68444:2", display: laptop.id, acted: first))
        #expect(engine.state.workspaces.first?.variants.map(\.name) == ["side by side"])
    }

    // MARK: ended

    /// The `.mutation` of `reply`, or nil after recording that it is not one.
    private func outcome(of reply: CommandReply) -> CommandReply.Mutation? {
        guard case .mutation(let mutation) = reply.outcome else {
            Issue.record("not a mutation reply: \(reply)")
            return nil
        }
        return mutation
    }

    /// Arrangement A, ⌃⌥⌘N's name prompt open on the MacBook, the build
    /// display: a switch there ends build mode and the prompt.
    @Test(.timeLimit(.minutes(1)), arguments: [false, true])
    func `a switch on the build display with the name prompt open says build mode and the prompt ended, dry run too`(
        isDryRun: Bool
    ) async throws {
        let engine = try await arrangementAWithAHiddenWorkspace()
        defer { engine.finish() }
        engine.send(.newWorkspace)
        let state = try #require(await engine.read { state, _ in state })
        await engine.waitForEffects()
        #expect(state.desk.buildDisplay == OwnerDisplays.macBookID)
        #expect(state.namePrompt != nil)

        let reply = await engine.reply(to: switching("1", display: "main", isDryRun: isDryRun), app: app)

        let mutation = try #require(outcome(of: reply))
        #expect(mutation.ended == ["buildMode", "namePrompt"])
        #expect(mutation.changed)
        #expect(!mutation.isFocusOnly)
        #expect(engine.state.namePrompt == (isDryRun ? state.namePrompt : nil))
    }

    /// Arrangement A, building on the MacBook, which shows workspace 1: a
    /// switch to 1 there ends build mode and nothing the revision key holds
    /// moves, so only the ended mode makes the reply say changed.
    @Test(.timeLimit(.minutes(1)), arguments: [false, true])
    func `a re-assert switch that ends build mode alone keeps the revision and says changed, dry run too`(
        isDryRun: Bool
    ) async throws {
        let engine = try await arrangementAWithAHiddenWorkspace()
        defer { engine.finish() }
        engine.send(.setBuildMode(true))
        let revision = try #require(await engine.read { $1 })
        await engine.waitForEffects()
        #expect(engine.state.desk.buildDisplay == OwnerDisplays.macBookID)

        let reply = await engine.reply(to: switching("1", display: "main", isDryRun: isDryRun), app: app)

        let mutation = try #require(outcome(of: reply))
        #expect(mutation.revision == revision)
        #expect(mutation.ended == ["buildMode"])
        #expect(mutation.changed)
        #expect(!mutation.isFocusOnly)
    }

    /// Arrangement A, building on the MacBook with Save as template… or
    /// New variant… open: a switch there ends build mode and the prompt.
    @Test(.timeLimit(.minutes(1)), arguments: ["template", "variant"], [false, true])
    func `a switch on the build display with a template or variant prompt open says that prompt ended, dry run too`(
        kind: String, isDryRun: Bool
    ) async throws {
        let engine = try await arrangementAWithAHiddenWorkspace()
        defer { engine.finish() }
        engine.send(.setBuildMode(true))
        _ = await engine.read { _, _ in 0 }
        await engine.waitForEffects()
        #expect(engine.state.desk.buildDisplay == OwnerDisplays.macBookID)
        let isOpen = { kind == "template" ? engine.isNamingTemplate : engine.isNamingVariant }
        if kind == "template" { engine.openSaveTemplate() } else { engine.openNewVariant() }
        #expect(isOpen())

        let reply = await engine.reply(to: switching("3", display: "main", isDryRun: isDryRun), app: app)

        let mutation = try #require(outcome(of: reply))
        #expect(mutation.ended == ["buildMode", kind == "template" ? "templatePrompt" : "variantPrompt"])
        #expect(mutation.changed)
        #expect(isOpen() == isDryRun)
    }

    /// A variant's rename prompt names its variant by index, so a variant
    /// added meanwhile closes it; build mode stays.
    @Test(.timeLimit(.minutes(1)), arguments: [false, true])
    func `a variant added while a variant's rename prompt is open says that prompt ended, dry run too`(
        isDryRun: Bool
    ) async throws {
        let engine = await launchedEngine()
        defer { engine.finish() }
        engine.send(.setBuildMode(true))
        _ = await engine.read { _, _ in 0 }
        await engine.waitForEffects()
        engine.openRenameVariant(0)
        #expect(engine.renamingVariant == 0)

        let reply = await engine.reply(to: adding("B", isDryRun: isDryRun), app: app)

        let mutation = try #require(outcome(of: reply))
        #expect(mutation.ended == ["variantPrompt"])
        #expect(mutation.changed)
        #expect(engine.state.desk.view == .building)
        #expect(engine.renamingVariant == (isDryRun ? 0 : nil))
    }
}
