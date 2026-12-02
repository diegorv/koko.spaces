# 01: zones-01's divider drags are sometimes refused, so c1-c8 come back unsure

**What to build:** zones-01 drives its divider drags (steps 1, 3, 4, 5) in every run, so the scenario judges c1-c8 instead of reporting them unsure.

kh presses 2 pt inside Chrome-A's left edge (`--from -733,641`, Chrome-A at x -735 in Ai's right half on the MacBook, Claude in the left half with its right edge at -735) and drags left. In some runs Chrome-A does not resize by kh's check (the third drag step, about 50 ms after the press), so kh gives up with `no_resize` and the drag's checks are `?`. The ⇧-resize of step 8 works in every run.

Live runs on 2026-12-02, koko 0.2.709-0354a05, the MacBook left of the AW2724HF. "Chrome-A sent" means the fixture had to `koko send` Chrome-A (koko window 10) into Ai because it opened outside it:

| Run | The owner's Claude before the run | Chrome-A sent | zones-01 | Divider drags refused |
|---|---|---|---|---|
| 20261202-052313-828d12e | | yes | 45/2/1 | 3 (c10 and desk checks FAIL) |
| 20261202-053024-828d12e | workspace 2, shown on the AW | yes | 47/0/1 (only c9) | none |
| 20261202-053759-3441c7a | | yes | 45/0/3 | from step 4 |
| 20261202-062308-70e47d4 | workspace 4, hidden (the owner's app rule) | yes | 39/0/9 | all, from step 1 |
| 20261202-065431-681b958 | workspace 4, hidden | yes | 40/0/8 | all, from step 1 |
| 20261202-065814-681b958 | workspace 2 (moved there with `koko send` for the test) | no | 47/0/1 | none |
| 20261202-070626-c04db4c | workspace 4, hidden | no | 47/0/1 | none |
| 20261202-083423-4d8ce83 | workspace 4, hidden | no | 47/0/1 | none |
| 20261202-102005-4d8ce83 | workspace 4, hidden | no | 47/0/1 | none |
| 20261202-102301-4d8ce83 | workspace 4, hidden | no | 43/3/2 | step 5's second drag (c10-c12 FAIL) |
| 20261202-103011-2940de9 | workspace 4, hidden | no | 47/0/1 | none |
| 20261202-103304-2940de9 | workspace 4, hidden | no | 47/0/1 | none |
| 20261202-103603-2940de9 | workspace 4, hidden | no | 47/0/1 | none |
| 20261202-104041-2627913 | workspace 4, hidden | forced via Dev on the AW | 14/0/0, stopped at step 3 by a key press | none in steps 1-3 |
| 20261202-104500-2627913 | workspace 4, hidden | forced via Dev on the AW | 47/0/1 | none |
| 20261202-104752-2627913 | workspace 4, hidden | forced via Dev on the AW | 46/0/2 | both drags of step 4 (late resize) |

Of the 5 runs where the fixture had to send Chrome-A, 4 had refused drags; of the 8 where it did not, 1 had (the late resize).

"Forced" is a local change to the fixture, not committed: Chrome-A is sent to Dev on the AW and back to Ai even when it opens in Ai, as in the runs that sent it. None of the three forced runs refused from step 1, so a send across displays does not cause that kind on its own.

Claude's workspace is not the trigger. The refusals come in two kinds.

**Chrome-A never resizes (062308, 065431).** Every divider drag is refused from step 1. koko logs no pointer effect at any of their mouse-ups (in passing runs each drop has one), and the split never changes (c10 and c12 PASS), so Chrome-A did not resize even after kh let go. Before the first drag of 065431, Chrome-A was in front over the press point (`Chrome-A > koko's border > Claude > WhatsApp > Spotify`, kh's `neighbour_in_front` agrees) and no app activated between that sample and the press. Which window took those presses is not known: the press tap was not running, and the ten runs with it on (070626 and every later one) never refused from step 1. Both runs had Chrome-A sent; so did 053024, which passed, so the send is a lead, not the cause. Since 065814 the fixture has not had to send Chrome-A.

**Chrome-A resizes too late (102301, 104752).** A listen-only event tap printed, for every mouse down, the window under the pointer and the window macOS routes it to: Chrome-A in every press of the run, the refused one included. On step 5's second drag (press at -1321, 2 pt inside Chrome-A's edge at -1323 after the clamp to a tenth), kh's three frame reads saw no change, so kh moved back to the press point and let go 51 ms after the press. At that mouse-up Chrome-A's edge was already at -1301: it had followed the last drag step (22 pt), late. koko took it as a drop (a pointer effect and the HUD at the mouse-up), the split went to 0.115, and steps 7-9 then FAILed c10-c12 against a half split that the refused drag never restored. kh's give-up assumes the window "never moved the 4 pt koko needs, so koko ignores it"; a late resize breaks that.

In 104752 the first drag of step 4 was refused the same way (press at -733, three reads unchanged, mouse-up 44 ms after the press with Chrome-A still at -735). Chrome-A then followed the last drag step after the mouse-up: koko observed it 70 ms after the up with no effect, and Chrome-A stayed at x -757, 757 wide, 22 pt past its zone. kh planned step 4's second drag from that edge as a single step of about 5 pt and refused it too. Step 5's drags started from the same edge and worked, and the run ended at midday.

The load average before 102301 was 2.2; before the passing 083423 and 102005, 1.8 and 2.0. c9 (the outer-edge drag at the MacBook's border with the AW) is unsure in every run and is not part of this Issue.

**Blocked by:** none

**Status:** needs-triage

- [ ] The cause, shown on the live desk: which window takes the press when Chrome-A never resizes, and why it does not.
- [ ] zones-01 runs its divider drags in every run: c1-c8 PASS or FAIL, not `?`.

E2E: zones-01

## Comments

- 2026-12-02: found after e2e-defaults-restore Issue 01's live check. A first version of this Issue blamed Claude's hidden workspace; run 070626 refuted it.
- 2026-12-02: 083423 ran with the press tap and the activation watcher, 102005 and 102301 also with an input tap. The input tap saw no hardware event during 102005 or 102301; the Mac's idle time still resets with kh's synthetic events, so a run started less than 60 s after the previous one is refused by preflight.
- 2026-12-02: Issue 02 lets a drag whose window resizes within 300 ms of kh's check go through, which covers the late kind seen in 102301 and 104752. What is left here is the kind where Chrome-A never resizes, and a resize later than 300 ms.
