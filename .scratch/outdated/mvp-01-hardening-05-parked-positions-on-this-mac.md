# 05: Parked positions on this Mac

**What to build:** nothing. The human installs the build that holds Issues 01-03 with the install script. On real windows and displays, they check what the fakes cannot:
- where macOS reports a parked window;
- whether Issue 01's tolerance holds;
- whether Issue 03 stays quiet in normal use.

Each result goes under Comments (pass or fail, with a short note). This Issue is the human's: an agent launched on it changes nothing, reports that it is `ready-for-human` and ends blocked. Only the human ticks its boxes and sets its status.

**Blocked by:** 01, 02, 03

**Status:** wontfix

**Notes:**

- Issue 01's test passes on fakes. It could pass while the real problem stays, if macOS reports parked windows away from the requested point.
- The Debug submenu shows no window positions (Sources/KokoCore/Debug/DebugWindowList.swift:4-25). Read the Accessibility position with a tool outside koko, such as Accessibility Inspector or System Events. Which tool works was not checked when this Issue was written.
- If a check fails, record it under Comments and stop. The owner decides the follow-up. Two were named when this Issue was written, and neither is chosen: record each window's park position when it is parked, or rely on Issue 02's check of windows still being moved.
- These checks are not the MVP 01 release gate's items 5 and 14, and they do not replace them. They can be run in the same sitting.

**Rules:** SW-24.

- [ ] 1. Main display only: switch to an empty workspace, so that the windows of 3-5 apps, Zoom included, are parked. For each, note the reported position against the requested point: the main display's visible frame maxX − 1, maxY − 1, or the corner itself for Zoom. Note the largest difference.
- [ ] 2. Repeat 1 in each arrangement that can be set up: an external display to the right reaching below the main display's bottom; to the right, bottom-aligned or higher; below; to the left; above.
- [ ] 3. With the external display to the right reaching below the main display's bottom, switch between two workspaces ten times. Every window keeps its workspace (Debug > tracked windows), and `log stream --level info --predicate 'subsystem == "dev.diegorv.koko-spaces"'` shows no report from Issue 03.
- [ ] 4. Every failed fact is written under Comments.

## Comments

- 2026-11-19, criterion 1, run by an agent on the owner's request (agent-desktop 1.3.1 `list-windows`, which reads the Accessibility position; build installed from main at cc8f75d with `scripts/install.sh`). **Fail.** Main display only: 1920x1080, visible frame x 0-1920, y 30-967 (top-left coordinates), so the requested park point is (1919, 966). Switched from Workspace 1 to the empty Workspace 3 through the menu. Reported top-left of each parked window, read again 3 s later with the same values:
  - GitHub Desktop (960x937): (1919, 935), dx 0, dy -31
  - Claude (1912x874): (1919, 935), dx 0, dy -31
  - Google Chrome "New Tab" (1920x937, Workspace 2, already parked): (1919, 926), dx 0, dy -40
  - WhatsApp (800x874): (1919, 915), dx 0, dy -51
  - Herdr (1184x937): (1919, 939), dx 0, dy -27
  
  Largest difference: 51 points on y; x always matches. macOS does not let these windows go to the requested y, and the offset differs per window, so Issue 01's 2-point tolerance does not hold on this Mac: no parked window here counts as at its park point. Zoom was not tested (not installed). Every window kept its workspace (Debug > Tracked windows), switching back to Workspace 1 restored all four windows to their earlier frames, and `log stream --level info` showed nothing from koko during the switches. Stopped here, as the Notes say on a failed check; criteria 2 and 3 need an external display and were not run.
- 2026-11-19, re-check after Issues 07 and 08, run by an agent on the owner's request (agent-desktop 1.3.1; build installed from main at 025a7ea with `scripts/install.sh`). Main display only, same arrangement as above. **Pass on this display.**
  - Criterion 1 again: switched from Workspace 1 to the empty Workspace 3. macOS reported GitHub Desktop (1919, 935), Claude (1919, 935), Chrome (1919, 926) and Herdr (1919, 939); koko's state.json recorded `parkedTopLeft` with exactly those values for each window, so each parked window now counts as at its park point. WhatsApp was no longer open; Zoom still not installed.
  - Ten fast switches between Workspace 1 and Workspace 3 (no pause between them): every window kept its workspace (Debug > Tracked windows), the Workspace 1 windows came back to the frames they had before the switches, and `log stream --level info` showed no "seen at its park point" notice (Engine.swift:104) and nothing else from koko.
  - Not covered: criteria 2 and 3 with an external display, where a window at its park point has its centre on another display; that is the case Issues 01, 03 and 07 protect. Still to run with a display attached.
- 2026-11-28: closed as wontfix by the owner and moved to `.scratch/outdated/`, so its feature could be archived.
