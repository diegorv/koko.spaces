# 02: Parking corner clear of neighbour displays

**What to build:** parked windows on every display go into the corner that does not spill onto a neighbour display. MVP 01's corner function is replaced by AeroSpace's six-probe rule: probe two points outside the display frame, weighted 1, 1 and 10; the corner with fewer hits on neighbouring displays wins; a tie goes to bottom-right; bottom-left subtracts the window width. The corner is recomputed whenever the displays change. A parked window whose display disappears is re-parked on the main display, and its last shown frame is remapped proportionally.

**Blocked by:** none
**Also needs (other feature):** MVP 01's release gate passed (mvp-01-one-display released and in daily use)

**Status:** needs-triage

- [ ] Table tests for the corner function over arrangements: a display to the right, below, bottom-right, left and stacked, each with the expected corner.
- [ ] A reducer test: unplugging the display a window was parked on re-parks it on the main display with a remapped last shown frame.
- [ ] The typecheck check and the full suite pass.

## Comments
