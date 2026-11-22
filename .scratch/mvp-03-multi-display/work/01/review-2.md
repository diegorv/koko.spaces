VERDICT: APPROVED

## Previous findings

| # | Finding (round 1) | Status | Evidence |
| --- | --- | --- | --- |
| 1 | nit, future-candidates.md:105: Tier 3 membership entry kept "with a per-display bar inset" while :136 closes it | resolved | db41f1c: :105 now ends "and zones on the second display."; `grep -n "bar inset"` finds only the closed candidate at :136. |
| 2 | nit, ADR-0003:13: "that display" was ambiguous in the corner rule | resolved | db41f1c: :13 reads "from the window's display's top down, for a top corner only beside the window's display"; `grep -n "that display"` on ADR-0003 finds nothing. The rule's meaning is unchanged from what ADR-0010 intends (the neighbour's area is measured against the window's display). |
| 3 | nit, future-candidates.md:48, :116, :197: references said archived MVP 03 Issue 01 "is coming" / "would replace" | resolved | db41f1c: D3 row (:48), the MVP 02 corner case (:116) and B10 (:197) point to `.scratch/mvp-03-multi-display/` Issues 04-06. Those exist (04 windows on every display are members, 05 hidden windows park at their own display, 06 moving a window to another display moves its workspace), so the pointer is right. Remaining "archived MVP 03 Issue NN" lines (:72, :73, :105) still name the archived plan, as the criterion requires. |

## Acceptance criteria re-checked

- [met] ADR-0007's Status line reads "Superseded by ADR-0010". In ADR-0003 (`:11`, `:13`, `:23`), the parking corner, the park point's edge and the top-corner clearance are on the display the window was last shown on, with the main display named only as the fallback, and its Status names ADR-0010. — The fix touches only ADR-0003:13, which now names "the window's display" in both clauses; :11 still defines the window's display with the main display as the fallback (ADR-0010); no other line changed.
- [met] `docs/decisions/future-candidates.md` marks D3 answered and closes the per-display inset candidate. A section `### After MVP 03 (owner-requested)` after Tier 2 lists the move-workspace-to-monitor command (answer 9, 2026-11-21). Summon-workspace, force assignment and next/prev monitor are corner cases under "**Several displays (MVP 03)**". Every reference to the archived plan says "archived MVP 03 Issue NN", and the Tier 3 membership entry is marked as planned in `.scratch/mvp-03-multi-display/`. — D3 at :48 still says "Answered on 2026-11-21"; :136 still closes the inset and :105 no longer contradicts it; :105 still says planned in `.scratch/mvp-03-multi-display/` (Issues 04-06); `grep -n "archived MVP 03 Issue"` shows :72, :73, :105, each with "archived"; the fixes removed three such references by pointing them at the new plan, not by renaming them wrongly.
- [met] No file outside `docs/` and `GLOSSARY.md` changes. — `git diff main...HEAD --name-only` lists four files under `docs/` and `.scratch/mvp-03-multi-display/work/01/` (discovery.md, review.md), the workflow's own records.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0 in the worktree. The fixes change only Markdown; `grep -rln "future-candidates\|0003-park" Tests scripts` exits 1, so no test file covers the changed paths. The full suite is deliver's to run.

## Findings

None open or new. The fixes are docs-only, change no test, and stay within the Issue's file list.

## Checks run by this re-review

- `swift build --build-tests`: exit 0.
- `scripts/lint.sh`: exit 0.
- Full suite not run; deliver runs it.
