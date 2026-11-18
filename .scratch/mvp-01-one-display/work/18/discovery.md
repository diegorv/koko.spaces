# Issue 18 discovery

Builds on Issue 08 (work/08: `activate` branch 1) and Issue 10 (work/10: `switchTo`, `assertDesk`, the left-alone filter in the random generator).

## Files
- `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:7-22`: every branch of `activated`, in the spec's order.
- `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:12-20`: `switchTo` splits into `switchDesk(to:)`, which returns the moves and the focus apart, so `observe` can put its re-parks between them (restores, parks, then focus).
- `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:11-106`: windows whose left-alone state ended in this observation are followed: a shown member of a non-active workspace switches the desk there and is focused; a parked member of the active workspace is restored by a re-assert.
- `Sources/KokoPlatform/Engine/EffectDispatcher.swift:93-118`: in an observed batch only parks are re-parks; restores (a comeback's switch) are queued as usual, never capped or skipped.
- Tests: `Tests/KokoCoreTests/ActivatedTests.swift` (replaces "a parked member changes nothing"), `LeftAloneComebackTests.swift` (comebacks), `Support/RandomEvents.swift` (filter removed, more activations), `RandomSequenceTests.swift` (counters), `Tests/KokoPlatformTests/EngineDispatchTests.swift` (no switch loop; a comeback's restore is carried out).

## Plan (test first, one commit per step)
1. Activated branches 2-4 and untracked -> `ActivatedTests`.
2. Comebacks in `observe` -> `LeftAloneComebackTests`.
3. Random generator: drop `keepsLeftAloneWindowsInPlace`, activations of shown, parked and untracked windows in both views, counters for every branch and comeback -> `RandomSequenceTests`.
4. Engine: no loop after a switch's focus; a comeback's restore is not treated as a re-park -> `EngineDispatchTests`.

## Prior art
`SwitchTests` (two workspaces fixture, `LeftAlone` cases), `ActivatedTests`, `EngineDispatchTests` (`launchedEngine`, `observation()`).

## Defaults taken
- "Same app" in branch 2 is the activated pid. A shown member counts only when it is not left alone (a minimized window is not visible). Among several, the first in the focus history, else the lowest window key; it becomes the most recently focused member.
- Branch 4 makes w its workspace's most recently focused member, then switches, so the switch's own focus is the focus on w (one focus per batch). A left-alone w gets no focus; its comeback restores it.
- A parked member of the active workspace (possible only while left alone) changes nothing on activation: the comeback rule restores it once its left-alone state ends. Branches 3 and 4 apply only to windows of another workspace.
- Branch 3 returns only the restore: the app is already active with w as its focused window. The source workspace's `lastFocused` is cleared when it was w.
- Comeback: only out-of-place windows act. A parked member of a non-active workspace whose left-alone state ends is already in place and changes nothing (for example a hidden app unhidden by ⌘Tab: `activated` then decides). With several shown comebacks in other workspaces, the one with the lowest window key wins; the switch parks the others.
- The comeback switch applies in every view, as the Issue says ("as branch 4 would"), so in build mode it ends the build and the name prompt.
- Comebacks are followed even while the left mouse button is down, before new windows join (they join the workspace the user lands on): `isLeftAlone` is refreshed regardless of the button, and a missed comeback would break invariant 4.

## Risks
- A stale `activated` (an observation taken before a switch, sent after it) naming a window the switch just parked takes branch 4 and switches back. Not handled: the Engine sends the post-scan activation with the scan's frontmost window, and koko's own focus makes that window shown.
- A comeback switch while the button is down can park a window being dragged in the old workspace.
- Live ⌘Tab and Dock behaviour is not verified by hand here.

## Found while building
- With the left-alone filter gone, the invariants hold for every seed. Comebacks were still rare (1 to 6 per 1,000 observations, as left-alone windows mostly stay so or are untracked), so the generator now also brings one left-alone window back before some observations, mostly one the core tracks, and aims some activations at parked windows, some of an app shown here.
- Building views are short, so the new guard (`RandomSequenceTests`, activations by view and branch, comebacks) runs 8,000 events per seed; each outcome then occurs at least 4 times. It counts parked activations per view, not each branch per view: a sibling focus while building stays rare.
