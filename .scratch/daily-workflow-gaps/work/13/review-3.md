VERDICT: APPROVED

Re-review, round 3, of the fixes after bcbc830 (001d939) on branch issue/13-a-wide-free-window-keeps-its-width-through-a-round-trip.

## Previous findings (review-2.md)

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | nit | resolved | The `keepBelowBar` doc comment (Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:316-317) now wraps "put it back, and moving it again would fight the app. Returns one" / "restore per moved window, in window-key order.", both under 80 columns like the rest of the block. Comment-only change; text unchanged. |
| 2 | nit | resolved | `BelowTheBarTests."a window its app puts back over the bar after koko restores it is moved once more, then left there"` (Tests/KokoCoreTests/BelowTheBarTests.swift:90) asserts the restore after the switch back, exactly one below-bar restore on the app's next put-back, none on the second, and the window left at the put-back frame. Passes on HEAD. With dd4f2c5's `WorkspaceState+Handle.swift` checked out it fails at BelowTheBarTests.swift:113 (`putBack == [.restore(...)]`), exit 1; file restored afterwards, worktree clean. So the test pins the behaviour the round-2 fix introduced. |

## Acceptance criteria

- [met] Test first: a core test with a free window wider than the target display can hold, where the platform reports a clamped frame after the move, comes back at its original frame after ⌃⌥⌘→ and ⌃⌥⌘←. It fails before the change. — Not touched by 001d939. MoveWorkspaceTests (with the three-trip clamp test) passes on HEAD, exit 0; its fail-before evidence is in review.md and review-2.md.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0; targeted files BelowTheBarTests (11 tests), ObservedTests and MoveWorkspaceTests each exit 0. The full suite is deliver's to run.
- [not met] Manual check after install (agent on the owner's Mac, recorded in Comments): a free window about 1700 pt wide on the AW2724HF comes back within 2 pt of its frame after ⌃⌥⌘→ and ⌃⌥⌘←, three times each in arrangements A and B, and `scripts/smoke.sh displays` passes in A and B. Never close T3 Code or Herdr. — Needs the installed build; not done. Still deliver's/after-install step, with the MacBook frame and state.json placement after ⌃⌥⌘→ to be recorded (review-2 finding 2).

## Findings

None open or new.

## Checks run (in the worktree, each read from its own exit status)

- `swift build --build-tests`: exit 0. `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh` on BelowTheBarTests, ObservedTests, MoveWorkspaceTests: exit 0 each.
- BelowTheBarTests against dd4f2c5's `WorkspaceState+Handle.swift`: exit 1, the new test fails at :113. Restored with `git checkout HEAD --`.
- No test weakened or deleted: 001d939 only adds a test and re-wraps a comment. No scope creep: the diff touches the comment, the test file and review-2.md's Resolution.
- Full suite not run: deliver's step.
