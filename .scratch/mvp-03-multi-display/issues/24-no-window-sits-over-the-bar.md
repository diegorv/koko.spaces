# 24: No window sits over the bar

**What to build:** `barTopInset` (54 pt on the owner's Mac, for sketchybar) keeps only koko's own placements below the bar: zones, the overlay, rescue and display-change mapping (`docs/spec/bar-bridge.md`, "The top inset"). A window at a free placement stays wherever its app or the user put it, so it can cover the bar. The owner saw it on 2026-11-22 on both displays: Chrome and Spotify opened at y=33 on the MacBook, right under the menu bar and over sketchybar (33 to 87). The owner's rule: a window never sits over the bar. Every tracked, shown window that is not left alone keeps its top at or below its display's visible frame top plus the inset, whatever put it there.

**Files:** Sources/KokoCore/, Sources/KokoPlatform/, Tests/KokoCoreTests/, Tests/KokoPlatformTests/, docs/spec/

**Blocked by:** none

**Status:** resolved

**Notes:**

- When an observation sees a tracked shown window (not left alone: not minimized, hidden or fullscreen) whose top is above `insetFrame.top` of the display holding its centre, koko moves it down so its top is at that line, keeping its x and width. When the moved window would then run past the bottom of the visible frame, its height shrinks to fit. One `.restore`-style move effect, and the free placement records the new frame, so it is not moved again.
- It covers a window that has just opened, one restored to a free placement (a switch, a relaunch, a display change: their frames are clamped before the restore, so no second move follows), one moved by another app through Accessibility, and a free drop (⇧) of a drag. During koko's drag of a window nothing is clamped; the drop decides, as for crossings (MVP 02 Issue 22).
- Zoned windows already sit below the bar. Parked windows and the park point are not affected (bar-bridge.md: the bottom park point is not moved by the inset).
- With `barTopInset` 0 nothing changes.
- A window the app keeps moving back up (it refuses the move) is moved at most once per observation of a new frame, so koko and the app do not fight in a loop. Say what was seen in the Comments if an app does this.
- koko's own panels (announcement, build panel) are out of scope; bar-bridge.md's "Not covered" keeps them.
- Multiple displays: each display's own inset frame. Hand check on both displays in arrangement A.

- [x] Test first (SW-20): a new window observed at y = visible top (under the menu bar, over the bar band) on the MacBook is moved to y = visible top + inset with its x and width kept; on the AW the same with the AW's frame.
- [x] Test first: a window taller than the space below the bar is moved down and shortened to the visible frame's bottom.
- [x] Test first: a free placement restored by a switch, and one mapped by a display change, land below the bar with one move and no second correction.
- [x] Test first: a zoned window, a parked window, a minimized or fullscreen window, and any window with `barTopInset` 0 are not moved; nothing moves during koko's drag, and a ⇧ free drop over the bar band is moved down after the drop.
- [x] docs/spec/bar-bridge.md and docs/spec/windows-come-and-go.md state the rule and its evidence; "Not covered" loses the free-window case.
- [x] **Done in `.scratch/daily-workflow-gaps/issues/21-the-open-hand-checks-of-mvp-02-and-mvp-03.md` (2026-11-23).** Manual check after install (agent on the owner's Mac, arrangement A; recorded in Comments): with barTopInset 54, Chrome and Spotify opened, and a Terminal window moved by Accessibility to y = visible top, each ends with its top at the bar's bottom, on the MacBook and on the AW; `scripts/smoke.sh` setup, zones, inset and displays still pass.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-22, branch issue/24-no-window-sits-over-the-bar: koko moves a free window that sits over the bar band down to the bar's bottom (and shortens it to the visible frame), on window open, switch restore, display change and after a ⇧ free drop; zoned, parked, minimized, fullscreen windows, inset 0 and koko's own drag are left alone. Review round 1: APPROVED (fixes after it: drag-held window skipped, zones/displays specs state the exception, bar-bridge scope wording, zero-height area guard with test, open hand check noted). Review round 2: APPROVED (one nit: live barTopInset has no test, left to the manual check). Tests: full suite passed at b7baa34, exit=0, 257 tests in 38 suites and 662 tests in 64 suites, no failures. Manual check after install (criterion 6) is still open for the owner.
- 2026-11-23, Mac session (agent on the owner's Mac, main at 288abe5 installed with scripts/install.sh, arrangement A; settings.json and state.json backed up at 16:07; "Click wallpaper to reveal desktop" set to "Only in Stage Manager" by the owner for displays, race and prompts):
  - barTopInset 54; koko's visible top is y 87 on the MacBook and y -996 on the AW2724HF. MacBook: a new Chrome window opened at (200,87); a Terminal moved by Accessibility to y 33 ends at (200,87); Spotify (launched by the check) opens at (0,87). AW2724HF: a Terminal moved to y -1050 ends at (100,-996); Spotify moved to y -1050 ends at (100,-996); a new Chrome window, which opened on the MacBook and was moved onto the AW2724HF by the check, sits at (100,-850), below the bar. Pass.
  - Smoke setup, zones, inset and displays pass (daily-workflow-gaps Issue 20's runs, same install).
