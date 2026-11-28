# 41: A context-menu driver so presets02.c5 and c6 rename and overwrite a template

**What to build:** Kind: missing driver. `presets02.c5` (rename "Code split" to "Two pane") and `presets02.c6` (overwrite "Two pane" with the new zones) are always CHECK: a template's context menu is not drivable. P04 `contextMenu` answered false (AXShowMenu did not answer on the build panel), the desktop driver has no AXShowMenu press, kh has no control-click, and koko has no template-rename CLI. No lane renames or overwrites a template, so "Two pane" is never made and the later leaves of Issue 13 (use Two pane, back to Ai) cannot hold.

Change:
1. A way to open a template row's context menu and choose an item: a kh control-click on the row, or an AXShowMenu press in the desktop driver, whichever a probe shows answers.
2. Wire it into `presets-02` steps 6 and 7, so c5 and c6 judge the rename prompt, the new name and place, the overwrite alert and the new zones instead of CHECK.

Until this Issue is done, c5 and c6 are checks only a person can run. Steps for the owner (the e2e Release gate and Issue 19's `docs/manual-checks.md` should list them):
- Open the build panel on the MacBook (⌃⌥⌘M), open the context menu on "Code split", choose "Rename…", type "Two pane", Rename. Expected: the prompt offers "Code split"; "Two pane" sits where "Code split" was, still 0.47 | 0.53 with zone 2 vertical.
- Drag the divider of a workspace using "Two pane" to the 2/3 magnet, open the context menu on "Two pane", choose "Overwrite with These Zones…", Overwrite. Expected: the alert reads "Overwrite “Two pane” with these zones?"; "Two pane" takes 2/3 | 1/3 with zone 2 vertical at the same place, the count unchanged, no window moved.

**Files:** e2e/src/drivers/kh.ts, e2e/src/drivers/desktop.ts, e2e/native/kh, e2e/src/probe/probes/p04-build-panel-ax-tree.ts, e2e/scenarios/presets/presets-02-my-own-templates.scenario.ts

**Blocked by:** none

**Status:** wontfix

## Comments

- 2026-11-26, opened from Issue 13's review (finding 6): c5 and c6 can never pass today, a gap and not a hidden failure.
- 2026-11-28: closed as wontfix by the owner, and it moved to `.scratch/outdated/` so real-e2e could be archived.
