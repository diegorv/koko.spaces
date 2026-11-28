VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `.scratch/daily-workflow-gaps/issues/07-a-drop-after-a-display-change-mid-drag-breaks-seats-in-the-layout.md` exists (needs-triage) with the seed-1 / step-4285 failure, the trace, and a first criterion for a fixed-sequence core test independent of `RandomEvents` weights, plus a criterion that seeds pass at 0.005. The Comments line about why 0.012 was picked is not in Issue 02 yet; it is carried by finding 2 below (deliver's comment). |
| 2 | minor | still open (deliver's) | Issue 02's `## Comments` holds only the three owner-survey entries: no line for `kVK_LeftArrow` 0x7B to `kVK_UpArrow` 0x7E, the 0.012 weight, or the manual check. The fix report says these go into deliver's step-3 comment, which matches the round-1 fix ("deliver adds"). Not a code defect and not blocking. |
| 3 | nit | resolved | `Tests/KokoPlatformTests/EngineHotkeyTests.swift:221-226`: the `willCall` hook is now set after `await engine.launching?.value`, so the first `.restore` it records is the move's. The assertion `#expect(shownAtFirstRestore == swapped)` is unchanged and fails on `nil`, so the test cannot pass if no restore follows the press. File passes (21/21). |
| 4 | nit | still open (deliver's) | `scripts/smoke.sh displays` has not been run in A or B; it needs the owner's Mac and, for B, the monitors moved. Only deliver can settle it. |

## Acceptance criteria re-checked

- [met] Test first: `EngineHotkeyTests`, on arrangement A with `FakeWindowSystem` and `FakeHotkeyRegistry`: after an activation of a window on the MacBook, pressing ⌃⌥⌘→ writes state.json with the swapped `desk.shown` before the restores are dispatched, the fake window system ends with each window on the other display and the moved one focused, and the bar snapshot names each display's new workspace. — Only the hook placement changed in round 2; the press, the `shownAtFirstRestore == swapped` check (state.json written before the first restore of the move), the frame checks on each display, `.focus(terminal11)` last and the bar snapshot check are all still there. `scripts/test-file.sh Tests/KokoPlatformTests/EngineHotkeyTests.swift` exit 0, 21 tests passed.
- [not met] Manual check after install (by the agent on the owner's Mac: the MacBook Air main and the AW2724HF above it, arrangement A, the owner's real apps; recorded in Comments): with Spotify's workspace on the MacBook and Chrome's on the AW, a click in Spotify and ⌃⌥⌘→ shows Spotify's workspace on the AW, with Spotify filling the AW's zone, and Chrome's on the MacBook. Spotify keeps the keyboard. The menu bar label and sketchybar show the swap. ⌃⌥⌘← brings both back to the frames they had. Workspace 1 (Herdr on one side, VS Code and GitHub Desktop stacked) moved to the AW lands in the AW's zones below the bar and comes back to the MacBook's. `scripts/smoke.sh displays` passes in arrangements A and B, and the existing smoke suite still passes. — Still not done: Issue 02's Comments carry no record of the hand check, and neither `scripts/smoke.sh displays` (A and B) nor the existing smoke suite has been run. This is deliver's check on the owner's Mac, so it does not hold back APPROVED.

## Findings

1. **minor**, `.scratch/daily-workflow-gaps/work/02/review.md:71-74` (Resolution): items 1, 2 and 4 say "This Issue's Comments say why 0.012 was picked", "the deliver comment in the Issue records ..." and "the Issue's Comments say so", but Issue 02's `## Comments` holds none of this (the fix report itself says delivery stopped before step 3). Fix: deliver writes those Comments lines (the 0x7B to 0x7E change, the 0.012 weight and that 0.005 exposes Issue 07, the manual check's result) so the Resolution text becomes true; nothing to change in code.
2. **nit**, `scripts/smoke/displays.py`: round-1 finding 4 is carried over unchanged; deliver's `scripts/smoke.sh displays` run in A and B settles it.

No regression or scope creep: `git diff 574c602..HEAD` touches only `Tests/KokoPlatformTests/EngineHotkeyTests.swift` (hook moved, five lines, no assertion removed or weakened), the new Issue 07 file and `work/02/review.md`.

## Checks run (by this review)

- Typecheck: `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- `scripts/test-file.sh Tests/KokoPlatformTests/EngineHotkeyTests.swift` exit 0 (21 tests passed). No source file changed in round 2, so no other test file applies.
- Not run: the full suite and the smoke suite; both are deliver's.
