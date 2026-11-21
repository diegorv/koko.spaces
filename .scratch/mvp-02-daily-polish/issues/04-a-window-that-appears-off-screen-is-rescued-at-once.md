# 04: A window that appears off-screen is rescued at once

**What to build:** An app can open a window off every display while koko runs (for example at the coordinates where koko had parked the window before the app quit). Today that window joins no workspace, show all does not bring it back, and only the next koko launch rescues it. Rescue it as soon as it is observed: centre it on the main display and let it join the active workspace, free, like any new window.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

**Notes:**

- `rescue(_:)` exists and runs only from the launch rules. The observed rule already admits a new window only when its centre is on the main display; a new, eligible window whose frame touches no display is the case to add.
- Only windows koko does not track yet and that lie on no display at all. A window on a non-main display stays left alone (main display only), and a tracked parked window is never "rescued".
- Rescue keeps today's rule for where it puts the window (centred on the main display).

- [ ] Test first (SW-20): an observation with a new eligible window off every display yields a rescue move and the window joins the active workspace with a free placement; a new window on a non-main display is still ignored; a parked member is untouched.
- [ ] The random-sequence invariants hold with windows appearing off-screen.
- [ ] The typecheck check and the full suite pass.
