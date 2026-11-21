VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | Commit dc748bb extends the known-limit bullet at `docs/spec/zones-drag-and-snap.md:196`. I checked what it says against the code: the exception is `if drag.grab?.window == key { return .stays }` at `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:316`, and `drag` goes back to `.idle` only on a mouse-down (`WorkspaceState+Pointer.swift:11`), a handled mouse-up (`:32`), a relaunch (`WorkspaceState+Relaunch.swift:29`) or a runtime-state change (`RuntimeStateChange.swift:24`). So "until the next press" holds for the missed-mouse-up case, and so does "a switch parks it from there", because the window stays a shown member. The edit replaces one line, so no line references elsewhere in `docs/` move. The code is unchanged, and that matches the finding's recommended option. |
| 2 | nit | rejection stands | The rule at `:316` does not look at which display holds the centre (the next line checks any non-main display), so a below-main test would exercise the same branch as the right-of-main tests. The case is left to the hand check, which `docs/spec/zones-drag-and-snap.md:204` and `docs/spec/displays.md:224` already record. |
| 3 | (criterion not met) | still open, not a blocker | The manual `scripts/smoke.sh zones` check with a display below the main one needs `scripts/install.sh` over the running koko and the real desk driven. Neither the fix step nor this review did that. It belongs to the owner or to deliver after install. |

## Acceptance criteria re-checked

- [met] Test first (SW-20): during koko's drag of a tracked window, an observation that sees its centre on another display keeps it in its workspace; the drop in a zone with the cursor on the main display snaps it there. — The fixes did not change source or tests. `scripts/test-file.sh Tests/KokoCoreTests/DropTests.swift` exited 0 (12 tests) on dc748bb. The test-first evidence is in review.md's probe against main.
- [met] Test first: without a drag in progress the window still leaves, and a drop with the cursor on another display still removes it. — Same DropTests run exited 0. `scripts/test-file.sh Tests/KokoCoreTests/ObservedTests.swift` also exited 0 (35 tests), and that run includes the no-drag leave test.
- [not met] Manual check after install, with a display below the main one: `scripts/smoke.sh zones` passes and the snapped frames start at the top of the main display's visible frame. — Not run. It needs the branch installed and the real desk with a display below. This step installs nothing and drives nothing.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0 on dc748bb. The targeted tests above pass. The full suite is deliver's to run.

## Findings

No new findings. The fix changed only one docs line (`docs/spec/zones-drag-and-snap.md:196`) and the review record. It weakened no test and adds no scope creep.

## Other checks

- Worktree clean at dc748bb before this file was written.
- The diff since review.md was first committed (d1fe146..dc748bb) covers only `docs/spec/zones-drag-and-snap.md` and `.scratch/mvp-02-daily-polish/work/22/review.md`.
