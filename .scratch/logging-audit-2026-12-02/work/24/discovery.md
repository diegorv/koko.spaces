# 24 discovery: the Engine writes what each event changed

No `spec.md` in the feature folder; the Issue and `README.md` hold the decisions. Lines at e09eeed2 (Issue 23 merged). Same test pattern as `work/23`: temp-folder `EventLogFile` through `EngineDispatchTests.launchedEngine(loggingTo:)` (`:68-87`), literal e2e fixtures copied from the Swift tests.

## Files that change

- New `Sources/KokoPlatform/Engine/EventChangeLines.swift`:
  - `EventChangeLines.lines(before:after:event:index:) -> [Line]` (pure; `Line` = public text + optional private part), one function per row group of the table;
  - `EventChangeLines.Transitions`, the Engine's own state for P1-118, P1-124, P1-74: `mutating func lines(for: Observation, before:, after:, index:)`.
- `Sources/KokoPlatform/Engine/EventLogLine.swift`: `caseName(_:)`, the first word of the private `kind(_:)`, for `focus display … by <event kind>`.
- `Sources/KokoPlatform/Engine/Engine.swift:466-476` (`process`): after the renumber re-handle, before `didHandle` and the `quit` branch (`:478`), skip `pointer .dragged`/`.shiftChanged`, write each line at notice; then, for `observed`, the transition lines. New stored `changeTransitions`.
- New `Tests/KokoPlatformTests/EventChangeLinesTests.swift`: one pure test per row, one per `via` case, the transitions.
- `Tests/KokoPlatformTests/EngineDispatchTests.swift`: wiring (renumber placement after the re-handle with rules from settings, mouse-down focus, a quiet event writes none, `launched` writes no `joined`, `quit` writes its lines).
- `e2e/src/fixtures/events.ts`, `e2e/src/oracles/events.test.ts`: one literal per new line shape, parsed as `other`.
- `docs/spec/persistence-and-recovery.md:242-256`: one bullet for the change lines.

## Plan (tests first, each seen failing)

1. Pure tests on constructed states (two displays `37D8832A#0`, `9C1F04B2#0`), then `EventChangeLines`.
2. Transition tests, then `Transitions`.
3. Engine wiring tests, then `Engine.process`.
4. e2e fixtures, spec bullet, lint.

## Defaults taken (open questions)

- `burst … closed`: a key that leaves `restoreBursts.startedAt` (its process ended, `prune`), as the table's "read from" says. A burst that times out while its process runs is not written: its open test (`isRestoreBurstOpen`) is internal to the core, and the Issue says no core change. So B5 is answered only for an ended process.
- `launched`: no per-window rows (joined, gone, ws move, left alone, zone) and no display rows (its `before` is the unlaunched state with no displays).
- Display rows fire when the displays' ids or main change (`displays.map(\.id)`); a frame-only change writes none. `displays <a> -> <b>` are counts, `configuration` the raw ids; `reused`/`seeded` cover workspaces that existed before, ids comma-joined, `none` when empty.
- `app rules <x> -> <y>`: the rules' workspace numbers in order (`none` when empty); bundle ids and `switch` private. `preferred displays changed`: slots private.
- Private part only where the table asks: joined and app-answer bundle ids, workspace names on `number`, rules, slots, combination, profile names.
- Transitions: the deferral is read only on a not-ignored observation; the app answers too, and a pid no longer listed is dropped silently. Order of reasons as listed in the Issue.
- Line order: the table's order, transitions after the diff lines.

## Risks

- A variant switch or template apply writes one `zone` line per zoned member: a real change of placement.
- `E2E: quick, displays-01` and manual check 1 are not run by this step.
