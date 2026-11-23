# 11: A layout change on a tie picks the first zone

**What to build:** Found in Issue 01's review (`.scratch/daily-workflow-gaps/work/01/review-2.md`) and seen on the owner's Mac (2026-11-22, see Issue 01's Comments). When a window is moved to a new layout by overlap, `ZoneLayout.zone(overlappingMost:)` picks the zone with the largest overlap and documents "the first of them on a tie". The overlaps are compared as exact floating-point numbers, so thirds that should tie do not: from Full to Thirds (or to a variant with three equal zones and nothing remembered), both KokoBrain and Claude land in the last third (x 1038 on the AW2724HF) instead of the first. From Full to Halves they land in the first half, as documented. With this Issue, zones that overlap equally within a tolerance tie, and the first of them wins.

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- `Sources/KokoCore/Zones/ZoneLayout.swift` (`zone(overlappingMost:)`, `max(by:)` with `<` on the overlap). The three thirds of a Full window have overlaps 1/3 computed from different rects (x 0, 1/3, 2/3), which differ in the last bits.
- Every caller of `zone(overlappingMost:)` changes with the tolerance: `chooseTemplate`, a variant change's fallback (Issue 01), and any other overlap placement. Check each one's tests and the specs that describe "the first on a tie".
- Pick the tolerance from the unit square (the zones are fractions), small enough not to merge real differences such as 60 / 40.

- [ ] Test first: from Full to Thirds, a window that fills the display goes to zone 1 (it goes to zone 3 today); from Full to Halves it still goes to zone 1; from 60 / 40 to Halves a window in the 60 zone goes to the left half.
- [ ] A variant with three equal zones and no remembered placement puts a full-size window in zone 1.
- [ ] The specs that mention the tie rule say "equal within a tolerance".
- [ ] The typecheck check and the full suite pass.
- [ ] Manual check after install (agent on the owner's Mac, recorded in Comments): on a workspace with two windows stacked in Full, choose Thirds in build mode; both land in the first third.

## Comments
- 2026-11-22, owner: run it (triaged to ready-for-agent).
