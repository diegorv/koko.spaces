# Issue 01 discovery: Closing a window keeps the desk where it is

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState.swift`: new transient field `closedFocus: ClosedFocus?` (window key, pid, display) next to `focusedWindow` (:48); `ClosedFocus` a small `package` struct; add it to the transient list of the `Codable` doc comment (:209-214). Not in `CodingKeys`, so never encoded.
- `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift`: in `apply` (:344-347), before `leavePlace` drops the gone windows, record `closedFocus` when `focusedWindow` is in `decision.gone` (tab swaps are already out of `gone`).
- `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift`: after the minimize handoff (:51-55), a second handoff check: `closedFocus` set, its key still `focusedWindow`, same pid -> `focusEffect(on: closed.display)`. Ahead of the sibling (:56), build (:63) and switch (:66) branches. Doc comment gains the case in branch 1a.
- `Sources/KokoCore/RuntimeState/RuntimeStateChange.swift`: `persistedPart` (:26-41) resets `closedFocus`; doc comment (:12-18) names it.
- `Tests/KokoCoreTests/ActivatedTests.swift`: four new tests (criteria 1-4).
- `Tests/KokoCoreTests/RuntimeStateCodecTests.swift`: one test beside `a change to the focused window alone is no runtime state change` (:177), shaped like the restore bursts test (:185).
- `docs/spec/switching-and-show-all.md`: section at :153 covers a closed focused window too; heading unchanged.

## Plan

1. Tests first: the four ActivatedTests and the codec test; run them, see them fail (codec test needs the field to compile, so it fails on `persistedPart` only).
2. Add the field, record it in `apply`, add the handoff branch, reset it in `persistedPart`, doc comments.
3. Spec text and evidence.

The record ends implicitly: the check needs `focusedWindow == closedFocus.window`, and every focus change (another window, an untracked one, koko's own activation, a relaunch) rewrites `focusedWindow`. No explicit clearing, so no other file changes.

## Prior-art tests

- `ActivatedTests` "the app's focus handed to a parked window after a minimize goes to the most recent window shown here" (:144) for the Mail 32 setup, and "... activates koko when no window is shown here" (:176).
- `RuntimeStateCodecTests` restore bursts test (:185) for the JSON / decode / change-both-ways shape.

## Risks

- A stale `closedFocus` stays in the state after it stops applying; it is part of `==`. Existing tests that compare whole states after a focused window closes could differ. Run ObservedTests, FocusedDisplaySwitchTests, MembersOnEveryDisplayTests, EngineDispatchTests, RandomSequenceTests to check.
- In the replay test the first activation (window 12 still listed) takes the sibling branch and focuses the dead window 12; that is today's behavior and switches nothing, as the Issue says.

## Defaults taken

- Field name `closedFocus`, type `ClosedFocus` (key, pid, display).
- The handoff accepts any parked window of that pid, as the minimize branch does (no check that its owner is hidden).
- Relaunch does not reset it (Relaunch.swift is not in Files): it clears `focusedWindow`, which makes the record inert.
