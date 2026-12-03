# 01: A quit that replaces the saved arrangement writes one line for it, the `events` change line

**Status:** ready-for-agent
**Blocked by:** none

**What to build:** When a quit replaces the active profile's saved arrangement for the connected combination, the day file and the unified log get one line for it: the quit's change line `<n> arrangement replaced profile <i> workspaces <w>` in category `events`, with the profile name and the combination private. The `termination` line `quit saved the arrangement` is no longer written. Nothing else about the quit changes: the save, the restores, the final `state.json` write and the quit-timeout line stay as they are.

Source: the log architecture review ([work/evaluation.md](../work/evaluation.md), cost C6). Discovery: [work/01/discovery.md](../work/01/discovery.md); the options and who reads each line: [work/01/notes.md](../work/01/notes.md).
Decisions: README D4, taken by the filing session and awaiting the owner's confirmation, keeps the `events` line and drops the `termination` one, at the cost that `koko log --category termination` no longer shows the save and the word `quit` is only in the `#<n> quit` line the number points to; the alternative is to keep both lines and add a test for the `termination` one. The `events` line is the one the change lines write for every saved-arrangement change (CLI, menu, slot rename, quit); it is tested, has an e2e fixture and a spec bullet, and carries the event number, the profile index and the workspace count. No `by quit` suffix, since the event number already names the quit: taken by the filing session. The spec sentence at `:45` points to the Event log section instead of repeating the line's text: added by the 2026-12-03 audit.

## Problem and evidence

Lines at b1b32487.

- **Two lines for one save.** `Engine.process` writes the change lines (`logChanges`, `Engine.swift:538`), among them `EventChangeLines.arrangementLines` (`EventChangeLines.swift:71`, `:165-189`), and then the `quit` branch (`Engine.swift:541-549`) calls `logArrangementSavedAtQuit` (`:542`, `Engine+Termination.swift:40-46`). Both check `before.savedArrangements != state.savedArrangements` (`EventChangeLines.swift:166`, `Engine+Termination.swift:43`), and nothing between them changes the state. A throwaway test the 2026-12-03 audit ran at 0adecdf6 wrote both for one saving quit:
  - `[events/notice] 10 arrangement replaced profile 0 workspaces 3 | private: pessoal: built-in,externo 01`
  - `[termination/notice] quit saved the arrangement | private: of built-in,externo 01 in profile pessoal`

  The path is the same at b1b32487: `logging-audit-2026-12-02` Issue 11 added the `ActionLines` lines at the top of `logChanges` (`:633-636`), which write nothing for a quit, and Issue 18 did not touch `Engine.swift`. Under README D1 both lines state a fact read from the states before and after; this is a duplicate writer, not a copy of the quit rule's guard.
- **One of them is untested.** No test has ever checked `quit saved the arrangement`: `git log -G"quit saved the arrangement" -- Tests` finds no commit, and no file under `Tests/` names the line or `logArrangementSavedAtQuit`.
- **The spec names the line that goes.** `docs/spec/persistence-and-recovery.md:45` says "The termination log names the saved combination"; `:265` lists "the arrangement saved at quit" among the lines queued before the flush wait.

Multiple displays: the line's text does not depend on the display count. The new test runs on two fake displays (the MacBook and the AW2724HF, `EngineQuitSavesArrangementTests.swift:43`), the only setup in which the combination `built-in,externo 01` exists. No hand check of this line or of the quit's save on two real displays is recorded. The spec's Multiple displays section needs no edit.

## Acceptance criteria

- [ ] **Test first, seen failing**, in `EngineQuitSavesArrangementTests`: after a quit that replaces the saved arrangement, from the `#<n> quit` record on, exactly one record names the combination. It is in category `events`, its text is `<n> arrangement replaced profile 0 workspaces <w>` and its private part is `pessoal: built-in,externo 01`. There is no `termination` record.
- [ ] `logArrangementSavedAtQuit` (`Engine+Termination.swift:40-46`, doc comment included) and its call in the `quit` branch (`Engine.swift:542`) are gone, and nothing else in `Engine.process` moves.
- [ ] The two `state.json` tests in `EngineQuitSavesArrangementTests` and all of `EngineDispatchTests` pass unchanged.
- [ ] Spec `docs/spec/persistence-and-recovery.md`: at `:45`, "The termination log names the saved combination." becomes "The quit's change line in category `events` names the replacement (see [Event log](#event-log))."; at `:265`, "and the arrangement saved at quit are queued" becomes "and the quit's change lines are queued"; and the new test's name is added to the evidence at `:47`. The other line citations in the evidence at `:47` and `:55` stay as they are (out of scope; the discovery lists them).
- [ ] `EventChangeLines`, its tests, `e2e/src/fixtures/events.ts`, `e2e/src/oracles/events.test.ts` and `skills/koko/SKILL.md` are unchanged.

## Comments

- 2026-12-03: Filed from the log architecture review at 80cca3ff. Line numbers are at that commit. The duplicate was found by reading the code; the test in the first criterion is the first run that shows it. No `E2E:` line: nothing changes on the desk.
- 2026-12-03: Audited at b1b32487 (logging-audit 11 and 18 landed). Lines re-taken and the duplicate is now shown by a run; the decision cites README D4 for the owner to confirm, and the spec sentence at `:45` points to the Event log section instead of repeating the line's text.
