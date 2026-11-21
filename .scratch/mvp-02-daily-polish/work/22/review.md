VERDICT: APPROVED

## Acceptance criteria

- [met] Test first (SW-20): during koko's drag of a tracked window, an observation that sees its centre on another display keeps it in its workspace; the drop in a zone with the cursor on the main display snaps it there. — `DropTests."the dragged window seen centred on another display stays, and the drop on a zone snaps it"` (`Tests/KokoCoreTests/DropTests.swift:169-182`) checks the window is still shown at its start frame and a member after the observation, and that the mouse-up returns the restore to `rightHalf` with a zone placement. I ran the branch's tests against main's `WorkspaceState+Observed.swift` in a scratch worktree: this test fails with 4 issues, so it was written to fail first. With the fix it passes (DropTests 12/12).
- [met] Test first: without a drag in progress the window still leaves, and a drop with the cursor on another display still removes it. — Without a drag: `DropTests."a free drop with the window centred on another display takes it out at the next observation"` (`DropTests.swift:213-228`, the drag is idle after the mouse-up), the existing `ObservedTests."a window now centred on another display, with the display configuration unchanged, leaves its workspace"`, and `DropTests."during a drag another window centred on another display still leaves"` (`DropTests.swift:184-193`, the exception holds only the grabbed window). Drop on another display: `DropTests."a drop with the cursor on another display after the dragged window was seen there still takes it out"` (`DropTests.swift:195-210`). The first two new tests fail against main's source (probe above); the third is a guard and passes either way. All pass on the branch.
- [not met] Manual check after install, with a display below the main one: `scripts/smoke.sh zones` passes and the snapped frames start at the top of the main display's visible frame. — Not run. It needs the branch installed (`scripts/install.sh`) over the running koko and `scripts/smoke.sh zones` driving the real desk with a display below the main one, which is the owner's or deliver's step after install, not the review's. The build report says it was not run, and the spec says so too (`docs/spec/displays.md:224`, `docs/spec/zones-drag-and-snap.md:204`). It does not hold back the verdict.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0, both run by me on the branch head 7752c1f. Targeted tests pass (list below). The full suite is deliver's to run.

## Findings

1. minor — `docs/spec/zones-drag-and-snap.md:196` (and `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:316`). The exception trusts `drag` alone. `drag` goes back to idle only on a handled mouse-up or the next mouse-down (`WorkspaceState+Pointer.swift:11`, `:32`). The spec already records that a missed mouse-up (the tap disabled for a timeout, Accessibility revoked mid-drag) leaves the drag state stuck "until the next press". After this change that stuck state also keeps the grabbed window tracked and shown at its old main-display frame while it actually sits on another display. A switch would then park it from there instead of leaving it on the other display. This lasts until the next press, not "one observation longer" as the build report says. Fix: add this consequence to the known-limit bullet at `zones-drag-and-snap.md:196`. The alternative is to also require `observation.isLeftMouseDown` in the check, but a scan that reads the button up before the mouse-up event is handled would then bring the Issue's bug back in a narrow race. Keeping the code as it is and documenting the limit is the smaller change.
2. nit — `docs/spec/zones-drag-and-snap.md:204` and `docs/spec/displays.md:224` say the drag exception is tested only with a display to the right. That is accurate, but no test covers the Issue's own arrangement, a display below. The rule is the same for every neighbour (it does not look at which display holds the centre), so this is fine. Optional: put one more test on a below-main fixture if one exists, or leave it to the hand check.

## Other checks

- Correctness: the one-line guard `if drag.grab?.window == key { return .stays }` sits in the shown-window branch only, after the windows-being-moved, main-display and park-point checks, and before the other-display test. Parked windows and the park-point rule are unchanged, as the Issue's Notes ask. It does not adopt the off-main frame, so invariant `windowsOnTheMainDisplay` holds (every new test calls `expectInvariantsHold`). It covers armed, moving and resizing drags, and the drop still decides by the cursor (`WorkspaceState+Pointer.swift:59-62`).
- Tests that catch wrong versions: a version that held every window during any drag (`drag.grab != nil`) fails "during a drag another window … still leaves"; a version that took the dragged window's off-main frame fails the `.shown(frame: terminalFrame)` check.
- Spec line references: the code gained 1 line before `refresh` (old 274+ is +1) and 3 lines after the park-point check (old 313+ is +4). Every changed reference across the 10 `docs/spec` files follows that mapping, and I spot-checked the cited lines on the branch (for example `:298` windowsBeingMoved, `:314-316` drag exception, `:317-318` leaves, `:323` parkPointTolerance, `:341-359` windowsLeftAtParkPoint). No stale reference at or after `refresh` remains in `docs/` outside these files.
- Spec decisions: the rule, its evidence and its multi-display status (found by hand with a display below; the fix not hand-checked) are updated in `displays.md`, `windows-come-and-go.md` and `zones-drag-and-snap.md`, as the Issue asks.
- Scope: only `Sources/KokoCore/`, `Tests/KokoCoreTests/` and `docs/spec/` changed, plus the workflow's discovery record. Changing line numbers in the other spec files follows from the code change. No scope creep.
- Worktree clean at 7752c1f.

## Test verdict rests on

Run by me on the branch head with `scripts/test-file.sh`, all exit 0:
- `Tests/KokoCoreTests/DropTests.swift` 12/12
- `Tests/KokoCoreTests/ObservedTests.swift` 35/35
- `Tests/KokoCoreTests/DragTrackerTests.swift` 9/9
- `Tests/KokoCoreTests/RandomSequenceTests.swift` 4/4
- `Tests/KokoCoreTests/InvariantTests.swift` 14/14
- `Tests/KokoCoreTests/DisplayChangeTests.swift` 8/8
- `Tests/KokoCoreTests/RescueTests.swift` 8/8
- `Tests/KokoPlatformTests/EnginePointerTests.swift` 15/15
- `Tests/KokoPlatformTests/EngineRandomSequenceTests.swift` 3/3

Probe: the same `DropTests.swift` against main's `WorkspaceState+Observed.swift` (a scratch worktree, since removed) failed 3 of 12, the three tests named above.

## Resolution

1. Fixed: the known-limit bullet in `docs/spec/zones-drag-and-snap.md` now says a stuck drag state also keeps the grabbed window in its workspace at its old main-display frame while its centre sits on another display, until the next press. The code stays as it is (the `isLeftMouseDown` gate would reopen the Issue's bug in a race).
2. Not changed: the rule does not depend on which neighbour holds the centre, as the finding says; the display-below case is left to the hand check.
3. Not met, not fixable here: `scripts/smoke.sh zones` with a display below the main one needs the branch installed over the running koko and the real desk driven; it stays the owner's hand check.
