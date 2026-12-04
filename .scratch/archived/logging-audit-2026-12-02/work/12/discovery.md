# 12 discovery: a launch says whether it resumed, and what became of each saved window

No `spec.md` in the feature folder; the Issue and `README.md` hold the decisions. Lines at 7406ae25 (Issue 28 merged). Repeats `work/24` and `work/28` (pure tests on built states, literal e2e fixtures copied from the Swift tests, a temp-folder `EventLogFile` Engine test); only what differs is listed.

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift`: new `package var isResumable` (a main display that shows a workspace); `WorkspaceState+Handle.swift:56-57`'s guard uses it.
- `Sources/KokoPlatform/Engine/EventChangeLines.swift` `lines` (`:24-70`):
  - for `launched`, a first line `launch <resumed | fresh: no state | fresh: damaged> boot … [previous run …] displays <p> -> <m> windows rematched <r> places <q> forgotten <f>[ observation locked | no displays]`, all read from the event's `persisted`, `observation`, `bootSession` and `after`;
  - on a resumed launch, `windowLines`, `placeLines` and `returningLines` run with `persisted` as `before`; a fresh launch keeps today's skip;
  - the gone-window branch of `windowLines` (`:186-205`) moves into one `fate` helper, so the counts and the lines classify alike (rematched + places + forgotten = persisted windows).
- `Sources/KokoPlatform/Engine/EffectDispatcher.swift:156-160`: new `windowsQueuedOrInFlight()` (sorted keys of each lane's current and pending moves); `windowsBeingMoved` reuses it.
- `Sources/KokoPlatform/Engine/Engine+Termination.swift:18-24`: `terminate` notes `scheduler.now`; the timeout line becomes `quit restores unfinished at the timeout after <ms> ms, windows <k,…|none> queued or in flight; terminating` (category `termination`, notice as today).
- Tests: `EventChangeLinesTests` (pure launch tests; `the launch writes no line per window` now looks for ` window ` lines, since the launch line says `windows`), `EngineDispatchTests` (a resumed launch read back from the day file; the quit timeout with pid 501 hung).
- `e2e/src/fixtures/events.ts` `changed`: the launch and fate literals; `oracles/events.test.ts:113` already parses every `changed` fixture as `other`. A `termination` literal for the quit-timeout line, in the same list.
- `docs/spec/persistence-and-recovery.md:251` and the quit-timeout sentence of the day-file paragraph.

## Plan (tests first, each seen failing)

1. Pure launch tests (each fate, fresh, damaged, boot unknown/other, crashed, locked, no displays); run, see them fail; then `isResumable` and `EventChangeLines`.
2. Engine launch test; quit-timeout test; see the latter fail; then the accessor and the line.
3. e2e fixtures, spec, lint, targeted checks.

## Defaults taken

- `fresh: damaged` is a persisted state the guard refuses; an unreadable file is already set aside and gives `persisted: nil`, so `fresh: no state` (its set-aside line says why).
- `boot unknown` also when there is no state. A fresh launch counts every persisted window `forgotten`, so the sum holds.
- A re-matched window still writes `left alone`/`back` when that changed (Issue 24's window lines); the Issue's "no window line" is about `joined`.
- The launch line comes first among the launch's change lines; display-change, shown, zone, workspace and arrangement lines stay skipped on every launch.

## Risks

- Multi-display: `displays <p> -> <m>` and `display gone` at launch are tested on built states only; no two-display reboot trace.
