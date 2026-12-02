# 02: A drag kh gives up on still lands when the window resizes late

**What to build:** when kh refuses an edge drag with `no_resize`, the desk stays as it was before the press. koko never takes the refused drag as a drop, and the scenario's later checks judge koko, not a split kh changed by accident.

Run 20261202-102301-4d8ce83 (koko 0.2.709-0354a05, the MacBook left of the AW2724HF), zones-01 step 5's second drag:

- kh pressed at -1321, 641, 2 pt inside Chrome-A's left edge at -1323 (the split clamped to a tenth), and dragged right in three steps to -1299.
- kh's three frame reads, the last about 50 ms after the press, saw Chrome-A unchanged. So kh gave up: it posted a drag back to the press point and the mouse-up, 51 ms after the press.
- A listen-only event tap saw the mouse-up land on the owner's Chrome behind Chrome-A, because Chrome-A's edge was already at -1301: it had followed the last drag step, 22 pt, after kh's last read. The drag back did not undo it before the up.
- koko logged a pointer effect and Claude's HUD at that mouse-up and set Ai's split to 0.115.
- Step 6's outer-edge drag was refused as well. Steps 7-9 then FAILed c10-c12, which expect the half split this refused drag was meant to bring back (from the tenth): "Chrome-A at x -1301, y 202, 1301 × 878, expected x -735, y 202, 735 × 878" and "workspace 2 zone 1 width 0.11496598639455782, not exactly 0.5".

kh's give-up assumes the window "never moved the 4 pt koko needs, so koko ignores it". A window that resizes after kh's check breaks that, and a `?` turns into FAILs that are not koko's.

Run 20261202-104752-2627913 shows a second outcome. Step 4's first drag was refused the same way, and Chrome-A followed the last drag step only after the mouse-up. koko observed the change 70 ms after the up with no effect: the split stayed half, and Chrome-A stayed at x -757, 757 wide, 22 pt past its zone. kh then planned step 4's second drag from that edge and refused it too. The run ended at midday because step 5's drags worked, so no check FAILed this time. Whether koko should put a seated window back in its zone after the app resizes it on its own is not settled here. That is a koko behavior for the owner to decide, not part of this Issue.

Why Chrome-A resizes late, or not at all, is Issue 01. This Issue is about what a refused drag leaves behind, and, since the scope change in the Comments, about how kh continues an edge drag when a later frame read shows a resize.

The relay build cannot post events or read windows. The pure part of the change gets rows in `kh selftest`, which the build runs. The live part, zones-01 on the owner's Mac (it needs the Mac idle), is checked after the merge.

**Blocked by:** none

**Status:** ready-for-human

- [ ] A drag kh refuses leaves the window's frame and koko's layout as they were before the press, also when the window resizes after kh's check (live, after the merge).
- [ ] After a refused drag, the scenario's later checks do not FAIL because of that drag (live, after the merge).
- [x] `kh selftest` has rows for the logic that decides when a refused drag lets go.

E2E: zones-01

## Comments

- 2026-12-02: split from Issue 01 at the owner's request.
- 2026-12-02: scope changed, approved by the owner after the relay build. When kh's check reads no resize, kh now waits up to 300 ms with no event posted. A window that resizes in that time takes the rest of the drag, which ends as a normal drop (`lateResizeMs` in kh's result). Holding the button until the window came back was tried and dropped: koko latches a resize as soon as it reads the late frame, and a resize let go at its start frame leaves the window free. A window that resizes after the 300 ms still meets the old give-up. zones-01's c9-c12 are `?` when step 5's drag back to half is refused. The earlier text said c10-c12 failed in 102301 against the half split the refused drag should have left. That was wrong: the split was a tenth, and that drag was the one meant to bring it back to half.
- 2026-12-02: live after the merge (3a1f351a): zones-01 runs 113249, 114517, 114810, 115124 and 115439 had no late resize (no `lateResizeMs`), so the late path has not been seen live yet, and the two live criteria stay open. All divider drags ran in the five runs. 113249 and 114810 FAILed `desk.owner-windows-still` on koko's border, which is e2e-kh-bundle Issue 01, not this change.
- 2026-12-02: zones-01 runs 20261202-123906-a76ea74, 125001 and 125303 had no late resize either (no `lateResizeMs`), so the late path is still not seen live, and the two live criteria stay open. c9 was the only drag kh refused (`no_resize`, the outer edge), as in every run.
- 2026-12-02 audit. The fix and its self-tests landed in `3a1f351a`. The standard zones-01 artifacts omit `lateResizeMs`, so the eight post-merge reports leave open whether kh completed a drag after detecting a late resize. Owner sign-off is pending.
- Before the next live zones-01 run, arrange to capture kh's raw JSON stdout for each edge drag. On a successful drag, a numeric `lateResizeMs` counts milliseconds from the start of the wait after the initial resize check to the sample that showed the resize. The mouse press occurs earlier. The 300 ms deadline is nominal. On the first sample at or past the deadline, kh continues if it sees a resize and gives up with `no_resize` otherwise. The self-test accepts a resize sampled at 304 ms. A returned `null` means the drag completed without taking the late path. If kh refuses a drag, compare the frame and split with their values before the press and check for later failures caused by the refusal. Record the step, drag result and captured value for each successful drag alongside the report path and verdict here.
