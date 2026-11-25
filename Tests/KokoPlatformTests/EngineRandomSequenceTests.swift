import KokoCore
import KokoPlatform
import Testing

/// The shell's counterpart of the core's `RandomSequenceTests`: random mixes
/// of trust edges, observation triggers, activations, menu choices, pointer
/// events, held and failing calls, title changes and clock advances, so an
/// interleaving of the Engine's coordination nobody wrote a test for still runs.
@MainActor
struct EngineRandomSequenceTests {
    private static let steps = 1_000

    @Test(.timeLimit(.minutes(2)), arguments: [1, 42, 20_261_117] as [UInt64])
    func
        `a thousand random steps keep the invariants, touch no window untrusted and write the state before its effects`(
            seed: UInt64
        ) async
    {
        let run = RandomEngineRun(seed: seed)

        await run.run(steps: Self.steps)

        #expect(run.inputs.count == Self.steps + 1, "seed \(seed): the run stopped early")
        #expect(run.inputs.last == .quit, "seed \(seed)")
        #expect(run.failures == [])
    }

    @Test(.timeLimit(.minutes(2)), arguments: [1, 42, 20_261_117] as [UInt64])
    func `the same seed gives the same window-system calls and the same final state`(seed: UInt64) async {
        let first = RandomEngineRun(seed: seed)
        let second = RandomEngineRun(seed: seed)

        await first.run(steps: Self.steps)
        await second.run(steps: Self.steps)

        #expect(first.inputs == second.inputs, "seed \(seed)")
        #expect(first.windowSystem.calls == second.windowSystem.calls, "seed \(seed)")
        #expect(first.callSteps == second.callSteps, "seed \(seed)")
        #expect(first.windowSystem.observationCount == second.windowSystem.observationCount, "seed \(seed)")
        #expect(first.windowSystem.windowIDReadCount == second.windowSystem.windowIDReadCount, "seed \(seed)")
        #expect(first.windowSystem.positionWrites == second.windowSystem.positionWrites, "seed \(seed)")
        #expect(first.engine.state == second.engine.state, "seed \(seed)")
    }

    /// Guards the generator: a sequence without a grant, a revocation, an
    /// observation trigger, an activation, a menu switch, a reorder hotkey, a CLI `switch`,
    /// `new`, `template`, `variant`, `save`, `send --window`,
    /// `zone --window` (and one that changed the desk), `rule-set`,
    /// `rule-remove`, `prefer` and `focus-display`, a pointer drag, a
    /// hung or failing call, a title-only change, a clock advance past the
    /// title-write debounce, a window joining on another display than the
    /// main one or a parked window seen there keeping its workspace would
    /// pass the checks without testing them.
    @Test(.timeLimit(.minutes(2)), arguments: [1, 42, 20_261_117] as [UInt64])
    func
        `random steps grant, revoke, trigger scans, activate, switch, drag, hang or fail calls, retitle and pass the debounce`(
            seed: UInt64
        ) async
    {
        let run = RandomEngineRun(seed: seed)

        await run.run(steps: Self.steps)

        let inputs = run.inputs.flatMap { input -> [RandomEngineRun.Input] in
            switch input {
            case .scanHeld(let inner): [input, inner]
            case .together(let first, let second): [first, second]
            default: [input]
            }
        }
        let expected: [(String, (RandomEngineRun.Input) -> Bool)] = [
            ("grant", { $0 == .grant }),
            ("revocation", { $0 == .revocation }),
            (
                "observation trigger",
                {
                    switch $0 {
                    case .windowOpened(isSignalled: true), .windowClosed, .windowMoved, .appLaunched, .appQuit,
                        .displaysChanged, .scanHeld:
                        true
                    default: false
                    }
                }
            ),
            ("activation", { $0 == .appActivated || $0 == .focusChanged }),
            ("menu switch", { $0 == .menuSwitch }),
            ("⌃⌥⌘→ or ⌃⌥⌘←", { $0 == .reorderHotkey }),
            ("koko switch", { $0 == .cliRequest(.switch) }),
            ("koko new", { $0 == .cliRequest(.new) }),
            ("koko template", { $0 == .cliRequest(.template) }),
            ("koko variant", { $0 == .cliRequest(.variant) }),
            ("koko save", { $0 == .cliRequest(.save) }),
            ("koko send --window", { $0 == .cliRequest(.sendWindow) }),
            ("koko zone --window", { $0 == .cliRequest(.zoneWindow) }),
            ("koko focus", { $0 == .cliRequest(.focus) }),
            ("koko rule-set", { $0 == .cliRequest(.ruleSet) }),
            ("koko rule-remove", { $0 == .cliRequest(.ruleRemove) }),
            ("koko prefer", { $0 == .cliRequest(.prefer) }),
            ("koko variant-add", { $0 == .cliRequest(.variantAdd) }),
            ("koko variant-rename", { $0 == .cliRequest(.variantRename) }),
            ("koko variant-delete", { $0 == .cliRequest(.variantDelete) }),
            ("koko seat", { $0 == .cliRequest(.seat) }),
            ("koko unseat", { $0 == .cliRequest(.unseat) }),
            ("koko move-workspace", { $0 == .cliRequest(.moveWorkspace) }),
            ("koko swap", { $0 == .cliRequest(.swap) }),
            ("koko focus-display", { $0 == .cliRequest(.focusDisplay) }),
            ("pointer drag", { $0 == .pointerDrag }),
            ("title-only change", { $0 == .titleChanged }),
            ("clock advance past the debounce", { $0 == .clockAdvanced(isPastTitleWriteDelay: true) }),
        ]
        for (name, matches) in expected {
            #expect(inputs.contains(where: matches), "seed \(seed): no \(name)")
        }
        #expect(run.heldOrFailedCallCount > 0, "seed \(seed): no hung or failing call")
        #expect(run.commandChanges > 0, "seed \(seed): no koko command changed the desk")
        #expect(run.reorders > 0, "seed \(seed): no reorder gave a workspace another number")
        #expect(run.joinsOnAnotherDisplay > 0, "seed \(seed): no window joined on another display")
        #expect(
            run.parkedSeenOnAnotherDisplay > 0,
            "seed \(seed): no parked window seen on another display kept its workspace")
    }
}
