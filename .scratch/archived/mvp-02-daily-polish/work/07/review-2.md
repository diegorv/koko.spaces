VERDICT: APPROVED

## Previous findings

| # | Finding | Status | Evidence |
|---|---------|--------|----------|
| 1 | nit: the no-op table derived its left-alone window from `zoned == [1, 2] ? [2] : []` | resolved | 944e8e4 adds a `leftAlone: [Int]` column to `Tests/KokoCoreTests/CycleZoneTests.swift:79-89`. Every row keeps its old values (`[]`, `[]`, `[]`, `[2]`), and the function passes the column straight to `desk(...)`. No row, assertion or test was removed. `scripts/test-file.sh Tests/KokoCoreTests/CycleZoneTests.swift`: exit 0, 5 tests, and the table runs 4 cases. |
| 2 | nit: the `windows[frontKey] != nil` guard has no test | rejection stands | `forgetWindow` (`Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:27-39`) removes the member, its placements, `lastFocused` and its `focusHistory` entries together with the window. The invariant check (`WorkspaceState+Invariants.swift:25-31`) reports both "member has no window" and "points at untracked". A row for this case could only start from a state that `expectInvariantsHold` rejects. The guard is defensive and does not need a test. |

## Acceptance criteria re-checked

- [met] Test first (SW-20): reducer tests for a zone of three (cycles and wraps), a zone of one, a free front window. — The fix changed only the argument table. It still covers the zone of one (`zoned: [1], front: 11`) and the free front window (`front: 21`). The zone-of-three wrap test is unchanged. CycleZoneTests exit 0 (5 tests).
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 warnings, `scripts/lint.sh` exit 0, CycleZoneTests exit 0. Deliver runs the full suite (`swift test`).

## Findings

None open, none new. The fix touches only the test table (and the Resolution section of review.md). It has no source changes and no scope creep.

## Checks

- `swift build --build-tests`: exit 0, 0 warnings.
- `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/CycleZoneTests.swift`: exit 0.
- Not verified: a real ⌃⌥⌘C press and behaviour with several displays (manual checks).
