# 01 discovery: a quit's two saved-arrangement lines have a test

No `spec.md`. The decisions come from the ticket, README D4 (answered by the owner on 2026-12-03: keep both lines) and the log review (`work/evaluation.md`, cost C6). Lines at b1b32487. `Sources/` and `Tests/` have not changed since. `logging-audit-2026-12-02` Issue 20 (bed2862e) moved docs and e2e a little; the spec lines cited here (`:45`, `:47`, `:265`) were re-read in the files as they are.

Re-checked at b68fe91f (Issues 02, 03, 05, 06, 09, 10 of this folder landed): the quit path is the same, three lines lower. `logChanges` is called at `Engine.swift:541`, the quit branch is `:544-552`, its `logArrangementSavedAtQuit(from: before)` call is `:545`, and `logChanges` is `:635` (the `ActionLines` lines `:639-642`). `EventChangeLines.arrangementLines` is `EventChangeLines.swift:77`, `:172`. `Engine+Termination.swift:40-46`, the spec's `:45`, `:47`, `:265`, `EngineQuitSavesArrangementTests.launchedEngine()` `:41-54` and `EngineDispatchTests.records(in:)` `:92-96` are unchanged. The Engine's init takes `eventLog:` between `saveSettings:` and `flushEventLog:` (`Engine.swift:238-242`). The line references in the sections below are at b1b32487; read them three lower in `Engine.swift` from `:538` on. Step 2's restore uses a saved copy (`Engine.swift.orig`), not `git checkout`.

`Engine.process` writes the change lines first (`logChanges`, `Engine.swift:538`). Among them is `EventChangeLines.arrangementLines` (`EventChangeLines.swift:71`, `:165-189`, category `events`). Then the `quit` branch calls `logArrangementSavedAtQuit` (`Engine.swift:542`, `Engine+Termination.swift:40-46`, category `termination`). Both check `before.savedArrangements != state.savedArrangements`, and nothing between them changes the state. The audit's throwaway test at 0adecdf6 wrote both lines for one saving quit (the outputs are in the Issue). Since then, `logging-audit-2026-12-02` Issue 11 (f069ca3b) added the `ActionLines` lines at the top of `logChanges` (`:633-636`) and its `hadEffects:` argument; neither line is written for a quit, because `switchTarget(of:)` and `frontWindowRefusal(of:)` return nil for it (`ActionLines.swift:22`, `:46`). Issue 18 (b1b32487) did not touch `Engine.swift`. No test checks the `termination` line. Tests follow the logging-audit `work/24` pattern: an `EventLogFile` in a temp folder, with records read back after `finish()`. Issue 07 of this folder (needs-triage, after 04) would move such tests to an in-memory recorder; until it lands, the file pattern is the one to use.

The owner decided to keep both lines. Under README D1 both state a fact read from the states before and after, so the pair is a duplicate writer, not a copy of the quit rule's guard, and the decision is to keep it. This Issue adds the missing test and nothing else.

## Files that change

- `Tests/KokoPlatformTests/EngineQuitSavesArrangementTests.swift`: `launchedEngine()` (`:41-54`) takes an optional `EventLogFile` and passes `eventLog: EventLog(.events, file:)` between `saveSettings:` and `wallClock:` (the init's order, `Engine.swift:236-240`). `eventLog.with(.termination)` (`Sources/KokoPlatform/EventLogFile/EventLog.swift:49-51`) writes the `termination` line to the same file. Write the day file into the test's own `folder`: only `events-*.jsonl` files are read or pruned (`Sources/KokoPlatform/EventLogFile/EventLogFile.swift:119-124`, `:158-162`), so `state.json` is untouched, and each test removes the folder in a `defer` (`:84`, `:99`). Read it back as `EngineDispatchTests.records(in:)` does (`:91-96`): `await logFile.finish()`, then `EventLogRecord.records(in: (try? EventLogFile.read(folder: folder)) ?? Data())`. Add one new test.
- `docs/spec/persistence-and-recovery.md`: the new test's name is added to the evidence at `:47`. Nothing else. The sentences at `:45` ("The termination log names the saved combination.") and `:265` ("and the arrangement saved at quit are queued") stay, and so does the Event log bullet at `:251`.
- Unchanged: everything under `Sources/` (`Engine.swift:542` and `Engine+Termination.swift:40-46` included), `EventChangeLines.swift` and its tests, `e2e/src/fixtures/events.ts`, `e2e/src/oracles/events.test.ts`, `skills/koko/SKILL.md`, and `Sources/KokoCore/ReadModel/KokoCommandHelp.swift:127` (the `termination` category lists the quit-timeout line and this one).
- The other citations in the evidence at `:47` and `:55` were stale before this Issue and stay out of scope. At b1b32487: `Engine.swift:478-484` (both) is the processed and effects lines, and the quit branch is `:541-549`; `Engine+Termination.swift:18-68` (`:55`) was set at a33949ee for a 69-line file that now has 78 lines (`terminate` `:20-38`, `replyToTermination` `:48-69`, `answerTermination` `:71-77`); `AppDelegate.swift:16-20` (both) is now the `url` log, and `applicationShouldTerminate` is `:23-29`; `WorkspaceState+Relaunch.swift:271-276` (`:47`) is inside the `quit` rule's doc comment, and the rule is `:279-284`.

## Plan

This is a test-only Issue on behavior that exists. The test passes when written (a characterization test), so it cannot be seen failing first. Its proof is a mutation that is not committed.

1. In `EngineQuitSavesArrangementTests`, add the test `a quit that replaces the saved arrangement writes its change line in events and its termination line, each with its names private`:
   - Run `saveThenChange`, then `await engine.quit()`, then `await logFile.finish()`, and read the records.
   - Find the `#<n> quit …` processed record (as `EngineDispatchTests.swift:1819` does) and take the records from it on. Take `<n>` from its text.
   - Exactly two of those records have a `privatePart` containing `built-in,externo 01`, in this order. First: category `.events`, level `.notice`, text `<n> arrangement replaced profile 0 workspaces <expected.workspaces.count>`, private part `pessoal: built-in,externo 01`. Second: category `.termination`, level `.notice`, text `quit saved the arrangement`, private part `of built-in,externo 01 in profile pessoal`.
   - No other record from there on has `arrangement` in its text, and none but the second is in category `.termination`.
   - Run it and see it pass.
2. The mutation, local and not committed: delete `logArrangementSavedAtQuit(from: before)` at `Engine.swift:542`, run the test, and see it fail on the missing `termination` record (one record names the combination, not two). Restore the line (`git checkout -- Sources/KokoPlatform/Engine/Engine.swift`), run the test again, and see it pass. Check `git diff --stat -- Sources` is empty.
3. Add the test's name to the evidence at `:47`. Run `scripts/lint.sh` and `EngineQuitSavesArrangementTests` and `EngineDispatchTests`. The full suite runs at delivery.

One commit: `test:`. There is no change under `Sources/KokoCore`, so the rule of a first behavior-only `test:` commit before a core change does not apply.

## Decisions taken

- Keep both lines and test them: README D4, by the owner on 2026-12-03, over the filing session's first pick (drop the `termination` line). The change lines already log every saved-arrangement change in one shape (CLI save and remove, the menu, a slot rename, the quit); the `termination` line is the only line that says `quit` and the only one `koko log --category termination` shows for the save. The cost the owner accepted: one save writes two records (C6).
- Do not add a `by quit` suffix to arrangement lines (taken by the filing session). The event number already names the quit. Changing the text would touch the pure tests, four e2e fixtures and the spec bullet at `:251`.
- Put the test in `EngineQuitSavesArrangementTests`, not in `EngineDispatchTests`: it already builds a saved arrangement for a quit to replace (taken by the filing session).
- The test pins the pair, in order, and that nothing else in `events` or `termination` is written for the save, so a later change to either record has to change a test (README D4: a recorded decision, not an accident).
- The spec sentences stay. They named the `termination` line before and still do.

## Risks

- Behavior: no change. No file under `Sources/` is touched.
- The test passes on first run, so its value rests on the mutation in step 2, which the builder runs once and records in the Issue.
- Issue 04 of this folder moves `logArrangementSavedAtQuit` into `StepLog` with the other step lines. This test is the net for that move on the quit path, in addition to Issue 04's own pinning tests, which keep `termination` among the categories they compare.
- `logging-audit-2026-12-02` Issue 30 (needs-triage) edits the `handle` sites in `Engine.swift`. Other Issues that edit `Engine.process` are in the README's "Other folders" table. This Issue edits no source, so no conflict is possible from it; the spec evidence line at `:47` is a one-name addition.
- Multiple displays: the test uses two fake displays. Nothing here is checked on two real displays.
