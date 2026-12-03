# 01 discovery: a quit that replaces the saved arrangement writes one line for it

No `spec.md`. The decisions come from the ticket and from the log review (`work/evaluation.md`, cost C6). Lines at 80cca3ff. I confirmed the duplicate by reading the code path. `Engine.process` writes the change lines first (`Engine.swift:537`). Among them is `EventChangeLines.arrangementLines` (`EventChangeLines.swift:71`, `:165-189`, category `events`). Then the `quit` branch calls `logArrangementSavedAtQuit` (`Engine.swift:541`, `Engine+Termination.swift:40-46`, category `termination`). Both check `before.savedArrangements != state.savedArrangements`, and nothing between them changes the state. No test checks the `termination` line. Tests follow the logging-audit `work/24` pattern: an `EventLogFile` in a temp folder, with records read back after `finish()`.

## Files that change

- `Sources/KokoPlatform/Engine/Engine+Termination.swift:40-46`: delete `logArrangementSavedAtQuit(from:)` and its doc comment.
- `Sources/KokoPlatform/Engine/Engine.swift:541`: delete its call in the `quit` branch. The `process` doc comment (`:433-444`) is still true.
- `Tests/KokoPlatformTests/EngineQuitSavesArrangementTests.swift`: `launchedEngine()` (`:41-54`) takes an optional `EventLogFile` and passes `eventLog: EventLog(.events, file:)` between `saveSettings:` and `wallClock:`. Add one new test.
- `docs/spec/persistence-and-recovery.md`:
  - `:45`: replace "The termination log names the saved combination." with a sentence naming the quit's `events` change line `<n> arrangement replaced profile <i> workspaces <w>`, with the profile name and combination private.
  - `:263`: change "and the arrangement saved at quit are queued" to "and the quit's change lines are queued".
  - Add the new test to the evidence at `:47`.
- Unchanged: `EventChangeLines.swift` and its tests, `e2e/src/fixtures/events.ts` (`arrangementReplaced` at `:163` already has the shape of the line that stays), `e2e/src/oracles/events.test.ts`, `skills/koko/SKILL.md`, and `KokoCommandHelp.swift:127` (the `termination` category keeps the quit-timeout line).

## Plan (tests first, each seen failing)

1. In `EngineQuitSavesArrangementTests`, add the test `a quit that replaces the saved arrangement writes one line for it, in events, its names private`:
   - Run `saveThenChange`, then `engine.quit()`, then `logFile.finish()`, and read the records.
   - From the `#<n> quit …` processed record on, exactly one record has a `privatePart` containing `built-in,externo 01`. Its category is `.events`, its text is `<n> arrangement replaced profile 0 workspaces <expected.workspaces.count>`, and its private part is `pessoal: built-in,externo 01`.
   - There is no `.termination` record.
   - Run it and see it fail on the second record: `termination` `quit saved the arrangement`.
2. Delete `Engine.swift:541` and `Engine+Termination.swift:40-46`. Run the new test, `EngineQuitSavesArrangementTests` and `EngineDispatchTests`, and see them pass.
3. Edit the spec sentences and evidence. Run `scripts/lint.sh`. The full suite runs at delivery.

## Defaults taken (open questions)

- Keep the `events` line and drop the `termination` one. The change lines already log every saved-arrangement change in one shape (CLI save and remove, the menu, a slot rename, the quit). The `events` line also carries more: the event number (which ties it to `#<n> quit`), `replaced` where the other line says `saved`, the profile index, and the workspace count. The cost: the word `quit` is not in the line, and `koko log --category termination` no longer shows the save.
- Do not add a `by quit` suffix to arrangement lines. The event number already names the quit. Changing the text would touch the pure tests, four e2e fixtures and the spec bullet at `:251`.
- Put the test in `EngineQuitSavesArrangementTests`, not in `EngineDispatchTests`: it already builds a saved arrangement for a quit to replace.

## Risks

- Behavior: no change. The save, the restores and the final write are untouched, and the two `state.json` tests in the same file stay.
- `logging-audit-2026-12-02` Issue 30 (needs-triage) edits the `handle` sites in `Engine.swift`, and Issue 20 there (ready-for-agent) edits the spec's Event log section. A small rebase conflict is possible.
- Not run live: the two lines are read from the code. The test in step 1 is the first run that shows them.
