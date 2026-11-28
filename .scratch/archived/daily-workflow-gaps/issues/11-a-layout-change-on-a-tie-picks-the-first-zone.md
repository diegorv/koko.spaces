# 11: A layout change on a tie picks the first zone

**What to build:** Found in Issue 01's review (`.scratch/daily-workflow-gaps/work/01/review-2.md`) and seen on the owner's Mac (2026-11-22, see Issue 01's Comments). When a window is moved to a new layout by overlap, `ZoneLayout.zone(overlappingMost:)` picks the zone with the largest overlap and documents "the first of them on a tie". The overlaps are compared as exact floating-point numbers, so thirds that should tie do not: from Full to Thirds (or to a variant with three equal zones and nothing remembered), both KokoBrain and Claude land in the last third (x 1038 on the AW2724HF) instead of the first. From Full to Halves they land in the first half, as documented. With this Issue, zones that overlap equally within a tolerance tie, and the first of them wins.

**Blocked by:** none

**Status:** resolved

**Notes:**

- `Sources/KokoCore/Zones/ZoneLayout.swift` (`zone(overlappingMost:)`, `max(by:)` with `<` on the overlap). The three thirds of a Full window have overlaps 1/3 computed from different rects (x 0, 1/3, 2/3), which differ in the last bits.
- Every caller of `zone(overlappingMost:)` changes with the tolerance: `chooseTemplate`, a variant change's fallback (Issue 01), and any other overlap placement. Check each one's tests and the specs that describe "the first on a tie".
- Pick the tolerance from the unit square (the zones are fractions), small enough not to merge real differences such as 60 / 40.

- [x] Test first: from Full to Thirds, a window that fills the display goes to zone 1 (it goes to zone 3 today); from Full to Halves it still goes to zone 1; from 60 / 40 to Halves a window in the 60 zone goes to the left half.
- [x] A variant with three equal zones and no remembered placement puts a full-size window in zone 1.
- [x] The specs that mention the tie rule say "equal within a tolerance".
- [x] The typecheck check and the full suite pass.
- [x] Manual check after install (agent on the owner's Mac, recorded in Comments): on a workspace with two windows stacked in Full, choose Thirds in build mode; both land in the first third.

## Comments
- 2026-11-22, owner: run it (triaged to ready-for-agent).
- 2026-11-22, branch issue/11-a-layout-change-on-a-tie-picks-the-first-zone: `ZoneLayout.zone(overlappingMost:)` treats overlaps equal within 1e-9 as a tie and keeps the first zone, so Full to Thirds puts a full window in zone 1; doc comments in Arrangement, Variants and BuildMode and the spec say "equal within a tolerance". Tests: build and lint exit 0; ZoneLayoutTests, BuildModeTests, VariantTests pass; full suite at b11df5a 862 tests in 72 suites passed. Reviews: round 1 APPROVED (nits fixed), round 2 APPROVED (comment-wrap nit only). Manual check on the owner's Mac still open.
- 2026-11-22, hand check by the agent on the owner's Mac (main at 1a33535 installed, arrangement A): two Chrome windows opened by the check, stacked in Full on workspace 1 on the MacBook (both (0,87,1470,803), zone 31). Build mode, Thirds: both land in zone 1 (x 0), at (0,87,500,803) (Chrome's minimum width is 500 in a 490 pt third). Full and Thirds again: zone 1 again. Pass 2 of 2. Workspace 1 put back on Halves and the windows closed.
- 2026-11-23, full regression on the owner's Mac (main at 11c065d installed, arrangement A; smoke setup, desk_check, zones (4 of 5: one run saw the border a moment after focusing a free window), inset, parking, prompts, race (20 of 20) and displays passed; displays failed once in B on the owner's T3 Code window, free and 1712 pt wide on the AW, which comes back 1920 wide after a round trip through the 1470 pt MacBook): Pass. thirds by hand from stacked: both windows in the first third.
