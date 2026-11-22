VERDICT: APPROVED

Re-review, round 2, of the fix commit b7baa34 (the commits after review.md was first committed, a2c0cc4..HEAD) on branch issue/24-no-window-sits-over-the-bar.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `WorkspaceState+Observed.swift:271` guard now has `drag.grab?.window != key`; the doc comment above says why. `BelowTheBarTests` drag test is `@Test(arguments: [true, false])` over `isLeftMouseDown`, both rows pass. Probe: with the guard removed (temporary edit, reverted, worktree clean), the `isLeftMouseDown → false` row fails at `BelowTheBarTests.swift:263` (`state.handle(.observed(held)) == []`), so the test does catch the bug. The drop part of the test still asserts one restore to y=87 after the drop. |
| 2 | minor | resolved | `zones-drag-and-snap.md:35` (⇧ drop) and `:107` (free cross-display drop) and `displays.md:61` (crossing) each now state the below-the-bar exception with a link to `bar-bridge.md#no-window-sits-over-the-bar`. |
| 3 | minor | resolved | `bar-bridge.md:192` now reads "For those, the inset on another display only matters after a display change", scoped to zones, overlay, build mode templates, rescue and park point; no longer contradicts the next sentence. |
| 4 | nit | resolved | `Frame.swift:42` guard is `y < area.y, area.height > 0`; doc comment updated. New test `FrameTests.a frame above a zero-height area is not moved` passes; without the guard the frame at y=0 would be moved to a zero-height frame, so it is a real check. `bar-bridge.md:148` states the case; evidence line numbers there (`:267-288`, `Frame.swift:41-43`) match the current files. |
| 5 | nit | resolved | `bar-bridge.md:148` now says "the hand check after installing this build is still open (MVP 03 Issue 24)". |
| 6 | nit | rejection stands | `LiveDisplayProvider.swift:31` still has no test; it reads AppKit, and the spec (`bar-bridge.md:192`, "The live display provider has no test") says so. Covered only by the manual check (criterion 6), which must confirm a window actually moves. |

## Acceptance criteria re-checked

- [met] Test first: a zoned window, a parked window, a minimized or fullscreen window, and any window with `barTopInset` 0 are not moved; nothing moves during koko's drag, and a ⇧ free drop over the bar band is moved down after the drop. — The drag test now covers the button-down and button-up observations while koko's drag holds the window (both pass; the button-up row fails without the fix, probed). The other rows (`a window left alone, or any window with no inset, is not moved`, `a zoned window at its zone and a parked window are not moved`) are unchanged and pass.
- [met] Test first: a window taller than the space below the bar is moved down and shortened to the visible frame's bottom. — Unchanged by the fix for positive heights (`min(height, area.height)`); `FrameTests` table and `BelowTheBarTests` tall-window test pass. The only behavior change is the zero-height area, now left alone and tested.
- [met] docs/spec/bar-bridge.md and docs/spec/windows-come-and-go.md state the rule and its evidence; "Not covered" loses the free-window case. — bar-bridge.md's rule section is extended (zero-height case, hand check still open), evidence line numbers updated and correct; the multi-display bullet no longer contradicts it. displays.md and zones-drag-and-snap.md now agree with it.
- [not met] Manual check after install (agent on the owner's Mac, arrangement A; recorded in Comments): with barTopInset 54, Chrome and Spotify opened, and a Terminal window moved by Accessibility to y = visible top, each ends with its top at the bar's bottom, on the MacBook and on the AW; `scripts/smoke.sh` setup, zones, inset and displays still pass. — Still not run; the Issue's Comments section is empty. Needs an install on the owner's Mac, after deliver. Does not hold back the verdict.
- [met] The typecheck check and the full suite pass. — I ran `swift build --build-tests` (exit 0) and `scripts/lint.sh` (exit 0). Targeted test files below all exit 0. The full suite is deliver's to run.

## Findings

No new findings. Open from round 1, carried as is:

1. nit — `Sources/KokoPlatform/Displays/LiveDisplayProvider.swift:31` — `barTopInset` from the live provider has no test (rejection stands). Fix: none in code; the manual check after install must confirm a window over the bar band really moves.

## Checks I ran

- Typecheck: `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- `scripts/test-file.sh` on each, exit 0: `Tests/KokoCoreTests/BelowTheBarTests.swift` (9 tests, drag test with 2 cases), `FrameTests.swift` (3 tests), `ObservedTests.swift`, `DropTests.swift`, `CrossingDisplaysTests.swift`.
- Probe: removed `drag.grab?.window != key` from `keepBelowBar`, ran BelowTheBarTests: exit 1, only the button-up drag row failed. Restored with `git checkout`; `git status` clean.
- Scope: the fix commit touches only `Sources/KokoCore/`, `Tests/KokoCoreTests/`, `docs/spec/` and the workflow's review record, all in the Issue's Files list. No test weakened or deleted: the drag test gained a row, FrameTests gained a test.
- Not checked: the full suite (deliver's) and the manual check on the owner's Mac (criterion 6).
