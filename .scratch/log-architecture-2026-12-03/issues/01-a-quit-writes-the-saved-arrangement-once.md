# 01: A quit that replaces the saved arrangement writes one line for it, the `events` change line

**Status:** ready-for-agent
**Blocked by:** none

**What to build:** When a quit replaces the active profile's saved arrangement for the connected combination, the day file and the unified log get one line for it: the quit's change line `<n> arrangement replaced profile <i> workspaces <w>` in category `events`, with the profile name and the combination private. The `termination` line `quit saved the arrangement` is no longer written. Nothing else about the quit changes: the save, the restores, the final `state.json` write and the quit-timeout line stay as they are.

Source: the log architecture review ([work/evaluation.md](../work/evaluation.md), cost C6). Discovery: [work/01/discovery.md](../work/01/discovery.md); the options and who reads each line: [work/01/notes.md](../work/01/notes.md).
Decisions: keep the `events` line, drop the `termination` one. The `events` line is the one the change lines write for every saved-arrangement change (CLI, menu, slot rename, quit); it is tested, has an e2e fixture and a spec bullet, and carries the event number, the profile index and the workspace count. No `by quit` suffix: the event number already names the quit.

## Problem and evidence

- **Two lines for one save.** `Engine.process` writes the change lines (`Engine.swift:537`), among them `EventChangeLines.arrangementLines` (`EventChangeLines.swift:71`, `:165-189`), and then the `quit` branch calls `logArrangementSavedAtQuit` (`Engine.swift:541`, `Engine+Termination.swift:40-46`). Both check `before.savedArrangements != state.savedArrangements`, and nothing between them changes the state. Read from the code at 80cca3ff, not run.
- **One of them is untested.** No test has ever checked `quit saved the arrangement`: `git log -G"quit saved the arrangement" -- Tests` finds no commit, and no file under `Tests/` names the line or `logArrangementSavedAtQuit`.
- **The spec names the line that goes.** `docs/spec/persistence-and-recovery.md:45` says "The termination log names the saved combination"; `:263` lists "the arrangement saved at quit" among the lines queued before the flush wait.

Multiple displays: nothing here depends on the number of displays; the combination is a private string either way.

## Acceptance criteria

- [ ] **Test first, seen failing**, in `EngineQuitSavesArrangementTests`: after a quit that replaces the saved arrangement, from the `#<n> quit` record on, exactly one record names the combination. It is in category `events`, its text is `<n> arrangement replaced profile 0 workspaces <w>` and its private part is `<profile>: <combination>`. There is no `termination` record.
- [ ] `logArrangementSavedAtQuit` and its call in the `quit` branch are gone, and nothing else in `Engine.process` moves.
- [ ] The two `state.json` tests in `EngineQuitSavesArrangementTests` and the termination tests in `EngineDispatchTests` pass unchanged.
- [ ] Spec `docs/spec/persistence-and-recovery.md`: at `:45`, "The termination log names the saved combination." becomes "The quit's change line, `<n> arrangement replaced profile <i> workspaces <w>` in category `events` (the profile name and the combination private), names the replacement."; at `:263`, "and the arrangement saved at quit are queued" becomes "and the quit's change lines are queued"; and the new test's name is added to the evidence at `:47`.
- [ ] `EventChangeLines`, its tests, `e2e/src/fixtures/events.ts`, `e2e/src/oracles/events.test.ts` and `skills/koko/SKILL.md` are unchanged.

## Comments

- 2026-12-03: Filed from the log architecture review at 80cca3ff. Line numbers are at that commit. The duplicate was found by reading the code; the test in the first criterion is the first run that shows it. No `E2E:` line: nothing changes on the desk.
