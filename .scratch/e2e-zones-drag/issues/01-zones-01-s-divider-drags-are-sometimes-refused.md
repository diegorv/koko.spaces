# 01: zones-01's divider drags are sometimes refused, so c1-c8 come back unsure

**What to build:** zones-01 drives its divider drags (steps 1, 3, 4, 5) in every run, so the scenario judges c1-c8 instead of reporting them unsure.

kh presses 2 pt inside Chrome-A's left edge (`--from -733,641`, Chrome-A at x -735 in Ai's right half on the MacBook, Claude in the left half with its right edge at -735) and drags left. In some runs Chrome-A does not resize within kh's check (about 220 ms), so kh gives up with `no_resize` on every divider drag and c1-c8 are `?`. In the same runs the ⇧-resize of step 8, from the same point, works.

Live runs on 2026-12-02, koko 0.2.709-0354a05, the MacBook left of the AW2724HF:

| Run | The owner's Claude before the run | zones-01 |
|---|---|---|
| 20261202-053024-828d12e | workspace 2, shown on the AW | 47/0/1 (only c9) |
| 20261202-062308-70e47d4 | workspace 4, hidden (the owner's app rule) | 39/0/9 |
| 20261202-065431-681b958 | workspace 4, hidden | 40/0/8 |
| 20261202-065814-681b958 | workspace 2 (moved there with `koko send` for the test) | 47/0/1 |
| 20261202-070626-c04db4c | workspace 4, hidden (sent back 6 min before) | 47/0/1 |

So Claude's workspace is not the trigger on its own: the last run had Claude hidden and the drags ran. When the drags fail, they fail for the whole run (all of steps 1-6), not one at a time.

What the watchers saw (a scratch tool that prints the on-screen windows over the press point at each app activation, and a listen-only event tap that prints, for each mouse down, the window under the pointer and the window macOS routes it to):

- 065431 (fails): just before the first drag, `Chrome-A > koko's border > Claude > WhatsApp > Spotify`; Chrome-A in front (kh's `neighbour_in_front` agrees), no app activation between that sample and the press. The tap was not running.
- 065814 (works): `Chrome-A > koko's border > the owner's Chrome > Claude > WhatsApp > Spotify > KokoBrain`.
- 070626 (works): every mouse down, the ⇧ one included, went to Chrome-A, both under the pointer and as its handler.

Not known yet: in a failing run, whether the press goes to Chrome-A (which then resizes too late for kh's check) or to another window. The next failing run with the tap on answers it. The load average was about 3 before the passing run 070626; it was not recorded for the failing ones. c9 (the outer-edge drag at the MacBook's border with the AW) is unsure in every run and is not part of this Issue.

**Blocked by:** none

**Status:** needs-triage

- [ ] The cause, shown on the live desk: which window takes the press in a failing run, and why Chrome-A does not resize.
- [ ] zones-01 runs its divider drags in every run: c1-c8 PASS or FAIL, not `?`.

E2E: zones-01

## Comments

- 2026-12-02: found after e2e-defaults-restore Issue 01's live check. A first version of this Issue blamed Claude's hidden workspace; run 070626 refuted it.
