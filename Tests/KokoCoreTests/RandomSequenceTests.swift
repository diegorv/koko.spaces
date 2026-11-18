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
            _ = state.handle(events.nextLaunched())
            tracked += state.windows.values
        }

        #expect(tracked.contains { !$0.isLeftAlone }, "seed \(seed)")
        #expect(tracked.contains { $0.isLeftAlone }, "seed \(seed)")
    }

    /// Guards the generator: a sequence in which no window ever joined, left,
    /// swapped a tab or got focus would keep the invariants without testing them.
    @Test(arguments: [1, 42, 20_261_117] as [UInt64])
    func `random observations make windows join, leave and swap tabs, and activations focus members`(seed: UInt64) {
        var events = RandomEvents(seed: seed)
        var state = WorkspaceState()
        var joins = 0
        var leaves = 0
        var tabSwaps = 0
        var focuses = 0
        for _ in 1...1_000 {
            let event = events.next()
            let before = state
            _ = state.handle(event)
            switch event {
            case .observed:
                joins += state.windows.keys.count { before.windows[$0] == nil }
                leaves += before.windows.keys.count { state.windows[$0] == nil }
                tabSwaps += state.windows.values.count {
                    before.windows[$0.key].map(\.binding.windowID) ?? $0.binding.windowID != $0.binding.windowID
                }
            case .activated:
                if state.workspaces.map(\.lastFocused) != before.workspaces.map(\.lastFocused) { focuses += 1 }
            case .launched:
                break
            }
        }

        #expect(joins > 0, "seed \(seed)")
        #expect(leaves > 0, "seed \(seed)")
        #expect(tabSwaps > 0, "seed \(seed)")
        #expect(focuses > 0, "seed \(seed)")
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
