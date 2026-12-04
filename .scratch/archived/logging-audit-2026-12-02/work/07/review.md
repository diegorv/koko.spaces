VERDICT: APPROVED

## Acceptance criteria

- [met] **Dropped:** an event that produced effects while the dispatcher is not running writes one `effects of <n> dropped: dispatcher stopped (<k>)` line at notice, after its `effects of <n>:` line, with the same `<n>` and `<k>` equal to its number of effects. This holds for a command, an observation and a quit. — `Engine.logIfDropped` (Sources/KokoPlatform/Engine/Engine.swift:581-584) logs at the default level (`.default`, notice) and runs synchronously right before each of the three hand-offs (`:530` quit, `:557` `dispatchReparks`, `:571` `dispatch`), all after the effects line at `:471`, with no `await` between the check and the hand-off. The test `a stopped dispatcher's drop is named after the effects line of a command, an observation and a quit` (Tests/KokoPlatformTests/EngineDispatchTests.swift:792-817) requires newWorkspace, observed and quit to be effectful, and checks order, `<n>`, `<k>`, level and one line per event. Mutation: deleting the observation call (`:557`) made that test fail with 3 issues; restored.
- [met] **Not dropped:** while the dispatcher runs, no such line is written. An event with no effects writes none, running or not. — The guard is `!effects.isEmpty, !effectDispatcher.isRunning`. The test `a running dispatcher drops nothing, so no dropped-effects line is written` (EngineDispatchTests.swift:819-828) covers the running case. Mutation: removing `!effects.isEmpty` failed the untrusted test at `:815` (the count is exactly the number of effectful events), so the zero-effect events of the untrusted launch exercise the "not running" half; restored.
- [met] **No oracle prefix:** the line starts with none of the oracle's prefixes. — The text starts with `effects of` (EventLogLine.swift:127-129). The oracle's patterns are `^#(\d+) `, `^(hotkey|url) `, `^announce on`, `^dropped park of window` (e2e/src/oracles/events.ts:37-40). `a dropped-effects line parses as other, never as a processed event or a dropped park` (e2e/src/oracles/events.test.ts:103-105) passes.
- [met] **Tests, written first and seen failing:** — All three are present. Pure function: EventLogLineTests.swift:503-505. Engine wiring: a temp-folder `EventLogFile` with `FakeWindowSystem`, untrusted (`FakeTrustSource(initial: false)`), and a trusted run that writes none (EngineDispatchTests.swift:792-828). Oracle: a fixture in e2e/src/fixtures/events.ts:81-85, parsed as `other`. I did not see them fail first; the build report says it did. My two mutations show the wiring test can fail.

## Checks run

- Typecheck `swift build --build-tests && scripts/lint.sh` under `relay timeout 540`: exit 0.
- `scripts/test-file.sh Tests/KokoPlatformTests/EventLogLineTests.swift`: exit 0 (61 tests, including the new one).
- `bun test src/oracles/events.test.ts src/fixtures/` (cwd e2e): exit 0 (13 pass, 2 files).
- From relay records, passed at this tree: `scripts/test-file.sh Tests/KokoPlatformTests/EngineDispatchTests.swift` and `bun run typecheck` (cwd e2e).
- Two mutation runs of EngineDispatchTests.swift, each failing as expected (exit 1). Engine.swift was restored from a saved copy each time, and the worktree is clean.
- 1 test file is cited from a record (EngineDispatchTests.swift). I ran 3 test files: EventLogLineTests.swift, e2e/src/oracles/events.test.ts and e2e/src/fixtures/. My test verdict rests on these four, plus the two mutation runs. No command hit its bound (no exit 124). The full suite is left to the ship driver.
- Scope: the diff touches only the Engine call sites, `isRunning` (now `private(set)`), the new pure function, its tests, the e2e fixture and oracle test, and the spec bullet. There is no scope creep, and the dispatcher's behavior is unchanged.

## Findings

1. nit — docs/spec/persistence-and-recovery.md:248: "This covers a command, an observation's re-parks and the quit's restores." The `<k>` of an observation counts all its effects, not only its re-parks, because `dispatchReparks` also takes the observation's other effects. Fix: "an observation's effects (its re-parks among them)".

## Resolution

1. Fixed: the bullet at docs/spec/persistence-and-recovery.md:248 now reads "an observation's effects (its re-parks among them)".
