VERDICT: APPROVED

Reviewed `git diff main...HEAD` (3039396..38e5390) in the worktree, against the Issue file, the specs it names, and the code it changes.

## Acceptance criteria

- [met] Test first: a core test where a free window is restored by koko, the next observation shows the app put it at another size, and a later switch away and back restores it at the app's size. It fails before the change. — `OtherAppMovesTests."a free window whose app answers koko's restore at another size comes back at that size"` (Tests/KokoCoreTests/OtherAppMovesTests.swift:124): switch away and back, the answer is 1000 wide instead of 800, and the next switch back restores 1000 and the placement is `.free(settled)`. I checked that it fails before the change by putting main's `WorkspaceState+Observed.swift` back in the worktree for one run (restored afterwards; the worktree is clean). It failed at :136 and :137, and the AW2724HF test failed at :351. Commit 57c2683 adds the test before the fix in 1726186.
- [met] A core test: when the app answers with exactly koko's frame, nothing changes; a zoned window that answers with another size still goes back to its zone. — `"an app answering koko's restore with koko's own frame changes nothing"` (:142) checks that the placements are unchanged and the next restore is the same frame. `"a zoned window whose app answers koko's restore at another size goes back to its zone"` (:169) answers 700 wide for the right-half zone, and the next switch restores `rightHalf`. Both pass.
- [met] The specs say a free window keeps the frame its app settles on after a restore. — docs/spec/zones-drag-and-snap.md:103 ("A free window also keeps the frame its app settles on after koko restores it", the exceptions for equal and mapped answers, no loop, zoned windows), with the evidence at :105 and the known limitation at :204. docs/spec/displays.md:61 (on the display its free placement is centred on, the frame the app settles on becomes its placement) and its evidence at :63. One stale sentence elsewhere, see finding 1.
- [met] The typecheck check and the full suite pass. — I ran `swift build --build-tests` (exit 0) and `scripts/lint.sh` (exit 0) myself. The targeted test files pass, see "Checks run" below. The full suite is deliver's to run.
- [not met] Manual check after install (agent on the owner's Mac, recorded in Comments): the owner's T3 Code window (moved, never closed) comes back from three ⌃⌥⌘→/← round trips at the width it ends at the first time, and `scripts/smoke.sh displays` passes 3 runs out of 3. Never close T3 Code or Herdr. — Not done yet. This needs an install on the owner's Mac, which deliver does. The Comments have no record of it. Finding 2 names a way it could still fail.

## Findings

1. minor — docs/spec/parking-and-rescue.md:191. This line still says a frame seen "as macOS's answer to koko's restore" changes the shown frame but not the placement. On the window's own display that is no longer true. Fix: limit that clause to the mapped answer (a free placement centred on another display), or link to zones-drag-and-snap.md's Issue 16 paragraph.
2. minor — Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:502 (process, Issue Notes). The Notes asked the builder to look at the real observation stream for T3 Code and VS Code before choosing what "settled" means. The builder skipped this. The design needs no timing on the window's own display, because later frames follow. On the mapped display there is a gap. The first answer to ⌃⌥⌘→ is ignored, as intended. A second resize there is taken as another app's move (Issue 14), so the placement moves onto the MacBook. After that, every answer on the AW2724HF is a mapped answer and is ignored. An Electron app that answers ⌃⌥⌘→ at once and resizes again soon after would then stop coming back at its own width. Fix: none needed before merge. Watch for this in the manual check (criterion 5). If smoke still reports T3 Code off, record the observation stream before changing the rule.
3. nit — Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:459. A restore that failed can leave a window at a park point whose centre is on its new display. That needs another display's corner with no clear neighbour (macOS refused the park's y), a window parked on one display, and a restore of it onto that neighbour while its free placement is centred there. In that case the frame is now taken as the app's answer and becomes its free placement, because the own-display branch runs before the `isAtParkPoint` check at :472. Before this change, the first sighting was never kept. This contradicts the Issue's "koko's own frames (… parking …) never become a placement". It is rare and fixable (the window is mostly visible, and a drop corrects it). It is reasoned from the code, not reproduced. Fix (optional): skip `followMove` for an answer when `isAtParkPoint(window, topLeft:)` holds, with a test, or list it as a known limitation.
4. nit — Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:422. "makes koko no loop" is ungrammatical. Fix: "does not make koko loop".
5. Observation, not a defect. The test "the first frame seen after koko's own restore is koko's, even when it differs, and stays koko's" was replaced. It asserted Issue 14's rule, which the owner's decision in this Issue (Comments, 2026-11-23: "accept the app's size") reverses for the window's own display. Its scenario is still covered, with the opposite expectation. The mapped case keeps its own test (`"a frame macOS answers koko's ⌃⌥⌘→ with does not become the placement…"`, :295), so the replacement is acceptable and weakens no check.

No scope creep: the source changes are in `refresh` and `followMove`, plus doc comments on `TrackedWindow.unansweredRestore` and `handle` that the change made stale.

## Checks run

My test verdict rests on these, each read from its own exit status:
- `swift build --build-tests`: exit 0. `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh` on Tests/KokoCoreTests/OtherAppMovesTests.swift (14 passed), ObservedTests.swift (42 passed), MoveWorkspaceTests.swift (14 passed), RandomSequenceTests.swift (4 passed), BelowTheBarTests.swift, CrossingDisplaysTests.swift, SwitchTests.swift, ShowAllTests.swift, GatherTests.swift, VariantTests.swift, DisplayChangeTests.swift, InvariantTests.swift, MembersOnEveryDisplayTests.swift, SendTests.swift, RelaunchTests.swift, and Tests/KokoPlatformTests/EngineObservingTests.swift, EngineHotkeyTests.swift, EngineRandomSequenceTests.swift: all exit 0.
- Temporary probes added to OtherAppMovesTests and then removed. They all passed:
  - An app that answers every switch back 50 pt wider gets one restore per switch and no effect from its answer, for three rounds, so it causes no loop.
  - An answer seen with the button down is not kept, as in Issue 14.
  - A sighting while the restore is pending, followed by the settled frame, keeps the settled frame.
- Test-first check: main's `WorkspaceState+Observed.swift` with the branch's tests gives 2 tests failing for the expected reason. The file was restored afterwards.
- The full suite was not run; deliver runs it.

Not checked: the real Mac's observation stream, and the manual check after install.

## Resolution

1. Fixed: docs/spec/parking-and-rescue.md:191 now limits the clause to macOS's answer to koko's mapped restore of a free placement centred on another display.
2. No change, as the finding says: left for the manual check after install; if smoke still reports T3 Code off, record the observation stream before changing the rule.
3. Listed as a known limitation under "Not covered" in docs/spec/zones-drag-and-snap.md, as the finding allows. Not fixed in code: the case is not reproduced and building a test for a park point centred on the window's own display was out of proportion for a rare, recoverable case.
4. Fixed: the doc comment now reads "does not make koko loop".
5. Observation, nothing to do.
