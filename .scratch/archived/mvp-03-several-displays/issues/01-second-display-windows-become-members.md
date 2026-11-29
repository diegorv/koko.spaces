# 01: Windows on every display become members

**What to build:** the main-display filter is lifted. Windows on any connected display can be members, switching restores and parks windows on every display in one batch (ADR-0007), and dragging shows zones on whichever display the cursor is over, snapping to that display's zone layout. MVP 01's invariant 8 becomes "every tracked window's display is connected, or the window is parked with a remembered display". Seeding an unseen configuration extends MVP 01's rule: displays matched by display id keep their zone layouts, new displays get Halves, and members on removed displays move proportionally onto the main display.

**Blocked by:** none
**Also needs (other feature):** MVP 01's release gate passed (mvp-01-one-display released and in daily use)

**Status:** needs-triage

- [ ] Reducer tests: a window on the second display joins the active workspace; a switch returns restores and parks for windows on both displays in one batch.
- [ ] Zone overlay model tests: dragging over the second display shows that display's zones and a drop snaps to them.
- [ ] Reducer tests for seeding: a display matched by display id keeps its zone layout, a new one gets Halves, and members of a removed display move proportionally onto the main display.
- [ ] A test of the display provider: the top inset shrinks only the displays chosen to have the bar; the others keep the visible frame macOS reports (spec, Implementation Decisions).
- [ ] The typecheck check and the full suite pass.

## Comments
