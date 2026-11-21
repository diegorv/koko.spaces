VERDICT: APPROVED

Re-review, round 2, of the fixes after `6f8c711` (first commit of review.md): `3ee5017`, `72ed595`, `5911c8e`.

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | blocker | resolved | `rescue(_:whileRunning:)` (`WorkspaceState+Relaunch.swift:93-108`) uses `liesOnNoDisplay` while running and keeps the centre test at launch (`relaunch` calls `rescue(observation)` with the default `false`). `liesOnNoDisplay` (`:129-134`) accepts an overlap at most `parkPointTolerance` (2 pt) thick with each display. Checked against `ParkingGeometry.parkPoint`: every corner leaves a 1 pt wide sliver (0 pt for Zoom), so park-point strays still pass, and the three existing stray rows pass. New row `a window pushed past the side display's outer edge, ...` fails on a `git archive 6f8c711` copy (2 issues) and passes on HEAD. |
| 2 | major | resolved | `handle(.observed)` (`WorkspaceState+Handle.swift:26-29`) reads `hasSameDisplays(as:) && !isDeskReassertPending` before `observe` and skips the rescue otherwise. `hasSameDisplays` is the same expression as `decide`'s former `isSameConfiguration`, moved verbatim (`WorkspaceState+Observed.swift:161-170`). New row `a side window left at its coordinates by an unplug ...` fails on the old copy (3 issues: rescued on the unplug) and passes on HEAD, with the settled observation giving one `.restore` to main's centre. The multi-display status is stated in discovery.md ("core tests only; not hand-checked"). |
| 3 | minor | resolved | `decide` collects `strays` (untracked, managed, `liesOnNoDisplay`) and pairs an app's single gone **parked** window with its single stray when the app has no main-centred joiner (`WorkspaceState+Observed.swift:136-151`). The joiner path is unchanged. `relaunch` forgets non-live records before `observe`, so the new pairing cannot catch a launch-time stray. New row `a parked member whose native tab swaps at its park point ...` fails on the old copy (5 issues) and passes on HEAD. The discovery.md risk line is updated. |
| 4 | nit | resolved | `rescue`'s doc (`WorkspaceState+Relaunch.swift:82-92`) and the guard's doc (`RandomSequenceTests.swift:30-42`) are rewrapped to the surrounding width. |

No test was weakened or deleted: the RescueTests diff only adds rows, and the RandomSequenceTests diff only rewraps a comment. No scope creep: the fixes touch only the rescue, `decide`'s tab-swap pairing and their docs and tests.

## Acceptance criteria re-checked

- [met] Test first (SW-20): an observation with a new eligible window off every display yields a rescue move and the window joins the active workspace with a free placement; a new window on a non-main display is still ignored; a parked member is untouched. — The original RescueTests rows are unchanged and pass. The three new rows cover a window partly on the side display, an unplug and a parked tab swap. All three are red on a `6f8c711` tree and green on HEAD. `scripts/test-file.sh Tests/KokoCoreTests/RescueTests.swift`: 7 tests, exit 0.
- [met] The random-sequence invariants hold with windows appearing off-screen. — `scripts/test-file.sh` passes for RandomSequenceTests (4 tests, exit 0; the `rescues > 0` guard still holds for all three seeds) and for EngineRandomSequenceTests (exit 0).
- [met] The typecheck check and the full suite pass. — I ran both typecheck steps: `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0. The targeted test files listed below all pass. The full suite is deliver's to run.

## Findings

1. **nit** `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:26`: no test pins the `!isDeskReassertPending` half of `isSettled`. If it were dropped, the observation where the button comes up after a display change made while it was down would rescue strays in the same pass as the desk re-assert, and every test would still pass. Fix (optional): add a row with a display change while the button is down, then a mouse-up observation with an untracked stray, expecting no rescue effect on that observation.

## Checks I ran

- Typecheck: `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- `scripts/test-file.sh`, each exit status read directly, all 0: RescueTests, RandomSequenceTests, ObservedTests, RelaunchTests, FirstLaunchTests, InvariantTests, DisplayChangeTests, DropTests, LeftAloneComebackTests, ShowAllTests, BuildModeTests, SwitchTests, EngineObservingTests, EngineRandomSequenceTests, EngineTests.
- Red check: HEAD's RescueTests.swift on a `git archive 6f8c711` copy, `swift test --filter RescueTests`, exit 1, with the three new rows failing and the original rows passing.
- Accepted consequence (not a finding): while koko runs, a new window with a visible part on main but its centre off main is now neither rescued nor joined. This matches the Issue Notes ("lie on no display at all").
- Not verified: anything on a real Mac with several displays.

## Resolution

1. nit (`WorkspaceState+Handle.swift:26`): fixed. RescueTests row `a stray waits past the desk re-assert of a display change made while the button was down`: an unplug observed with the button down, then a mouse-up observation with an untracked stray at the park point gives no rescue of it (the desk re-assert runs), and the next settled observation rescues it. Red with `!isDeskReassertPending` removed (3 issues), green with it.
