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

**Status:** ready-for-human

## Comments

- 2026-11-24, fixed in 6277a4f (on main; asked by the owner in the live-run session): `windowFollows` takes the last step's length plus 2 pt per axis as slack, with `kh selftest` cases built from live run 1's timelines (Chrome P07 trailing on y, GitHub Desktop in the gate, `KokoE2EWindow` in X1 one step ahead) and a two-steps-behind case that still refuses. The edge check (`edgeResized`, P14's `no_resize`) is unchanged: in P14 window 1's frame did not move at all over three steps, and window 2 sits flush at x 718, so its own left edge may own the hit area at 716. That needs a look on the desk. Not verified live: P07, X1, P14 and X5 need the next probe run. Tests: swift test 1129 pass; bun test 304 pass; typecheck; lint; `kh selftest` 218 cases.
