# Ticket 01 notes: a quit's two saved-arrangement lines have a test

Written at 80cca3ff by reading the code and git history. The 2026-12-03 audit re-based it on b1b32487 and ran the quit once in a throwaway test at 0adecdf6, which wrote both lines. The owner answered README D4 on 2026-12-03: keep both lines, and test them. Lines at b1b32487.

## Confirmed: two writers for one save

Here is the path of a quit that replaces a saved arrangement (Quit from the menu, or logout through `Engine.terminate`, `Engine+Termination.swift:20-38`):

1. `Engine.quit()` sends `.quit(at: wallClock())` (`Engine.swift:365-366`), and the loop calls `process` (`:387` → `:452`).
2. `before = state` (`:463`). Then `state.handle(event, acceptedFreePlacement:)` (`:467`) runs `WorkspaceState+Handle.swift:230-231`, which runs the `quit` rule (`WorkspaceState+Relaunch.swift:279-284`). The rule calls `saveArrangement(at:)` only when `savedArrangement != nil` and the desk has a window. So when it saves, it replaces the entry for the active profile and the connected combination and never creates one, and `activeProfile` is never nil there (`WorkspaceState+SavedArrangements.swift:13-15`, `:30-54`). A replacement equal to what was saved (same desk, same second: `savedAt` is rounded down to the second, `:50-52`) changes nothing, and then neither line is written.
3. The renumber re-handle (`Engine.swift:530-537`) does not run for `.quit`. Then `logChanges` (`:538`, `:632-663`) first asks `ActionLines` for a switch line and a did-nothing line, and gets none for a quit (`ActionLines.swift:22`, `:46`). It then calls `EventChangeLines.lines` (`EventChangeLines.swift:26-81`). That calls `arrangementLines` (`:71`, `:165-189`), whose guard is `before.savedArrangements != after.savedArrangements` (`:166`). The entry was there before, so the kind is `replaced` (`:184`). The line goes out at the default level, which is notice, in category `events` (`Engine.swift:662`).
4. `logBrokenInvariants` (`:539`, `:605-612`) only reads the state. `didHandle` is a test hook that no source sets (`Engine.swift:175`, `:540`). Then the `quit` branch (`:541`) calls `logArrangementSavedAtQuit(from: before)` (`:542`, `Engine+Termination.swift:42-46`). Its guard is the same comparison plus `state.activeProfile != nil` (`:43`), and step 2 already guarantees an active profile. So it writes in category `termination`, also at notice.
5. Both logs use the same day file: `eventLog.with(.termination)` (`EventLog.swift:49-51`). The app wiring is in `KokoSpacesApp.swift:32-33`, `:75`. Both lines are queued before `waitForEffects` (`Engine.swift:546`) and the flush wait.

So one quit that replaces a saved arrangement writes these records, in this order:

- `#<n> quit queued … effects <e>`
- `effects of <n>: restore …` (only when windows are parked)
- `<n> arrangement replaced profile <i> workspaces <w>`, private `<profile>: <combination>` (category `events`)
- `quit saved the arrangement`, private `of <combination> in profile <profile>` (category `termination`)

The audit's run at 0adecdf6 wrote the last two as `[events/notice] 10 arrangement replaced profile 0 workspaces 3 | private: pessoal: built-in,externo 01` and `[termination/notice] quit saved the arrangement | private: of built-in,externo 01 in profile pessoal`.

The two lines are written under the same condition and say the same thing. The `events` line says more. Under README D1 both state a fact read from the states before and after. Neither tests the quit rule's own guard again (`savedArrangement != nil, !windows.isEmpty`, `WorkspaceState+Relaunch.swift:281`), so this is a second writer of one fact (C6), not a copy of a core rule. The owner decided to keep it.

History:

- d7dcb7e9 (2026-11-30, arrangement-autosave Issue 01) added the `termination` line. At that time it went to the unified log only. Its decision: "one log line on the termination logger says which combination was saved" (`.scratch/archived/arrangement-autosave/issues/01-save-arrangement-on-quit.md:15`).
- 79f713de (logging-audit Issue 22) sent it to the day file and made the names private.
- 4d1f67b2 (2026-12-03, Issue 27) added `arrangementLines`.
- No test has ever checked the `termination` line. `git log -G"quit saved the arrangement" -- Tests` finds no commit; d7dcb7e9 changed tests, but none of them holds the string.

## Who reads each line

`termination`: `quit saved the arrangement` | `of <combination> in profile <profile>`

- Swift tests: none before this Issue; the new test in `EngineQuitSavesArrangementTests` checks it. `EngineDispatchTests.swift:1754-1759` (in the test at `:1741`) keeps only the `.termination` records and expects exactly the quit-timeout line. That test has no profile and no saved arrangement, so this line never appears there; it could not have noticed the line going or changing.
- e2e: none. There is no fixture for it. The oracle reads only `category == "events"` (`e2e/src/oracles/events.ts:120`). `scripts/`, `e2e/scenarios` and `docs/manual-checks.md` name neither the line nor the category.
- Spec, `persistence-and-recovery.md:45`: "The termination log names the saved combination." This depends on the line existing. It stays as it is.
- Spec, `persistence-and-recovery.md:265`: "… and the arrangement saved at quit are queued before that wait, so they reach the file unless the 1 s runs out". This depends on the line being queued before the flush wait, which is also true of the `events` line. It stays as it is.
- `skills/koko/SKILL.md`: none. `:62` describes the quit save, not its log. `:127-129` say how to read koko's log (the unified log at `:127`, `koko log` at `:129`), naming no line.
- `Sources/KokoCore/ReadModel/KokoCommandHelp.swift:127` and `cli.md:80` list the `termination` category. The category lists the quit-timeout line and this one.
- Historical notes that need no change: `.scratch/logging-audit-2026-12-02/report.md:117` and `work/*.md`.

`events`: `<n> arrangement saved|replaced|removed profile <i> workspaces <w>` | `<profile>: <combination>`

- Swift tests: these are pure tests on built states (`EventChangeLinesTests.swift:541-557`, `:559-569`, `:571-588`). They depend on the text and the private part. No Engine test checked this line at a quit before this Issue; the new test does.
- e2e fixtures, `events.ts:162-165` (`arrangementSaved`, `arrangementReplaced`, `arrangementRemoved`, `arrangementNoProfile`): literal copies of the pure test's strings, kept in step by `fixtures.test.ts`. Issue 06 of this folder (needs-triage) would delete them; the new test does not use them.
- e2e oracle test, `oracles/events.test.ts:123-125`: checks that each line parses as `other`. It depends on the text not starting with `#`.
- Spec, `persistence-and-recovery.md:251` (change-line bullet): gives the shape and the profile-index rule, says the line is written "before a quit's restores", and says no launch writes a saved-arrangement line.
- `skills/koko/SKILL.md`: none.

## Options

| Option | Lines that stay | Where a reader finds them | What changes | Trade-offs |
|---|---|---|---|---|
| A. Keep `events`, drop `termination` (the filing session's first pick) | `<n> arrangement replaced profile <i> workspaces <w>` / `<profile>: <combination>` | `koko log` and `koko log --category events`, right after `#<n> quit` and its effects line. The e2e oracle sees it in the unified log and parses it as `other` (already a fixture). `--category termination` no longer shows it. | Delete `Engine.swift:542` and `Engine+Termination.swift:40-46`. Add one Engine test. Change two spec sentences and one evidence line. | One writer for every saved-arrangement change, in one shape, and no new code. The kept line is more exact: it says `replaced` (a quit never creates), and it has the event number, the profile index and the workspace count. Cost: the word `quit` is only in the `#<n>` line the number points to, and `--category termination` no longer shows the save. |
| B. Keep `termination`, drop the `events` line at a quit | `quit saved the arrangement` / `of <combination> in profile <profile>` | `koko log --category termination` only. Missing from `--category events`. The oracle never sees it (it never has). | Add a `.quit` exception to `EventChangeLines.lines` or filter in `Engine`. Add a pure test and an Engine test. The spec bullet `:251` needs an exception. | Adds a special case to the builder meant to compare states the same way every time. The kept line says `saved` for a replacement and has no event number, profile index or count. More code for less information. |
| C. Keep `events`, and add `by <event kind>` to arrangement lines | `<n> arrangement replaced profile <i> workspaces <w> by quit` / same | Same as A. | Everything in A, plus a text change in the builder, its pure tests, four e2e fixtures and spec `:251`. | The line names the quit without the reader looking up the number. That information is already in `#<n> quit`, so this is a lot of churn for little gain. |
| **D. Keep both, and test them** (pick) | Both lines | Both categories: `koko log --category events` shows the change with its number, `--category termination` shows the quit's own save | One test in `EngineQuitSavesArrangementTests`. No source change, no spec sentence change, and one name added to the evidence at `:47`. | No risk to behavior. Every saving quit keeps writing two records (the C6 cost). The `termination` line gets its first test, and the pair becomes a recorded decision: a later change to either record has to change the test. |

Pick: **D**, README D4, decided by the owner on 2026-12-03. The owner chose it over A, the filing session's first pick. A would have removed the second writer but also the only line that says `quit` and the only line `--category termination` shows for the save. Issue 04 counts on D: `logArrangementSavedAtQuit` stays, and Issue 04 moves it into `StepLog` with the other step lines.

## Proposed ticket title

A quit's two saved-arrangement lines have a test

## Behavior to build

No behavior changes. When a quit replaces the active profile's saved arrangement for the connected combination, koko keeps writing two records: the change line `<n> arrangement replaced profile <i> workspaces <w>` in category `events` (profile name and combination private), and `quit saved the arrangement` in category `termination` (`of <combination> in profile <profile>` private). One test checks both, and that the quit writes no other record for the save.

## Acceptance criteria

- [ ] The test, in `EngineQuitSavesArrangementTests`, "a quit that replaces the saved arrangement writes its change line in events and its termination line, each with its names private". From the quit's `#<n> quit` record on:
  - exactly two records' private parts name `built-in,externo 01`;
  - the first is in category `events`, level notice, text `<n> arrangement replaced profile 0 workspaces <w>`, private part `pessoal: built-in,externo 01`;
  - the second is in category `termination`, level notice, text `quit saved the arrangement`, private part `of built-in,externo 01 in profile pessoal`;
  - no other record has `arrangement` in its text, and no other record is in `termination`.
- [ ] It passes on the unchanged code. A local mutation (delete the call at `Engine.swift:542`) makes it fail on the missing `termination` record; the call is restored and the test passes again, and `git diff --stat -- Sources` is empty.
- [ ] Both `state.json` tests in `EngineQuitSavesArrangementTests` and all of `EngineDispatchTests` still pass.
- [ ] `persistence-and-recovery.md`: `:45` and `:265` stay. The new test is in the evidence at `:47`.
- [ ] `Sources/`, `EventChangeLines`, the e2e fixtures and oracle tests, and `skills/koko/SKILL.md` are unchanged.

## What changes

- Line text: none. Both lines keep their text.
- Spec: one evidence entry (`:47`).
- e2e fixtures: none. `changed.arrangementReplaced` (`events.ts:163`) already has the shape of the `events` line, and the `termination` line never had a fixture (the oracle reads only `events`).

## Size

This fits one fresh context window easily: one test, a one-parameter helper change, and one evidence entry.

## Not checked, and risks

- The two lines were shown by the audit's throwaway test at 0adecdf6, not by a kept test. The new test is the first kept one that shows them. Nothing was compiled or run when this note was rewritten for D4: the test's body is described from reading `EngineQuitSavesArrangementTests` and `EngineDispatchTests`, and that it passes comes from the earlier run of the same path.
- A characterization test cannot be seen failing first. Its proof is the local mutation, which the builder runs and records.
- Issue 04 counts on both lines staying (it moves the `termination` one into `StepLog`).
- `logging-audit-2026-12-02` Issue 30 (needs-triage) edits the `handle` sites in `Engine.swift`; the README's "Other folders" table lists the other Issues that edit `Engine.process`. This Issue edits no source, so it causes no conflict.
- Unrelated and out of scope: the evidence at spec `:47` and `:55` cites `Engine.swift:478-484` for the quit, but the quit branch is now at `:541-549`, and `:55` cites `Engine+Termination.swift:18-68`, set for a 69-line file at a33949ee. The discovery lists these and two more with their current numbers.
