# 03: Moving a divider by resizing, on this Mac

**What to build:** nothing, unless a check fails. The owner checks the divider resize with real windows and records the result under Comments. An agent launched on this Issue changes nothing, reports that it is `ready-for-human` and ends blocked.

**Blocked by:** 02

**Status:** ready-for-human

**Notes:**

- Setup: install koko from main with `scripts/install.sh`.
- If a check fails, record it under Comments and stop; the owner decides the follow-up.

**Rules:** SW-24.

- [ ] 1. On Halves with two windows, dragging the middle edge of the left window to about 60 % gives 60/40, and the right window follows as soon as the mouse is released.
- [ ] 2. Dropping near the middle snaps back to exactly 50/50; dropping at about 42 % stays there.
- [ ] 3. Quarters: the top-left window's right edge moves only the top row.
- [ ] 4. ⇧ while resizing, or a resize by the screen's edge, unsnaps the window as before, and the other window does not move.
- [ ] 5. Switching away and back keeps the new split; another workspace with Halves keeps 50/50.
- [ ] 6. With an app that has a minimum width (an Electron app), note what happens when the divider asks it to be narrower.
