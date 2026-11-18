# 18: ⌘Tab and the Dock follow the window

**What to build:** ⌘Tab, a Dock click or a click on an app takes the user to their work without surprises. If the activated app has a visible window in the current workspace, that window is focused and nothing switches; otherwise koko switches to the workspace that owns the activated window, and restoring a minimized window (or unhiding an app) that belongs to another workspace does the same, so the window does not vanish again. In build mode, activating an app whose windows are all parked elsewhere brings its window into the workspace being built instead of switching away [OQ-2].

**Blocked by:** 11

**Status:** resolved

**Notes:**

- **`activated(pid, focusedWindow)`**, all branches, in the order of the spec's "Core rules" table:
  1. The window is shown: it becomes its workspace's most recently focused member (Issue 08).
  2. The window is parked, and the active workspace has a shown member window of the same app: focus that one.
  3. The window is parked and the view is building: move it into the active workspace at its last shown frame, as a free placement, and restore it. The workspace it came from loses it.
  4. Otherwise: switch to the window's workspace and focus the window.

  An untracked window changes nothing.
- **Left alone, then back** (the `observed` rule): a member of a non-active workspace whose left-alone state ends (restored from the Dock, its app unhidden) switches the desk to its workspace and is focused, as branch 4 would. Without this rule invariant 4 would park the window the user just clicked. A member of the active workspace clears its left-alone state, and when it is parked (a switch left it parked while it was left alone, Issue 10) it is also restored to its placement, or invariant 4 would break.
- **Engine**: activation events already arrive from workspace notifications and focus changes (Issue 08). Focus effects koko itself dispatched produce activations of shown windows, which take branch 1, so no switch loop can start.

**User stories:** 35, 70, 71, 72.
**Glossary:** switch, active workspace, member, most recently focused member, park / parked, last shown frame, build mode, left alone.
**Rules:** SW-12, SW-23, SW-40; ADR-0002.

- [x] A reducer test: activating an app whose reported window is parked, while the active workspace has a shown member window of that app, focuses the shown one and returns no restore or park.
- [x] A reducer test: activating a parked window when the app has no shown window here returns the same effects as switching to its workspace, followed by focus on that window.
- [x] A reducer test: in the building view, activating a parked window of another workspace makes it a member of the active workspace with a free placement at its last shown frame, restores it, and removes it from the other workspace.
- [x] Reducer tests: a minimized member of a non-active workspace observed restored switches the desk to its workspace (the same effects as switching there, then focus on it) and is not parked; a minimized member of the active workspace observed restored clears its left-alone state and, when it is shown, returns no effect; a parked member of the active workspace whose app is unhidden is restored to its placement, so invariant 4 holds.
- [x] The random-sequence generator no longer filters out switches that leave a left-alone window out of place (`keepsLeftAloneWindowsInPlace` in `Tests/KokoCoreTests/Support/RandomEvents.swift`, Issue 10).
- [x] Reducer tests: activating an untracked window changes nothing; activating a shown member only updates the most recently focused member.
- [x] An Engine test: after a switch, the activation caused by koko's own focus effect produces no further switch.
- [x] The random-sequence generator includes activations of shown, parked and untracked windows in both views, and left-alone windows coming back, and the invariants hold.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-18, branch `issue/18-cmd-tab-and-dock-follow-the-window`: activating a parked window (⌘Tab, Dock) focuses a shown window of the app here or switches to its workspace (or brings it in, in the building view); left-alone windows coming back switch or restore. Fixes from review round 1: re-park rules apply only to windows parked before the observation (new EngineDispatchTests test), exhaustive `switch event` in RandomSequenceTests, discovery.md updated. Known limitation: a stale post-scan activation (⌘Tab plus a workspace switch within one scan) is not dropped. Exception to Story 55 per review round 1, finding 4. Tests: `swift build --build-tests` and `scripts/lint.sh` exit 0; full suite `swift test` at c8feaa2 exit 0 (122 tests in 25 suites, 247 tests in 31 suites, no failures). Reviews: round 1 APPROVED (findings fixed), round 2 APPROVED (no findings).
