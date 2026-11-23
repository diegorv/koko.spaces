VERDICT: APPROVED

## Previous findings (review 2)

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | nit | resolved | `docs/spec/parking-and-rescue.md:69` now cites `Engine.swift:302-305`. At HEAD, :303 is `observation.windowsBeingMoved = effectDispatcher.windowsBeingMoved(observedAt:)` inside the `.observed` block at :302-305. `:125` cites `Engine.swift:138` (the `leftAtParkPoint` property, line 138 at HEAD) and `:349` (`for window in before.windowsLeftAtParkPoint(in: observation) { leftAtParkPoint(window) }`, line 349 at HEAD). All three are correct. |
| 2 | nit | resolved | `docs/spec/switching-and-show-all.md:230` adds one sentence about the kept-stamp trade-off. It matches the code. `Engine+Observing.swift:29` stamps `activationAskedAt` only when `activationAfterScan == nil`, and `:47` sends that stamp. `Engine.swift:359-367` (`isReadBeforeKokoParked`) drops an activation whose window was parked by an event at or after that stamp. So a later real ⌘-Tab to a window a switch parked after the older stamp is dropped while the older scan is still pending. The sentence also says a second ⌘-Tab recovers, which is true: the next request takes a new stamp. |

## Acceptance criteria re-checked

- [met] `docs/spec/displays.md` states that a switch right after a display change acts on the display it names, with its evidence (test names) and its multi-display status. — The fixes do not touch `displays.md` (`git diff 1067196..HEAD --stat` lists only review-2.md, `parking-and-rescue.md` and `switching-and-show-all.md`), so review 2's evidence still holds. The two spec edits agree with it.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0 at HEAD. The fixes change docs only: no source or test file, so they add no targeted test file. Review 2's targeted test files ran on the same code. Deliver runs the full suite.
- [not met] Manual check after install (agent on the owner's Mac, recorded in Comments): the repro above, 5 of 5 in "below" and 5 of 5 in A, and `scripts/smoke.sh parking` passes its six arrangements. This check can run as the first step of Issue 20's session. — Still not done. Only the owner's Mac can run it, and it is planned for Issue 20's session. It does not hold back the verdict.

## Findings

None open, none new.

## Checks run by this re-review

- Typecheck: `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0.
- Tests: none run. The fixes (commit e8bdd13) change two spec files and the review record only, so no test file is added, changed or covers the changed code. Full suite: deliver's to run.
- Regressions and scope: no test deleted or weakened, no source changed. The two spec edits are the ones review 2 asked for. No scope creep.
