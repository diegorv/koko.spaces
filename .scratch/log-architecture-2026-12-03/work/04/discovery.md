# 04 discovery: the step's log lines leave the body of `Engine.process`

Lines at b1b32487, re-taken by the 2026-12-03 audit (the first version was at 80cca3ff). `logging-audit-2026-12-02` Issues 11 (f069ca3b) and 18 (b1b32487) have landed: 11 put two `ActionLines` calls first in `logChanges` and gave it `hadEffects:`; 18 did not touch `Engine.swift`. Issues 01, 02, 03, 05, 08, 09 and 10 of this folder land first, so re-read `process` at the run's base:
- 01 only adds a test for the quit's `termination` line (README D4: the owner kept it on 2026-12-03); `:542` and `logArrangementSavedAtQuit` stay, and the move takes them;
- 02 adds its drop report to the `handle` call (`:465-467`) and passes it to `logChanges`;
- 03 asks its gate once in `process`, of `before`, passes it to `logChanges` and, with README D6, reads it for the re-park `isSettled` (`:567`);
- 05 adds SW-48 to `docs/swift.md`;
- 08 has `ActionLines.switchLine` take its outcome from the core's switch query (no text change), so `changed`'s first call may take another argument or `changed` another input;
- 09 has `EventChangeLines`' display lines take "displays changed" from 03's gate, so a frame-only change writes a line; the `lines` call in `changed` may change its inputs, and the pinned observation at another resolution gains a display line;
- 10 has `EventLogLine.processed` take its ` not connected` marker from the core instead of its own list of events, so `handled` may take the core's answer as an argument (no text change).

None of 08, 09 and 10 exists as a file yet at this checkout's base; this discovery names them by the titles the owner gave. The run reads what each landed and changes the argument lists below to match.

Re-read also after `bug-audit-2026-12-01` Issue 10 or `change-cost-refactor` Issue 05 (the Issue's Order). This is a pure move: no line's text, private part, order, level or category changes, and no existing test changes.

## Files that change

- New `Sources/KokoPlatform/Engine/StepLog.swift`: an internal `@MainActor struct StepLog` that holds `eventLog`, the `leftAtParkPoint` report with its default (`Engine.swift:176-178`, `:249-253`), the five dedupe states (`:185-195`, `:213-216`), the helpers (`:592-663`) and the quit's saved-arrangement line (`Engine+Termination.swift:40-46`). Its doc says it writes through the Engine's `eventLog` and is not a sink. One method per point; each takes its inputs as arguments, and its doc says what they must hold. `change-cost-refactor` `work/11/discovery.md` cites these names, so keep them:
  - `handled(_:index:queued:before:after:effects:)`: the processed, effects and activation lines (`:473-494`), with `displaysChanged` and `shownChanged` computed inside. 10 may add the core's not-connected answer to it.
  - `changed(by:index:from:to:hadEffects:drop:gate:)`: `ActionLines.switchLine`, then `ActionLines.frontWindowLine` (`:633-636`), then the drag lines (`:637-652`; a `.down` falls through to the rows), the `EventChangeLines` rows, the transitions and the unmanaged lines (`:653-662`), then the invariants (`:605-612`). `drop:` is 02's report from `handle`'s inout overload, nil unless the launched core handled a mouse-up. `gate:` is 03's gate, asked once by `process` of `before`, nil for any other event; `changed` does not ask it, and hands `Transitions` the gate and `after.mainDisplay != nil`, as 03 defines `Transitions.lines`. Use the type names 02 and 03 landed with (their discoveries call them `DropReport` and `ObservationGate`).
  - `quitSaved(before:after:)`: the quit's `termination` line `quit saved the arrangement`, private part `of <combination> in profile <name>` (`:542`; body of `logArrangementSavedAtQuit`, `Engine+Termination.swift:40-46`). It writes when `before.savedArrangements != after.savedArrangements` and `after.activeProfile` is set, through `eventLog.with(.termination)`. `after` is the state the quit left after the re-handle, the one `changed` read. A fact of the two states under D1: no guard of the core is tested again.
  - `dispatching(_:index:dispatcherRunning:)`: the dropped line (`:544`, `:571`, `:585`).
  - `reparked(_:before:after:hadEffects:) -> Bool`: the park-point reports and the `windowsReportedAtParkPoint` update, then `after.isLaunched && stacking.shouldRead`, then `eventHadEffects` (`:574-582`). Its doc says it returns whether the step reads the on-screen list.
  - `stacked(_:in:kokoPID:index:)`: the stacking lines of the list `process` read (`:619-620`).
  - `dispatched(_:)`: `eventHadEffects` after a dispatch that is not an observation's (`:587`).
- `Sources/KokoPlatform/Engine/Engine.swift`:
  - `process` (`:452-590`) calls each of the seven points where the code it replaces sits now, each call with a one-line comment saying why it sits there. `init` builds the `StepLog`.
  - The five properties, the stored `leftAtParkPoint` and the four helpers go.
  - The log sentences of the doc on `process` (`:416-417`, `:433-445`) name the points; their detail moves to `StepLog`'s docs.
  - The window-server read stays in `process` (`let entries = await windowSystem.onScreenWindowList()` before `stacked`).
- `Sources/KokoPlatform/Engine/Engine+Termination.swift`: `logArrangementSavedAtQuit` (`:40-46`, with its doc) goes; the rest of the file (the quit's timeout and flush lines) stays.
- `docs/swift.md`: one sentence appended to SW-48, which Issue 05 adds after SW-28.
- `Tests/KokoPlatformTests/EngineDispatchTests.swift`: pinning tests under `// MARK: Step order`. No existing test or helper is edited; the `changes(of:in:)` filter that skips switch lines (`:983-986`) stays.

## Plan (tests first, each seen failing)

1. At the base, list every log statement of `process` and its helpers in order, and compare the list with `work/04/notes.md`. Add what 02, 03, 08, 09 and 10 changed there (01 changed nothing in `process`). The pinned lists are written once, at that base.
2. Stopped dispatcher (`launchedEngine(loggingTo:settings:pid:trusted:persisted:)` with `trusted: false`, `:73-89`), one or more engines:
   - a relaunch into a repeated number (`:855`: the launch line, then the broken invariant);
   - `newWorkspace`, and an observation that re-parks (`:814`);
   - a scan in which a shown window of the shown workspace is seen at its park point (moved there with `windowSystem.move`) while the scan's effects are dropped (`dispatching`, then `reparked`);
   - `reorderWorkspace` with an app rule (`:989`);
   - an observation at another resolution (the `scaled` display of `:624`; `displays changed`, and after 09 its display line) and a `.focusDisplay` of a display that is not connected (`not connected`);
   - the switch, send and zone scenarios of `:1199`, `:1226` and `:1245`, and a switch during show all (the switch line, then `view showingAll -> normal`; read from the code by the audit, not run);
   - a saving quit (an Engine whose settings have an active profile, as `EngineQuitSavesArrangementTests.swift:48` builds; the quit replaces the stored arrangement): its list holds the processed line, the effects line, the `events` change line `<n> arrangement replaced profile <i> workspaces <w>`, the `termination` line `quit saved the arrangement` and, with the dispatcher stopped, the dropped line. Whether a first quit with an active profile replaces the stored arrangement is inferred, not run: the run checks it, and saves first as `saveThenChange` does (`:62-81`) if it does not;
   - a quit that saves nothing (`:814`'s), which has no `termination` line.
3. Running dispatcher (`launchedEngine(loggingTo:)`):
   - the failed-restore scans of `:1489` (park-point line, then stacking), the activations (`:770-772`), and a snapped drag (`:1096`: armed, drop, then the zone row);
   - a scan in which Terminal does not answer (transitions), then a quiet scan, a changed `onScreenWindowListOverride` and a scan with effects (`eventHadEffects` after `shouldRead`);
   - a step that drops a re-park and reports a park point: after Terminal 11's restore fails (as at `:1407`) and the clock moves on a second, take an observation; send Terminal 12 to a hidden workspace (one made with `createWorkspace`, as at `:1226`), so its park lands at that observation's time; then hand the observation in. The dispatcher writes `dropped park of window <12>: landed after the observation` (the path of `:659`), then the step reports window 11 at its park point. The audit did not build it: if it cannot be built, say so in the PR and mark the constraint unpinned in its comment in `process`;
   - a scan activation that `isReadBeforeKokoParked` keeps from the core, through the loop as `EngineObservingTests.swift:439` builds it (`.debug` processed line, so only the activation line is in the day file);
   - the held write, on an Engine built inline as the test at `:1901` does, with a `FakeTrustSource(initial: true)` the test keeps (`launchedEngine` and `trustedEngine` build theirs inline at `:80` and `:117`, and `Engine.trustSource` is internal). Set `file.holdsWrites`, start `newWorkspace` in a `Task`, wait for `file.writeCount` to grow, call `report(false)`, then `file.release()`, and await the task;
   - one two-display step: `trustedEngine(displays: [laptop, external], loggingTo:)` (`:109-126`, `external` as at `:261`), its launch processed as `launchedEngine()` does (`:130-135`), an on-screen list with windows on both displays, and an observation that reads it: two stacking lines in display-key order.
4. Each test compares the full ordered list of `(category, level, text, privatePart)` for categories `events`, `observing` and `termination` with a literal list. Seen passing at the base, seen failing on each of the seven deliberate swaps the Issue lists (the new one puts the quit's `termination` line before the change lines, and fails the saving quit), each swap reverted. Committed as `test:` before any Sources change, the message naming each swap and the test that failed on it.
5. `StepLog` and the rewiring in one `refactor:` commit, with the SW-48 sentence. Then the typecheck, and `scripts/test-file.sh` on `EngineDispatchTests`, `EngineTrustTests`, `EngineObservingTests`, `EngineRequestTests`, `EngineRandomSequenceTests`, `EngineQuitSavesArrangementTests`, `EventLogLineTests`, `EventChangeLinesTests`, `DragLinesTests`, `StackingLinesTests` and `ActionLinesTests`. `scripts/health.sh` then counts 4 fewer coordination vars in `Engine.swift` (35 at b1b32487: five go, `stepLog` comes).

## Defaults taken (open questions)

- `StepLog` is a struct (SW-36), stored as `@ObservationIgnored private var stepLog`. It is `@MainActor` because it calls the park-point closure. It never suspends and reads no window server; it does write, through `EventLog` (the unified log and the day file's queue), and calls the park-point closure. So the loop's wait on the window list (C7) stays visible in `process`.
- The parameters of `Engine.init` stay the same, so no test setup changes.
- `process` writes one `termination` record, the quit's saved-arrangement line, only in a quit that replaces the saved arrangement; keeping `termination` in the pinned categories pins it, and the saving quit's list holds it after the `events` change line.
- No `StepLog` unit tests: the order lives in `process`, and only Engine tests see it. A recording `EventLog` for tests is Issue 07 of this folder.
- The dropped line keeps reading `isRunning` before each dispatch; the dispatcher reporting its own drop is not adopted (notes, Options).

## Risks

- The dispatcher writes some `events` lines synchronously inside the step: `dispatchReparks` writes `dropped park of window …` (`EffectDispatcher.swift:136`, `:140`), and `dispatch` writes `movePointer…` through `enqueue` (`:215`, `:238`, `:242`). They stay in `EffectDispatcher` and appear in the pinned lists of running steps. They are written only while the dispatcher runs (`guard isRunning`, `:103`, `:121`), and the dropped line only while it is stopped, so they never share a step with it: `dispatching` before or after the dispatch call writes the same records. The `dropped park` lines do pin `reparked` after `dispatchReparks`, in the step of plan 3.
- The held-write step rests on a synchronous revocation, checked by reading at b1b32487. `FakeTrustSource.report(false)` calls the stored handler at once (`FakeTrustSource.swift:21`), which is `trustRead` (`Engine.swift:290`). With trust `.trusted` (the guard at `Engine+Trust.swift:14`), `trustRead(false)` calls `stop()` on every service (`:26`), the effect dispatcher among them (`Engine.swift:268`), and `stop()` sets `isRunning = false` (`EffectDispatcher.swift:92`), with no suspension on the way. For a change other than titles, the step waits at `await writing?.value` (`Engine+RuntimeState.swift:49`), so the revocation lands between `persist`'s start and the dropped check.
- The quit's `termination` line comes after the change lines and invariants of `changed` and before the quit's dropped line, `cancelTitleWrite` and the first `dispatch`. Folded into `changed`, it would move before `didHandle` (code order only). Written after `dispatching`, it would follow the dropped line. The saving quit's list sees the order after `changed` and before the dropped line, and the swap checks it. Before `cancelTitleWrite`, `waitForEffects` and `persist`, and after `didHandle`, is code order: none of them writes a line in the pinned categories.
- `eventHadEffects` must stay after `shouldRead`. If `dispatching` takes it over, an observation reads the list because of its own effects.
- `changed` comes after the re-handle (`:530-537`) and before `didHandle` and the quit branch. `handled` sits before the re-handle by code order only.
- `.debug` processed lines never reach the day file (`EventLog.swift:53-62`), so a reviewer checks their arguments by reading the code.
- Left stale on purpose, so the diff shows no spec change: the `Engine.swift` line citations in `docs/spec/` (`send-and-hotkeys.md:74`; `persistence-and-recovery.md:47`, `:55`; `permissions-and-setup.md:13`, `:119`, `:127`; `parking-and-rescue.md:45`, `:61`, `:69`, `:131`; `build-mode-and-templates.md:31`), ADR-0005's `Engine.swift#L478-L512`, and the `Engine.swift` (`process`) evidence at `persistence-and-recovery.md:269`. `parking-and-rescue.md:131` cites `:216`, which moves to `StepLog.swift`, and `:509`, which is already stale, as are several of the others.
- `change-cost-refactor` Issue 04 (ready-for-agent) changes the inside of `EventLogLine.level` and keeps its inputs, so `handled`'s call keeps its shape whichever lands first; the pinning tests guard it either way.
