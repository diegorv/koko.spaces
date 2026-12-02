# 02 discovery: an edge drag whose window resizes late goes on instead of giving up

No spec.md for this feature; the Issue and Issue 01 hold the evidence. Prior art: `.scratch/archived/real-e2e/work/22/` (the same kh drag code, pure rows in `kh selftest`).

## Why a hold at the press point does not work

koko reads the grabbed window's frame on every drag event (`PointerService.swift:184-186`) and switches `.armed` to `.resizing` the first time it sees the size more than 2 pt off, with no way back (`WorkspaceState+Pointer.swift:237-240`). A resize that is back within 2 pt at the mouse-up then moves no divider and the drop becomes a free placement (`WorkspaceState+Pointer.swift:113-132`). So any drag event kh posts after the window followed late (a drag back, a re-post) can make koko latch, and the refused drag lands.

## Files that change

- `e2e/native/kh/DragPlan.swift` (after `edgeCheckStep`): pure `lateResize(reads:startSize:waitMs:)` (`wait`, `followed`, `gaveUp`) and `lateResizeWaitMs` (300).
- `e2e/native/kh/Mouse.swift` (the `no_resize` case of the check): instead of giving up at once, read the window's size every `defaultStepMs` for up to 300 ms with no event posted. If a read shows the resize, the drag goes on with its remaining steps (pacing re-based) and ends as a normal drop; its result says `lateResizeMs`. If not, `giveUp` as before (drag back, mouse-up, `no_resize`). `window_not_following` and `tear_off` are unchanged.
- `e2e/native/kh/SelfTest.swift`: rows for `lateResize`, from runs 102301 (Chrome-A 1323 wide, read 1301 wide at the next read) and 104752 (the resize lands about 115 ms after kh's check).
- `e2e/src/drivers/kh-types.ts`: `KhDrag.lateResizeMs`.
- `e2e/scenarios/zones/zones-01-fiddling-with-the-split.scenario.ts`: c10, c11 and c12 return `?` when step 5's drag back to half was refused, since the split is then still what the first drop left (a tenth in run 102301).

## Defaults taken

- 300 ms wait: the late resizes seen landed within about 50 ms (102301) and about 115 ms (104752) of the press; 300 ms is over twice the later one. kh.ts's drag timeout (`dragSlackMs` 2000) covers it.
- A late resize now makes the drag land (checks judge koko) instead of ending `no_resize`; that overlaps Issue 01, which owns why Chrome-A resizes late.

## Risks

- A window that resizes after the 300 ms wait is still refused as before, and may still land late. Not seen in the runs so far.
- Criteria 1 and 2 are live (zones-01 on the owner's Mac, after the merge); the build checks only the selftest rows, the scenario gate's unit test and the compile.
