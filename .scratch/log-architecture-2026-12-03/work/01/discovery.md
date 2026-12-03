# 01 discovery: a quit that replaces the saved arrangement writes one line for it

No `spec.md`. The decisions come from the ticket, README D4 (taken by the filing session, owner to confirm) and the log review (`work/evaluation.md`, cost C6). Lines at b1b32487. `logging-audit-2026-12-02` Issue 20 (bed2862e), which landed on main after it, moves none of them.

`Engine.process` writes the change lines first (`logChanges`, `Engine.swift:538`). Among them is `EventChangeLines.arrangementLines` (`EventChangeLines.swift:71`, `:165-189`, category `events`). Then the `quit` branch calls `logArrangementSavedAtQuit` (`Engine.swift:542`, `Engine+Termination.swift:40-46`, category `termination`). Both check `before.savedArrangements != state.savedArrangements`, and nothing between them changes the state. The audit's throwaway test at 0adecdf6 wrote both lines for one saving quit (the outputs are in the Issue). Since then, `logging-audit-2026-12-02` Issue 11 (f069ca3b) added the `ActionLines` lines at the top of `logChanges` (`:633-636`) and its `hadEffects:` argument; neither line is written for a quit, because `switchTarget(of:)` and `frontWindowRefusal(of:)` return nil for it (`ActionLines.swift:22`, `:46`). Issue 18 (b1b32487) did not touch `Engine.swift`. No test checks the `termination` line. Tests follow the logging-audit `work/24` pattern: an `EventLogFile` in a temp folder, with records read back after `finish()`. Issue 07 of this folder (needs-triage, after 04) would move such tests to an in-memory recorder; until it lands, the file pattern is the one to use.

## Files that change

- `Sources/KokoPlatform/Engine/Engine+Termination.swift:40-46`: delete `logArrangementSavedAtQuit(from:)`, its doc comment and the blank line after it (`:47`).
- `Sources/KokoPlatform/Engine/Engine.swift:542`: delete its call in the `quit` branch (`:541-549`). The `process` doc comment (`:433-445`) is still true.
- `Tests/KokoPlatformTests/EngineQuitSavesArrangementTests.swift`: `launchedEngine()` (`:41-54`) takes an optional `EventLogFile` and passes `eventLog: EventLog(.events, file:)` between `saveSettings:` and `wallClock:` (the init's order, `Engine.swift:236-240`). Write the day file into the test's own `folder`: only `events-*.jsonl` files are read or pruned (`EventLogFile.swift:120-124`, `:160-162`), so `state.json` is untouched, and each test removes the folder in a `defer` (`:84`, `:99`). Read it back as `EngineDispatchTests.records(in:)` does (`:91-96`): `await logFile.finish()`, then `EventLogRecord.records(in: (try? EventLogFile.read(folder: folder)) ?? Data())`. Add one new test.
- `docs/spec/persistence-and-recovery.md`:
  - `:45`: "The termination log names the saved combination." becomes "The quit's change line in category `events` names the replacement (see [Event log](#event-log))." The Event log bullet at `:251` already gives the line's shape, its private part, and that it is written before a quit's restores.
  - `:265`: "and the arrangement saved at quit are queued" becomes "and the quit's change lines are queued".
  - Add the new test to the evidence at `:47`.
  - Leave the other line citations in the evidence at `:47` and `:55` as they are. They were stale before this Issue and are out of scope. At b1b32487: `Engine.swift:478-484` (both) is the processed and effects lines, and the quit branch is `:541-549`; `Engine+Termination.swift:18-68` (`:55`) was set at a33949ee for a 69-line file, which now has 78 lines (`terminate` `:20-38`, `replyToTermination` `:48-69`, `answerTermination` `:71-77`) and will have 70; `AppDelegate.swift:16-20` (both) is now the `url` log, and `applicationShouldTerminate` is `:23-29`; `WorkspaceState+Relaunch.swift:271-276` (`:47`) is inside the `quit` rule's doc comment, and the rule is `:279-284`. No spec cites `Engine.swift` past `:542`, so the deleted line moves no other citation.
- Unchanged: `EventChangeLines.swift` and its tests, `e2e/src/fixtures/events.ts` (`arrangementReplaced` at `:163` already has the shape of the line that stays), `e2e/src/oracles/events.test.ts`, `skills/koko/SKILL.md`, and `Sources/KokoCore/ReadModel/KokoCommandHelp.swift:127` (the `termination` category keeps the quit-timeout line). Issue 06 of this folder (needs-triage) would delete the `changed` fixtures; this Issue needs none of them, so the order of 01 and 06 does not matter.

## Plan (tests first, each seen failing)

1. In `EngineQuitSavesArrangementTests`, add the test `a quit that replaces the saved arrangement writes one line for it, in events, its names private`:
   - Run `saveThenChange`, then `await engine.quit()`, then `await logFile.finish()`, and read the records.
   - From the `#<n> quit …` processed record on, exactly one record has a `privatePart` containing `built-in,externo 01`. Its category is `.events`, its text is `<n> arrangement replaced profile 0 workspaces <expected.workspaces.count>`, and its private part is `pessoal: built-in,externo 01`.
   - There is no `.termination` record.
   - Run it and see it fail on the second record: `termination` `quit saved the arrangement`, as the audit's run wrote it.
2. Delete `Engine.swift:542` and `Engine+Termination.swift:40-47`. Run the new test, `EngineQuitSavesArrangementTests` and `EngineDispatchTests`, and see them pass.
3. Edit the spec sentences and evidence. Run `scripts/lint.sh`. The full suite runs at delivery.

## Decisions taken

- Keep the `events` line and drop the `termination` one: README D4, taken by the filing session, owner to confirm. The change lines already log every saved-arrangement change in one shape (CLI save and remove, the menu, a slot rename, the quit). The `events` line also carries more: the event number (which ties it to `#<n> quit`), `replaced` where the other line says `saved`, the profile index, and the workspace count. The cost: the word `quit` is not in the line, and `koko log --category termination` no longer shows the save. The alternative: keep both lines and add a test for the `termination` one.
- Do not add a `by quit` suffix to arrangement lines (taken by the filing session). The event number already names the quit. Changing the text would touch the pure tests, four e2e fixtures and the spec bullet at `:251`.
- Put the test in `EngineQuitSavesArrangementTests`, not in `EngineDispatchTests`: it already builds a saved arrangement for a quit to replace (taken by the filing session).
- The `:45` sentence points to the Event log section instead of repeating the line's text, so a later wording change to the line costs no edit there (added by the 2026-12-03 audit, from its design review).

## Risks

- Behavior: no change. The save, the restores and the final write are untouched, and the two `state.json` tests in the same file stay.
- D4 awaits the owner. If the owner picks the alternative, this Issue becomes a test of the `termination` line, and Issue 04's count of log places and its pinning test change with it.
- `logging-audit-2026-12-02` Issue 30 (needs-triage) edits the `handle` sites in `Engine.swift`. Other Issues that edit `Engine.process` are in the README's "Other folders" table. A small rebase conflict is possible.
- The two lines were shown by the audit's throwaway test, not by a kept one. The test in step 1 is the first kept test that shows them.
