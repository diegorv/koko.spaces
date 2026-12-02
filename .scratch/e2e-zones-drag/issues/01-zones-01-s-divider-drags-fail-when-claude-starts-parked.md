# 01: zones-01's divider drags are refused when the owner's Claude window starts in a hidden workspace

**What to build:** zones-01 drives its divider drags (steps 1, 3, 4, 5) whatever workspace the owner's Claude window is in before the run, so the scenario judges c1-c8 instead of reporting them unsure.

kh presses 2 pt inside Chrome-A's left edge (`--from -733,641`, Chrome-A at x -735 in Ai's right half on the MacBook, Claude in the left half with its right edge at -735) and drags left. Chrome-A does not resize, so kh gives up with `no_resize` and every drag check is `?`. The ⇧-resize of step 8, from the same point, works.

Live runs on 2026-12-02, koko 0.2.709-0354a05, the MacBook left of the AW2724HF:

| Run | The owner's Claude before the run | zones-01 |
|---|---|---|
| 20261202-053024-828d12e | workspace 2, shown on the AW | 47/0/1 (only c9) |
| 20261202-062308-70e47d4 | workspace 4, hidden (the owner's app rule) | 39/0/9 |
| 20261202-065431-681b958 | workspace 4, hidden | 40/0/8 |
| 20261202-065814-681b958 | workspace 2 (moved there with `koko send` for the test) | 47/0/1 |

A watcher that printed the on-screen windows over the press point at each app activation saw, just before the first drag: in 065431, `Chrome-A > koko's border > Claude > WhatsApp > Spotify`; in 065814, `Chrome-A > koko's border > the owner's Chrome (2415) > Claude > WhatsApp > Spotify > KokoBrain`. Chrome-A was in front both times (kh's `neighbour_in_front` check agrees), and no app activated between the sample and the press. So the window directly below Chrome-A and its border differs: Claude, whose right edge is 2 pt from the press, when the drags fail; the owner's Chrome, inside its frame, when they work.

Not known yet: whether the press goes to Claude's resize area below Chrome-A (Claude is at its minimum width, so a drag left changes nothing), or whether a window parked by koko keeps some state (koko turns off the app's enhanced-user-interface flag when it parks it) that changes how it takes presses; and why the owner's Chrome and KokoBrain sit under the zone in one run and not in the other. c9 (the outer-edge drag at the MacBook's border with the AW) is unsure in every run and is not part of this Issue.

**Blocked by:** none

**Status:** needs-triage

- [ ] The cause, shown on the live desk (which window takes the press).
- [ ] zones-01 runs its divider drags with the owner's Claude in a hidden workspace: c1-c8 PASS or FAIL, not `?`.

E2E: zones-01

## Comments

- 2026-12-02: found after e2e-defaults-restore Issue 01's live check. Claude went to workspace 4 when it was reopened for the late-first-window reproduction; it is back in workspace 4.
