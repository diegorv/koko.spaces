import Foundation
import KokoCore
import KokoPlatform
import Testing

/// The order of one step's settings saves, runtime-state writes and
/// dispatched effects (ADR-0005, and the settings code that relies on it).
///
/// Saves and state writes are compared as one ordered list. A dispatched
/// effect is not in that list: the order between a dispatch and a save the
/// step starts in a task is scheduling, so each effect records instead how
/// many state writes had landed when it was carried out.
///
/// Each entry's comment says whether it is a rule, which a test here fails
/// on when the code breaks it, or incidental, kept because the
/// `settings.json written:` log line shows it.
@MainActor
struct EngineStepOrderTests {
    /// One settings save, with the fields it wrote, or one runtime-state write.
    enum Write: Equatable {
        case saved(Set<SettingsField>)
        case state
    }

    /// An effect that reached the HUD or the window system.
    enum Delivery: Equatable {
        case announce(String)
        case window(FakeWindowSystem.Call)
    }

    /// An effect, and how many state writes had landed when it was carried out.
    struct Dispatched: Equatable {
        let effect: Delivery
        let afterStateWrites: Int
    }

    @MainActor final class Recorder {
        var writes: [Write] = []
        var dispatched: [Dispatched] = []
        /// The core's app rules as each state write ran.
        var rulesAtStateWrite: [[AppRule]] = []

        var stateWrites: Int { writes.count(where: { $0 == .state }) }

        func dispatch(_ effect: Delivery) {
            dispatched.append(Dispatched(effect: effect, afterStateWrites: stateWrites))
        }

        func clear() {
            writes = []
            dispatched = []
            rulesAtStateWrite = []
        }
    }

    /// A runtime-state file with no file to read, which records each write
    /// and the core's app rules of `engine` while the write runs.
    @MainActor final class RecordingStateFile: RuntimeStateFile {
        private let recorder: Recorder
        weak var engine: Engine?

        init(recorder: Recorder) {
            self.recorder = recorder
        }

        func read() async throws -> Data? { nil }

        func write(_ data: Data) async throws {
            recorder.rulesAtStateWrite.append(engine?.state.appRules ?? [])
            recorder.writes.append(.state)
        }

        func setAside() async throws {}
    }

    @MainActor final class RecordingHUD: HUD {
        private let recorder: Recorder

        init(recorder: Recorder) {
            self.recorder = recorder
        }

        func announce(_ text: String) {
            recorder.dispatch(.announce(text))
        }
    }

    private let laptop = Display(
        id: DisplayID(uuid: "37D8832A-2D66-02CA-B9F7-8F30A301B230", index: 0),
        frame: Frame(x: 0, y: 0, width: 1512, height: 982),
        visibleFrame: Frame(x: 0, y: 33, width: 1512, height: 949),
        isMain: true)
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let vimFrame = Frame(x: 600, y: 200, width: 800, height: 500)
    private let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private let terminal12 = LiveBinding(pid: 501, processStart: 5_010, windowID: 12)
    private let terminal = BundleID(rawValue: "com.apple.Terminal")
    private let macBook: Display
    private let dell: Display
    private let trabalho = DisplayProfile(name: "trabalho", rules: [SlotRule(slot: "externo 01", nameContains: "DELL")])
    private let casa = DisplayProfile(name: "casa", rules: [SlotRule(slot: "externo 01", nameContains: "LG")])
    private let scheduler = FakeScheduler()
    private let recorder = Recorder()

    init() {
        var macBook = OwnerDisplays.arrangementA[0]
        macBook.name = "Built-in Retina Display"
        macBook.isBuiltIn = true
        var dell = OwnerDisplays.arrangementA[1]
        dell.name = "DELL P2725HE"
        (self.macBook, self.dell) = (macBook, dell)
    }

    /// A trusted Engine whose saves, state writes, announces and window
    /// calls go to `recorder`; its launch has not been handled.
    private func engine(displays: [Display], windowSystem: FakeWindowSystem, settings: UserSettings) -> Engine {
        let file = RecordingStateFile(recorder: recorder)
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: displays), windowSystem: windowSystem,
            runtimeStateFile: file, bootSession: BootSessionID(rawValue: 1),
            trustSource: FakeTrustSource(initial: true), nativeTilingDetector: FakeNativeTilingDetector(initial: false),
            services: [], hud: RecordingHUD(recorder: recorder), scheduler: scheduler, settings: settings,
            saveSettings: { [recorder] _, fields in recorder.writes.append(.saved(fields)) })
        file.engine = engine
        windowSystem.willCall = { [recorder] in recorder.dispatch(.window($0)) }
        return engine
    }

    /// An Engine on the laptop with Terminal's windows 11 and 12, whose
    /// launch was handled by the step with no loop: the launch's rule and
    /// profile events stay queued, so the core holds no app rule.
    private func loopLessEngine(settings: UserSettings = UserSettings()) async -> Engine {
        let windowSystem = FakeWindowSystem(apps: [
            ObservedApp(
                bundleID: terminal, pid: 501, processStart: 5_010, activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(
                        role: "AXWindow", subrole: "AXStandardWindow", windowID: 11, frame: terminalFrame),
                    WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 12, frame: vimFrame),
                ]))
        ])
        let engine = engine(displays: [laptop], windowSystem: windowSystem, settings: settings)
        engine.watchTrustAndTiling()
        await engine.launching?.value
        let observation = await windowSystem.observe(displays: [laptop], time: scheduler.now)
        await engine.process(
            .launched(persisted: nil, observation: observation, bootSession: BootSessionID(rawValue: 1)))
        return engine
    }

    /// An Engine with no windows on `displays` whose loop has handled its
    /// launch and the launch's rule and profile events.
    private func loopEngine(displays: [Display], settings: UserSettings) async -> Engine {
        let engine = engine(displays: displays, windowSystem: FakeWindowSystem(apps: []), settings: settings)
        engine.start()
        await engine.launching?.value
        _ = await engine.read { _, _ in 0 }
        return engine
    }

    /// Waits for every save and effect started so far. None of them starts another.
    private func settle(_ engine: Engine) async {
        await engine.settingsWriting?.value
        await engine.waitForEffects()
    }

    @Test(.timeLimit(.minutes(1)))
    func `a reorder of a ruled workspace saves and re-handles the rules before the state write, the variants after`()
        async
    {
        let engine = await loopLessEngine(settings: UserSettings(appRules: [AppRule(app: terminal, workspace: 1)]))
        await settle(engine)
        // Only the re-handle gives the core the rule: with the rule already
        // in the core, its own reorder would renumber it whatever the order.
        #expect(engine.state.appRules.isEmpty)
        recorder.clear()

        await engine.process(.reorderWorkspace(.right))
        await settle(engine)

        // `bug-audit-2026-12-01` Issue 10 changes the renumber's entries on
        // purpose; it updates this list in its own change.
        #expect(
            recorder.writes == [
                // Rule: the renumber's save returns before the state write starts.
                .saved([.appRules]),
                .state,
                // Rule: changed variant definitions are saved after the state write.
                .saved([.variants]),
            ])
        // Rule: the re-handle comes before the state write.
        #expect(recorder.rulesAtStateWrite == [[AppRule(app: terminal, workspace: 2)]])
        // Rule (ADR-0005): the step dispatches after its state write.
        #expect(recorder.dispatched == [Dispatched(effect: .announce("Workspace 1 is now 2"), afterStateWrites: 1)])
    }

    @Test(.timeLimit(.minutes(1)))
    func `a variant rename writes the state and then saves the variants`() async {
        let engine = await loopLessEngine()
        await settle(engine)
        recorder.clear()

        await engine.process(.nameVariant(0, to: "Wide", in: WorkspaceID(rawValue: 1)))
        await settle(engine)

        #expect(
            recorder.writes == [
                .state,
                // Rule: changed variant definitions are saved after the state write.
                .saved([.variants]),
            ])
        #expect(recorder.dispatched.isEmpty)
    }

    /// Multiple displays: on built displays only; the owner has not tested
    /// profile choice by hand on two displays.
    @Test(.timeLimit(.minutes(1)))
    func `an observation that chooses another profile writes the state, then saves the variants and the profile`()
        async
    {
        let engine = await loopEngine(
            displays: [macBook], settings: UserSettings(profiles: [trabalho, casa], activeProfile: "casa"))
        defer { engine.finish() }
        await settle(engine)
        recorder.clear()

        await engine.process(.observed(Observation(displays: [macBook, dell])))
        await settle(engine)

        #expect(
            recorder.writes == [
                .state,
                // Rule: the variants follow the display configuration and are saved after the state write.
                .saved([.variants]),
                // Rule: a chosen profile is saved after the state write. Incidental:
                // it is a save of its own after the variants', one log line each.
                .saved([.activeProfile]),
            ])
        // Rule (ADR-0005): the step dispatches after its state write.
        #expect(
            recorder.dispatched == [
                Dispatched(
                    effect: .announce("Built-in + externo 01: no saved arrangement\nProfile: trabalho (DELL P2725HE)"),
                    afterStateWrites: 1)
            ])
    }

    @Test(.timeLimit(.minutes(1)))
    func `a launch whose displays choose the saved profile saves no profile`() async {
        let engine = await loopEngine(
            displays: [macBook, dell], settings: UserSettings(profiles: [trabalho, casa], activeProfile: "trabalho"))
        defer { engine.finish() }
        await settle(engine)

        #expect(engine.state.activeProfile == "trabalho")
        #expect(
            recorder.writes == [
                // The launch's own write.
                .state,
                // Incidental: settings with no variants get the launch's, after its state write.
                .saved([.variants]),
                // Incidental: the profiles event's step writes the state, since the
                // core's profiles count as a change (`runtimeStateChange`) though
                // state.json does not hold them.
                .state,
            ])
        // Rule: only an observation or the profiles event may save the
        // profile, and the launch's profiles event chose the saved one.
        #expect(
            !recorder.writes.contains {
                if case .saved(let fields) = $0 { fields.contains(.activeProfile) } else { false }
            })
    }

    @Test(.timeLimit(.minutes(1)))
    func `the step of a quit restores, then writes the state, and saves nothing`() async {
        let engine = await loopLessEngine()
        await engine.process(.newWorkspace)
        await settle(engine)
        recorder.clear()

        // The step only: `Engine.quit()` may save the variants after it.
        await engine.process(.quit(at: .distantPast))
        await settle(engine)

        // Rule: a quit's step saves no settings.
        #expect(recorder.writes == [.state])
        // Rule: a quit's restores are carried out before its clean-shutdown write.
        #expect(
            recorder.dispatched == [
                Dispatched(effect: .window(.restore(terminal11, terminalFrame)), afterStateWrites: 0),
                Dispatched(effect: .window(.restore(terminal12, vimFrame)), afterStateWrites: 0),
            ])
    }
}
