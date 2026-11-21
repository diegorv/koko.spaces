# 07: ⌃⌥⌘C cycles the windows stacked in a zone

**What to build:** Several windows can share a zone; the front one shows and the others hide behind it. ⌃⌥⌘C brings forward the next window of the zone the front window is in, wrapping around.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

**Notes:**

- The owner chose a fixed order over most-recently-used. Members are a dictionary with no entry order, so the fixed order is ascending window key, the tie-break the code already uses elsewhere; it roughly follows the order the windows were opened. Storing the order windows entered the zone would need a new persisted field; not done.
- Nothing happens when the front window is free, not tracked, or alone in its zone.
- "Next" means the member after the front one in that order; focusing it raises it (the existing focus effect).
- Add C to the hotkey layer's known keys.

- [ ] Test first (SW-20): reducer tests for a zone of three (cycles and wraps), a zone of one, a free front window.
- [ ] Bindings table test: ⌃⌥⌘C maps to the new event.
- [ ] The typecheck check and the full suite pass.
