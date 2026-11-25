# 22: kh mouse drag gives up on a window that follows one step behind

**What to build:** Kind: harness bug. `kh mouse drag` checks once, at step `--follow-after` (default 3, about 210 ms after the mouse-down), that a move drag's window sits within 2 pt of the cursor (`windowFollows`, `e2e/native/kh/DragPlan.swift:103`), or that an edge drag changed the size by more than 2 pt (`edgeResized`). On the owner's Mac windows follow one step behind the cursor, so the check fails while the window is following, `kh` refuses (`window_not_following` or `no_resize`) and releases the button about 220 ms into the drag. No scenario that drags can run until this changes.

Evidence, live run 1 (2026-11-24, report `~/Library/Application Support/koko-spaces-e2e/runs/20261124-150939-4c0bbbd/report.md`, `e2e/probed.md`):
- P07: the verify-follow drags of Chrome (`start` x 22 → 17 → 10 → 4 while the cursor went 617 → 611 → … at step 3, cursor delta −17.2/+11.5) and kitty (444 → 439 → 432 → 426) refused `window_not_following`.
- X1: the ⇧-held title-bar drag of a `KokoE2EWindow` refused `window_not_following` (cursor delta −21.9 at step 3; the timeline shows the frame at 712, 698, … following).
- P14: every divider drag refused `no_resize`: window 1 at (-242,-996,960,996), the drag from its right edge 2 pt inside (716) to the left, and the frame unchanged at steps 1-3 (t 187-214 ms). So P14 has no answer, and X5's "pointer lines per drag" has none either ("no drag ran").
- cli-evolution Release gate item 7 (`.scratch/cli-evolution/work/release-gate.md`): 3 of 6 move drags refused the same way, GitHub Desktop (frame −13/+8 against the cursor's −18.8/+11.3 at step 3) and once a native `KokoE2EWindow`; the drags that passed were the same window, same pacing.

What to decide and change (test first, in `kh`'s own selftest and `kh.test.ts`):
- Judge the follow from the window's delta against the cursor's delta one step earlier (or within a step's distance), or check over the last few steps instead of one, or check after the dwell; and give an edge drag more time before `no_resize`. Keep the real failure it exists for: a drag that grabbed nothing (the frame never moves) must still refuse.
- Then run P07, P14, X1 and X5 again in a probe run.

**Blocked by:** none

**Status:** ready-for-agent

## Comments

- 2026-11-24, fixed in 6277a4f (on main; asked by the owner in the live-run session): `windowFollows` takes the last step's length plus 2 pt per axis as slack, with `kh selftest` cases built from live run 1's timelines (Chrome P07 trailing on y, GitHub Desktop in the gate, `KokoE2EWindow` in X1 one step ahead) and a two-steps-behind case that still refuses. The edge check (`edgeResized`, P14's `no_resize`) is unchanged: in P14 window 1's frame did not move at all over three steps, and window 2 sits flush at x 718, so its own left edge may own the hit area at 716. That needs a look on the desk. Not verified live: P07, X1, P14 and X5 need the next probe run. Tests: swift test 1129 pass; bun test 304 pass; typecheck; lint; `kh selftest` 218 cases.

- 2026-11-25, probe run 1c (`~/Library/Application Support/koko-spaces-e2e/runs/20261125-192700-e70246b/report.md`): the move half holds live. X1's ⇧-held title-bar drag followed and ended free (124 pointer lines), and P07's verify-follow drags no longer refused. The edge half does not: all six P14 divider drags (default pacing and `--step-ms 8`, to 0.40, 0.49 and 0.345) refused `no_resize`. Window 1 stayed at (-242,-996,960,929) over steps 1–3 (t 181–220 ms). The drag started at x 716 (P14's `from`: window 1's right edge, 718, minus 2 pt), y -531.5, and the cursor moved left at the plan's pace. In the timeline, koko's focus border (id 427457, layer 3, frame x 716 w 963, `ignoresMouseEvents`) sits on window 2, whose left edge is about 718. So X5's "pointer lines per drag" still has no answer. Owner decision: fix it now, without blocking Issue 08; Issues 10 and 12 (zones-01, zones-02) are blocked by this Issue.
  - Remaining work (test first in `kh selftest`, `kh.test.ts` and the P14 probe test): find why an edge drag 2 pt inside window 1's right edge resizes nothing. Candidates, none verified: window 2's own left-edge resize zone (macOS lets it reach a few points outside the frame) takes the mouse-down at 716 when window 2 is in front; or `edgeResized` watches only window 1 while window 2's frame moved. Record window 2's frame in the drag timeline too. Then choose the grab point for an edge drag from that (for example, inside the window that owns the edge, past the neighbour's resize zone, or from `kh windows grab --kind edge:right`). Keep the real refusal: a drag that grabbed nothing still refuses `no_resize`.
  - Then run P14 and X5 again in a probe run on the owner's Mac.
