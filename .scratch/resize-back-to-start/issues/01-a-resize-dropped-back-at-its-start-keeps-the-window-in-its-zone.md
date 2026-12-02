# 01: A resize dropped back at its start keeps the window in its zone

**What to build:** when you grab a zoned window's edge, drag it, and bring every edge back to within 2 pt of where it started before you let go, nothing changes. The window stays in its zone, as after a click.

Today koko makes the window free instead. Once a drag has changed the window's size by more than 2 pt, koko treats it as a resize until the mouse-up. At the drop, no edge counts as moved, so no divider moves, and the drop falls through to a free placement at the dropped frame. On screen the window looks the same, but it has left its zone. The as-built spec documents this as "A resize that ends where it started makes the window free" (`docs/spec/zone-resize.md`, tagged `corner case` and `untested`).

The owner decided on 2026-12-02 that the window should stay in its zone. The case came up in e2e-zones-drag Issue 02's review. A reviewer reproduced it with a throwaway test on two Halves windows: a press on the right window's left edge, a drag 22 pt narrower, a drag back to the zone frame, and the mouse-up. The right window went from its zone to a free placement with no effects. The reviewer's test was not kept. This session confirmed the path by reading the drop rule (the resize branch returns nothing when no edge moved, and the code goes on to the free placement), not by a run.

Displays: the behavior does not depend on the number of displays. No test or hand check of it is recorded, on one display or more.

**Blocked by:** none

**Status:** needs-triage

- [ ] A zoned window resized and dropped with every edge back within 2 pt of its start keeps its zone placement; no divider moves and no free placement is recorded (a failing test first).
- [ ] The as-built spec's section on this case says so.

## Comments

- 2026-12-02: opened at the owner's request after e2e-zones-drag Issue 02's review.
