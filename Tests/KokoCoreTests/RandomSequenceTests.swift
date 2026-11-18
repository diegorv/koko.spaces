import KokoCore
import Testing

struct RandomSequenceTests {

    @Test(arguments: [1, 42, 20_261_117] as [UInt64])
    func `a thousand random events keep every invariant and the same seed replays to the same state`(seed: UInt64) {
        let first = run(seed: seed)
        let second = run(seed: seed)

        #expect(first == second, "seed \(seed)")
    }

    @Test(arguments: [1, 42, 20_261_117] as [UInt64])
    func `random first launches track windows, some of them left alone`(seed: UInt64) {
        var events = RandomEvents(seed: seed)
        var tracked: [TrackedWindow] = []
        for _ in 1...1_000 {
            var state = WorkspaceState()
            _ = state.handle(events.next())
            tracked += state.windows.values
        }

        #expect(tracked.contains { !$0.isLeftAlone }, "seed \(seed)")
        #expect(tracked.contains { $0.isLeftAlone }, "seed \(seed)")
    }

    private func run(seed: UInt64) -> WorkspaceState {
        var events = RandomEvents(seed: seed)
        var state = WorkspaceState()
        for step in 1...1_000 {
            let event = events.next()
            _ = state.handle(event)
            let violations = state.invariantViolations()
            if !violations.isEmpty {
                Issue.record("seed \(seed), step \(step), \(event): \(violations)")
                break
            }
        }
        return state
    }
}
