# 05: Parked positions on this Mac

**What to build:** nothing. The human installs the build that holds Issues 01-03 with the install script. On real windows and displays, they check what the fakes cannot:
- where macOS reports a parked window;
- whether Issue 01's tolerance holds;
- whether Issue 03 stays quiet in normal use.

Each result goes under Comments (pass or fail, with a short note). This Issue is the human's: an agent launched on it changes nothing, reports that it is `ready-for-human` and ends blocked. Only the human ticks its boxes and sets its status.

**Blocked by:** 01, 02, 03

**Status:** ready-for-human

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
