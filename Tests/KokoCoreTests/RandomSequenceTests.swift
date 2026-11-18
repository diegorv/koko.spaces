import KokoCore
import Testing

struct RandomSequenceTests {

    @Test(arguments: [1, 42, 20_261_117] as [UInt64])
    func `a thousand random events keep every invariant and the same seed replays to the same state`(seed: UInt64)
        throws
    {
        let first = try run(seed: seed)
        let second = try run(seed: seed)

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
    /// swapped a tab, got focus, was parked and restored by a switch, was
    /// sent to another workspace, escaped and was parked again, survived a
    /// crash, a quit or a reboot, or was dragged, snapped, placed freely or
    /// dropped on another display, or moved by a new template, in which no
    /// digit switched or found no workspace, or in which build mode was never
    /// entered and left, no workspace renamed or no new workspace cancelled,
    /// would keep the invariants without testing them.
    @Test(arguments: [1, 42, 20_261_117] as [UInt64])
    func
        `random events make windows join, leave, swap tabs, get focus, switch workspaces, by number too, get sent, escape, come back after a crash, a quit or a reboot, drop where they are dragged and follow a new template`(
            seed: UInt64
        ) throws
    {
        var events = RandomEvents(seed: seed)
        var state = WorkspaceState()
        var joins = 0
        var leaves = 0
        var tabSwaps = 0
        var focuses = 0
        var quits = 0
        var rematched = 0
        var crashRelaunches = 0
        var quitRelaunches = 0
        var rebootRelaunches = 0
        var reparks = 0
        var switches = 0
        var numberSwitches = 0
        var missingNumbers = 0
        var sends = 0
        var newWorkspaces = 0
        var cancels = 0
        var buildModeEntries = 0
        var buildModeExits = 0
        var templateMoves = 0
        var renames = 0
        var parks = 0
        var restores = 0
        var arms = 0
        var snaps = 0
        var freeDrops = 0
        var dropsOnAnotherDisplay = 0
        // Three times the other tests' length: drops on another display need
        // a second display and a drag that ends there, which a thousand
        // events do not reach for every seed.
        for step in 1...3_000 {
            let event = try events.next(after: state)
            let before = state
            let effects = state.handle(event)
            events.apply(effects)
            let violations = state.invariantViolations()
            if !violations.isEmpty {
                Issue.record("seed \(seed), step \(step), \(event): \(violations)")
                break
            }
            // A snap's restore is counted as a snap, not as a switch's restore.
            let switchEffects = if case .pointer = event { [Effect]() } else { effects }
            for effect in switchEffects {
                switch effect {
                case .park: parks += 1
                case .restore: restores += 1
                case .focus, .announce: break
                }
            }
            switch event {
            case .observed:
                reparks += effects.count { if case .park = $0 { true } else { false } }
                joins += state.windows.keys.count { before.windows[$0] == nil }
                leaves += before.windows.keys.count { state.windows[$0] == nil }
                tabSwaps += state.windows.values.count {
                    before.windows[$0.key].map(\.binding.windowID) ?? $0.binding.windowID != $0.binding.windowID
                }
            case .activated:
                if state.workspaces.map(\.lastFocused) != before.workspaces.map(\.lastFocused) { focuses += 1 }
            case .launched(let persisted, _, let bootSession):
                guard persisted != nil else { break }
                let kept = state.windows.keys.count { before.windows[$0] != nil }
                if bootSession == before.bootSession {
                    rematched += kept
                    if before.cleanShutdown { quitRelaunches += 1 } else { crashRelaunches += 1 }
                } else {
                    rebootRelaunches += 1
                    #expect(kept == 0, "seed \(seed): a window record survived a reboot")
                }
            case .quit:
                quits += 1
            case .switchTo:
                if state.desk.active != before.desk.active { switches += 1 }
            case .switchToNumber:
                if effects.contains(where: { if case .announce = $0 { true } else { false } }) {
                    missingNumbers += 1
                } else if state.desk.active != before.desk.active {
                    numberSwitches += 1
                }
            case .sendFrontWindow:
                if effects.contains(where: { if case .park = $0 { true } else { false } }) { sends += 1 }
            case .newWorkspace:
                newWorkspaces += 1
            case .cancelNewWorkspace:
                if state.workspaces.count < before.workspaces.count { cancels += 1 }
            case .setBuildMode, .toggleBuildMode:
                if before.desk.view != .building, state.desk.view == .building { buildModeEntries += 1 }
                if before.desk.view == .building, state.desk.view == .normal { buildModeExits += 1 }
            case .chooseTemplate:
                if !effects.isEmpty { templateMoves += 1 }
            case .rename:
                if state.workspaces.map(\.name) != before.workspaces.map(\.name) { renames += 1 }
            case .pointer(.down):
                if state.drag != .idle { arms += 1 }
            case .pointer(.up):
                if !effects.isEmpty {
                    snaps += 1
                } else if state.windows.count < before.windows.count {
                    dropsOnAnotherDisplay += 1
                } else if state.workspaces != before.workspaces {
                    freeDrops += 1
                }
            case .pointer(.dragged), .pointer(.shiftChanged):
                break
            }
        }

        #expect(joins > 0, "seed \(seed)")
        #expect(leaves > 0, "seed \(seed)")
        #expect(tabSwaps > 0, "seed \(seed)")
        #expect(focuses > 0, "seed \(seed)")
        #expect(quits > 0, "seed \(seed)")
        #expect(rematched > 0, "seed \(seed)")
        #expect(crashRelaunches > 0, "seed \(seed)")
        #expect(quitRelaunches > 0, "seed \(seed)")
        #expect(reparks > 0, "seed \(seed)")
        #expect(rebootRelaunches > 0, "seed \(seed)")
        #expect(switches > 0, "seed \(seed)")
        #expect(numberSwitches > 0, "seed \(seed)")
        #expect(missingNumbers > 0, "seed \(seed)")
        #expect(sends > 0, "seed \(seed)")
        #expect(newWorkspaces > 0, "seed \(seed)")
        #expect(cancels > 0, "seed \(seed)")
        #expect(buildModeEntries > 0, "seed \(seed)")
        #expect(buildModeExits > 0, "seed \(seed)")
        #expect(templateMoves > 0, "seed \(seed)")
        #expect(renames > 0, "seed \(seed)")
        #expect(parks > 0, "seed \(seed)")
        #expect(restores > 0, "seed \(seed)")
        #expect(arms > 0, "seed \(seed)")
        #expect(snaps > 0, "seed \(seed)")
        #expect(freeDrops > 0, "seed \(seed)")
        #expect(dropsOnAnotherDisplay > 0, "seed \(seed)")
    }

    private func run(seed: UInt64) throws -> WorkspaceState {
        var events = RandomEvents(seed: seed)
        var state = WorkspaceState()
        for step in 1...1_000 {
            let event = try events.next(after: state)
            events.apply(state.handle(event))
            let violations = state.invariantViolations()
            if !violations.isEmpty {
                Issue.record("seed \(seed), step \(step), \(event): \(violations)")
                break
            }
        }
        return state
    }
}
