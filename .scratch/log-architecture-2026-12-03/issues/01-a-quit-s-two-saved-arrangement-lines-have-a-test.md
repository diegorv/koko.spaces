# 01: A quit's two saved-arrangement lines have a test

**Status:** ready-for-agent
**Blocked by:** none

**What to build:** One test, and no change under `Sources/`. When a quit replaces the active profile's saved arrangement for the connected combination, koko writes two records for it: the change line `<n> arrangement replaced profile <i> workspaces <w>` in category `events` (the profile name and the combination private), and the line `quit saved the arrangement` in category `termination` (`of <combination> in profile <profile>` private). The `events` line has tests; the `termination` line never had one. The new test checks both records, their texts, categories, levels and private parts, and that the quit writes no other record for the save. The pair is then a recorded decision, not an accident. Nothing is removed, and nothing else about the quit changes.

Source: the log architecture review ([work/evaluation.md](../work/evaluation.md), cost C6, which called the two lines a duplicate). Discovery: [work/01/discovery.md](../work/01/discovery.md); the path of a saving quit, who reads each line and the options: [work/01/notes.md](../work/01/notes.md).
Decisions:
- Keep both lines and test them. README D4, by the owner on 2026-12-03, who chose this over dropping the `termination` line (the filing session's first pick, which the audit left for the owner). Both lines state a fact read from the states before and after, so under README D1 this is a duplicate writer, not a copy of the quit rule's guard. The owner accepted the duplicate: `koko log --category termination` keeps showing the save, with the word `quit` in its text, and the `events` line keeps the event number, the profile index and the workspace count.
- The test is a characterization test. The behavior exists already, so it passes when written. Its proof that it can fail is a local mutation, not a red run first: delete the call to `logArrangementSavedAtQuit` (`Engine.swift:542`), see the test fail, restore the call (acceptance criteria below). Taken by the filing session.
- The test goes in `EngineQuitSavesArrangementTests`, not in `EngineDispatchTests`: it already builds a saved arrangement for a quit to replace. Taken by the filing session.
- No `by quit` suffix on arrangement lines, and no change to the spec sentences that name the `termination` line (`docs/spec/persistence-and-recovery.md:45`, `:265`): both stay true. Taken by the filing session.

## Problem and evidence

Lines at b1b32487 (`Sources/` and `Tests/` have not changed since).

- **Two records for one save.** `Engine.process` writes the change lines (`logChanges`, `Engine.swift:538`), among them `EventChangeLines.arrangementLines` (`EventChangeLines.swift:71`, `:165-189`), and then the `quit` branch (`Engine.swift:541-549`) calls `logArrangementSavedAtQuit` (`:542`, `Engine+Termination.swift:40-46`). Both check `before.savedArrangements != state.savedArrangements` (`EventChangeLines.swift:166`, `Engine+Termination.swift:43`), and nothing between them changes the state. A throwaway test the 2026-12-03 audit ran at 0adecdf6 wrote both for one saving quit:
  - `[events/notice] 10 arrangement replaced profile 0 workspaces 3 | private: pessoal: built-in,externo 01`
  - `[termination/notice] quit saved the arrangement | private: of built-in,externo 01 in profile pessoal`

  The path is the same at b1b32487: `logging-audit-2026-12-02` Issue 11 added the `ActionLines` lines at the top of `logChanges` (`:633-636`), which write nothing for a quit, and Issue 18 did not touch `Engine.swift`. The two throwaway outputs are not a kept test; the new test is the first kept one that shows them.
- **One of them is untested.** No test has ever checked `quit saved the arrangement`: `git log -G"quit saved the arrangement" -- Tests` finds no commit, and no file under `Tests/` names the line or `logArrangementSavedAtQuit`. `EngineDispatchTests.swift:1754-1759` keeps the `.termination` records of a quit with no profile and expects only the quit-timeout line, so it cannot notice this line going or changing.
- **The spec names the line.** `docs/spec/persistence-and-recovery.md:45` says "The termination log names the saved combination"; `:265` lists "the arrangement saved at quit" among the lines queued before the flush wait. Both stay as they are. The test makes them checkable.

Multiple displays: the lines' text does not depend on the display count. The test runs on two fake displays (the MacBook and the AW2724HF, `EngineQuitSavesArrangementTests.swift:43`), the only setup in which the combination `built-in,externo 01` exists. No hand check of these lines or of the quit's save on two real displays is recorded (the owner has not hand-tested two displays). The spec's Multiple displays section needs no edit.

## Acceptance criteria

- [ ] **The test** (no change under `Sources/`; it passes when written, and the next criterion is its proof that it can fail), in `EngineQuitSavesArrangementTests`: after a quit that replaces the saved arrangement, from the `#<n> quit` record on, exactly two records name the combination in their private part, in this order:
  - category `events`, level `notice`, text `<n> arrangement replaced profile 0 workspaces <w>`, private part `pessoal: built-in,externo 01`;
  - category `termination`, level `notice`, text `quit saved the arrangement`, private part `of built-in,externo 01 in profile pessoal`.

  No other record from the quit on has a text with `arrangement` in it, and no other record from the quit on is in category `termination`.
- [ ] **Seen passing, and seen able to fail:** the test passes on the unchanged code. Then, locally and not committed, delete `logArrangementSavedAtQuit(from: before)` at `Engine.swift:542`, run the test, and see it fail on the missing `termination` record. Restore the line and run the test again, green. `git diff --stat -- Sources` is empty at the end. The Issue's final comment records both runs.
- [ ] `logArrangementSavedAtQuit` (`Engine+Termination.swift:40-46`) and its call (`Engine.swift:542`) stay as they are, and so do `EventChangeLines` and its tests, `e2e/src/fixtures/events.ts`, `e2e/src/oracles/events.test.ts` and `skills/koko/SKILL.md`.
- [ ] The two `state.json` tests in `EngineQuitSavesArrangementTests` and all of `EngineDispatchTests` pass with no edit to their bodies (their shared helper `launchedEngine()` may gain what the new test needs).
- [ ] Spec `docs/spec/persistence-and-recovery.md`: the sentences at `:45` and `:265` stay as they are. The new test's name is added to the evidence at `:47`.
- [ ] `scripts/lint.sh` passes. The commit is one `test:` commit; there is no change under `Sources/KokoCore`.

## Comments

- 2026-12-03: Filed from the log architecture review at 80cca3ff. Line numbers are at that commit. The review called the two lines a duplicate, and the first filing dropped the `termination` line (README D4, the filing session's pick). No `E2E:` line: nothing changes on the desk.
- 2026-12-03: Audited at b1b32487 (logging-audit 11 and 18 landed). Lines re-taken, and both records shown by a run at 0adecdf6. The filing session's pick to drop the `termination` line was left for the owner to confirm.
- 2026-12-03: The owner answered README D4: keep both lines. The owner chose to keep and test the `termination` line over dropping it. This Issue is now test-only: no deletion, no spec sentence changes, and no change under `Sources/`. Issue 04 moves this line into `StepLog` with the other step lines, and its pinning tests keep `termination` in the categories they compare, so they pin this line too.
- 2026-12-03: [work/01/ticket-review.md](../work/01/ticket-review.md) reviews the first filing, which deleted the `termination` line; D4 superseded it, and its proposals (delete the call, rewrite the spec sentences) are not to be built.
