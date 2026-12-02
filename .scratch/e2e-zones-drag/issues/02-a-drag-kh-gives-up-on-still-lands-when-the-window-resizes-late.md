# 02: A drag kh gives up on still lands when the window resizes late

**What to build:** when kh refuses an edge drag with `no_resize`, the desk stays as it was before the press. koko never takes the refused drag as a drop, and the scenario's later checks judge koko, not a split kh changed by accident.

Run 20261202-102301-4d8ce83 (koko 0.2.709-0354a05, the MacBook left of the AW2724HF), zones-01 step 5's second drag:

- kh pressed at -1321, 641, 2 pt inside Chrome-A's left edge at -1323 (the split clamped to a tenth), and dragged right in three steps to -1299.
- kh's three frame reads, the last about 50 ms after the press, saw Chrome-A unchanged. So kh gave up: it posted a drag back to the press point and the mouse-up, 51 ms after the press.
- A listen-only event tap saw the mouse-up land on the owner's Chrome behind Chrome-A, because Chrome-A's edge was already at -1301: it had followed the last drag step, 22 pt, after kh's last read. The drag back did not undo it before the up.
- koko logged a pointer effect and Claude's HUD at that mouse-up and set Ai's split to 0.115.
- Step 6's outer-edge drag was refused as well. Steps 7-9 then FAILed c10-c12 against the half split the refused drag should have left: "Chrome-A at x -1301, y 202, 1301 × 878, expected x -735, y 202, 735 × 878" and "workspace 2 zone 1 width 0.11496598639455782, not exactly 0.5".

kh's give-up assumes the window "never moved the 4 pt koko needs, so koko ignores it". A window that resizes after kh's check breaks that, and a `?` turns into FAILs that are not koko's.

Why Chrome-A resizes late, or not at all, is Issue 01. This Issue is only about what a refused drag leaves behind.

**Blocked by:** none

**Status:** needs-triage

- [ ] A drag kh refuses leaves the window's frame and koko's layout as they were before the press, also when the window resizes after kh's check.
- [ ] After a refused drag, the scenario's later checks do not FAIL because of that drag.

E2E: zones-01

## Comments

- 2026-12-02: split from Issue 01 at the owner's request.
