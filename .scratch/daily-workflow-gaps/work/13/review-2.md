VERDICT: APPROVED

Re-review, round 2, of the fixes after dd4f2c5 (f834e1e, 91b79ed, 8dc7bd6) on branch issue/13-a-wide-free-window-keeps-its-width-through-a-round-trip.

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | blocker | resolved | `WorkspaceState.handle` (Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:21-26) snapshots `barMovedFrom` before the event and clears it for every window the event restores, unless the value changed during the event (that is koko's own move below the bar). `keepBelowBar` only writes `barMovedFrom` when it moves a window from a frame other than the stored one, so a changed value always means a bar move in this event. `??` binds tighter than `==`, so the comparison is `Frame? == Frame?` as intended. The MoveWorkspaceTests clamp test now runs three round trips and expects one below-bar restore per clamp and the window back at its frame each time. I restored dd4f2c5's `WorkspaceState+Handle.swift` and ran MoveWorkspaceTests: exit 1, two issues at MoveWorkspaceTests.swift:237 (trips 2 and 3), then restored the file (worktree clean). On HEAD it passes 14/14. The app-puts-it-back guard test (`BelowTheBarTests."a window its app moves back over the bar is not moved again, so koko and the app do not fight"`) is unchanged and passes, so the guard still holds between koko's restores. |
| 2 | minor | resolved (wording); recording stays with the manual check | displays.md:149 now says "the case koko handles" and "What macOS reports on the MacBook after ⌃⌥⌘→ is not recorded yet; the hand check of Issue 13 records it". bar-bridge.md says "reported over the bar". The real-Mac recording needs the installed build, so it belongs to the manual-check criterion, which stays not met until deliver/after install. |
| 3 | nit | resolved | bar-bridge.md and the `keepBelowBar` comment now say "not centred on this display", matching the code at WorkspaceState+Observed.swift:333. Keeping the code is reasonable: no Issue asks for the behaviour change. |
| 4 | nit | resolved | displays.md:149 now limits the sentence to the restoring display: "an observation of the window, the move below the bar included, does not change a free placement centred on another display; a drag there (a move or a resize) records a free placement there". |

## Acceptance criteria

- [met] Test first: a core test with a free window wider than the target display can hold, where the platform reports a clamped frame after the move, comes back at its original frame after ⌃⌥⌘→ and ⌃⌥⌘←. It fails before the change. — `MoveWorkspaceTests."in fixture B with the bar, a free window wider than the MacBook holds, reported clamped there, comes back at its frame after ⌃⌥⌘→ and ⌃⌥⌘←, three times"` (Tests/KokoCoreTests/MoveWorkspaceTests.swift:219). It passes on HEAD (14/14). It fails against dd4f2c5's `handle` (trips 2 and 3, :237), and round 1 showed it fails against main's `keepBelowBar`.
- [met] A free window the user resizes on the other display keeps the new size when it comes back, scaled as today. — `MoveWorkspaceTests."a free window the user resizes on the MacBook after ⌃⌥⌘→ comes back at that size mapped onto the AW"` passes on HEAD. The `handle` change only clears `barMovedFrom` and does not touch placements.
- [met] `docs/spec/displays.md` says what a round trip keeps for a window the smaller display cannot hold. — displays.md:61 and :149 ("keeps its frame through each round trip", worded as the case koko handles, with the unrecorded macOS behaviour stated). bar-bridge.md carries the guard's end ("after koko restores it again … which ends that guard").
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with no warnings, `scripts/lint.sh` exit 0, and the targeted test files pass (see Checks run). The full suite is deliver's to run.
- [not met] Manual check after install (agent on the owner's Mac, recorded in Comments): a free window about 1700 pt wide on the AW2724HF comes back within 2 pt of its frame after ⌃⌥⌘→ and ⌃⌥⌘←, three times each in arrangements A and B, and `scripts/smoke.sh displays` passes in A and B. Never close T3 Code or Herdr. — This can only happen after install and is not done. With finding 1 fixed, the core now predicts the window comes back at its frame on every trip. Record the MacBook frame and the state.json placement after ⌃⌥⌘→ here too (previous finding 2).

## Findings

1. **nit**, Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:316. The edited doc comment was not re-wrapped: the line "put it back, and moving it again would fight the app. Returns one restore per moved window, in" is 102 characters, while the rest of the block wraps near 78. Lint passes. Fix: re-wrap the last two lines of the comment.
2. **nit**, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:21-26 (no change asked). As the fix report notes, a window whose app keeps putting itself back over the bar now gets one more move below the bar after each restore koko sends it. This is bounded (one move per koko restore, with no loop), and the spec states it. No test pins that count. Optional: add a BelowTheBarTests case where a switch away and back is followed by the app's put-back, and expect exactly one move.

## Checks run (in the worktree, each read from its own exit status)

- `swift build --build-tests`: exit 0, no warnings. `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh`, all exit 0: MoveWorkspaceTests (14), BelowTheBarTests (10), ObservedTests (42), CrossingDisplaysTests (22), MembersOnEveryDisplayTests (24), FocusedDisplaySwitchTests (11), DisplayChangeKeepsWorkspacesTests (21), RandomSequenceTests (4), DropTests (14), RuntimeStateCodecTests (32).
- MoveWorkspaceTests against dd4f2c5's `WorkspaceState+Handle.swift`: exit 1, the three-trip test fails at :237 on trips 2 and 3. Restored with `git checkout HEAD --`; worktree clean.
- No test was weakened or deleted: the clamp test was extended (trip 1 still asserts the same effects), and BelowTheBarTests is unchanged.
- Scope: the fixes touch `handle`, the comments on `barMovedFrom` and `keepBelowBar`, MoveWorkspaceTests, displays.md, bar-bridge.md and the workflow record. No scope creep.
- Full suite not run: deliver's step. `handle` is the core's single entry point, so the full suite in deliver is the broad check of this change.

## Resolution

1. Fixed: the `keepBelowBar` doc comment's last lines are re-wrapped near 78 characters (WorkspaceState+Observed.swift).
2. Fixed: `BelowTheBarTests."a window its app puts back over the bar after koko restores it is moved once more, then left there"` pins the count: after the app's refusal, a switch away and back, then the app's put-back gets exactly one restore below the bar, and a second put-back gets none. It fails against dd4f2c5's `WorkspaceState+Handle.swift` (no restore on the put-back) and passes on the fix.
