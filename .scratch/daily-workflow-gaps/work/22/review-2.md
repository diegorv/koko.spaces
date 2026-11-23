VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | blocker | resolved | `Engine+Observing.swift:28-31` stamps `activationAskedAt` only when no activation is pending, and `:44-47` sends that stamp, whichever scan sends the activation. Revocation (`:82`) clears `activationAfterScan`, so the next request takes a new stamp. Probe: I put `Engine+Observing.swift` back to a19a15e and ran EngineEveryDisplayTests. Exit 1, and only the "sent by a newer plain scan" case failed, at :1010, :1012 and :1014 (`shown` is not 3, 31 restored, 31 on screen). These are the review's 3 expectations. At HEAD it passes. |
| 2 | major | resolved | `docs/spec/parking-and-rescue.md:59` now says a display change's re-assert parks never count toward the cap, and that the first settled observation caps them again. `:67` says the re-assert's park is sent and replaces the pending move. `:61` points at `Engine.swift:343-348`, which is the `isSettled`/`wereParked`/`dispatchReparks` block at HEAD. All three agree with `displays.md`. |
| 3 | minor | resolved | `EngineDispatchTests.swift:306-339` pins both halves: 5 uncapped parks over four display changes, then 3 settled re-parks and a 4th that is capped and reported. Probe: with `isSettled` replaced by `true` (reverted afterwards), EngineDispatchTests exits 1 and fails 4 expectations (:326, :327, :335, :338). |
| 4 | minor | resolved | `moveTheExternalBelow` now moves 31 and 41 by the display's offset (`EngineEveryDisplayTests.swift:823-846`). `.switchBetweenTwoObservations` captures the arrangement-A frames, then calls `macOSMovesTheExternalsWindows` after the switch and before the second `requestScan()` (`:902-913`), so that scan sees macOS's moves on top of koko's park. All 6 order × display cases pass. |
| 5 | nit | resolved | `Engine.swift:308-310` drops every `parkedByEvent` entry whose window is no longer parked, after every event, observations included. Observation parks still add no entry. Probe: I put the old filter back (non-observation events only, pruned only when the window leaves the state) and ran EngineEveryDisplayTests. Exit 1, and only the new test "an activation of a window a switch parked and a switch back restored shows its workspace after the unplug parks it" failed (:1050, :1057). At HEAD it passes. |

## Acceptance criteria

- [met] Test first (SW-20): a core or Engine test reproduces a switch lost after a display change on fixture A ("below" or A), naming the order of events that loses it. It fails before the fix. — Unchanged from review 1. The `ActivationScan` argument adds a named order ("sent by a newer plain scan"). It fails with the a19a15e `Engine+Observing.swift` (3 expectations) and passes at HEAD.
- [met] After the fix, a switch of either display sent after a display change, in each order the test covers, takes effect: `desk.shown` names the new workspace, and the display's former windows are parked at its corner and stay parked. — At HEAD, EngineEveryDisplayTests exits 0 (15 tests): the 6 order × display cases, with the between-observations order now seeing macOS's moves, and both activation cases. Review 1's blocker order (a newer plain scan sends the activation) now holds too.
- [met] Guards pass unchanged: `DisplayChangeKeepsWorkspacesTests`, `DisplayChangeTests` (a configuration seen before uses its stored arrangement), `OwnerDisplayChangeTests`, and the `RandomSequenceTests` counters `unplugHides` and `replugRestores` > 0. — The fixes (`git diff a19a15e..HEAD --stat`) touch no Sources/KokoCore file and none of these test files. Their pass in review 1 still holds for the core. EngineRandomSequenceTests passes at HEAD (exit 0).
- [met] `docs/spec/displays.md` states that a switch right after a display change acts on the display it names, with its evidence (test names) and its multi-display status. — `displays.md:224` covers the newer-scan and un-park cases. The evidence names the renamed activation test (both cases), the un-park test and the new EngineDispatchTests case. Its line references (`Engine.swift:307-315`, `:343`, `:359-367`, `Engine+Observing.swift:28-47`) match HEAD.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0. The targeted test files listed below all exit 0. Deliver runs the full suite.
- [not met] Manual check after install (agent on the owner's Mac, recorded in Comments): the repro above, 5 of 5 in "below" and 5 of 5 in A, and `scripts/smoke.sh parking` passes its six arrangements. This check can run as the first step of Issue 20's session. — Still not done. Only the owner's Mac can run it, and it is planned for Issue 20's session. It does not hold back the verdict.

## Findings

1. **nit**: `docs/spec/parking-and-rescue.md:69` and `:125`. The Engine.swift line references point at the wrong lines. `:69` cites `Engine.swift:251-254`, but the `windowsBeingMoved` hand-off is now at `:302-305`. `:125` cites `:149-153` and `:279`, but the `leftAtParkPoint` property is at `:138` and the report loop at `:349`. They were already off on main (`windowsBeingMoved` at main :262), and this branch shifted them further. Fix: point them at `Engine.swift:302-305` and `Engine.swift:138`, `:349`.
2. **nit**: `docs/spec/switching-and-show-all.md:230`. Because the earliest stamp is kept, a real ⌘Tab to a window a switch just parked is also dropped while an older activation's scan is still pending. The fix report names this trade-off, but the spec item only says "within the same scan", and the trade-off is not spelled out anywhere. It is rare and recoverable with a second ⌘Tab. Fix: add one sentence to that known-limitation item.

## Checks run by this re-review

- Typecheck: `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0.
- Test files, each through `scripts/test-file.sh` with the exit status read directly: EngineEveryDisplayTests, EngineDispatchTests, EngineObservingTests, EngineRandomSequenceTests, EnginePointerTests and EngineTests all exit 0. These are the files the fixes change, plus those that cover `Engine.swift` and `Engine+Observing.swift`.
- Probes (temporary, each reverted with `git checkout HEAD -- Sources`): the a19a15e `Engine+Observing.swift`, the old `parkedByEvent` filter, and `isSettled = true`. Results are in the table above. The worktree was clean afterwards.
- Regressions and scope: the fixes deleted or weakened no test. The activation test keeps its 3 expectations and gains a case. The changed files are the Engine, its tests and the three spec files the findings named. No scope creep.
- Full suite: not run. Deliver runs it.

## Resolution

1. Accepted. `docs/spec/parking-and-rescue.md:69` now cites `Engine.swift:302-305` (the `windowsBeingMoved` hand-off) and `:125` cites `Engine.swift:138` (`leftAtParkPoint`) and `:349` (the report loop), checked against HEAD.
2. Accepted. The known-limitation item in `docs/spec/switching-and-show-all.md:230` now says that, because the earliest pending activation's stamp is kept, a real ⌘-Tab to a window a switch just parked is also dropped while an older activation's scan is pending, and that a second ⌘-Tab recovers.
