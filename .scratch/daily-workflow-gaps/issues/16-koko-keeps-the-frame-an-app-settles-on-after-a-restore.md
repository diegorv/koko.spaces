# 16: koko keeps the frame an app settles on after a restore

**What to build:** Found in Issue 14's hand check on the owner's Mac (2026-11-23, see Issue 14's Comments). After koko restores a free window, the first frame it sees for that window counts as the answer to koko's own restore (`isAnswerToKoko` in `WorkspaceState+Observed.swift`), and its placement is not changed (Issue 14's rule). The owner's T3 Code window is restored at (-242,-996,1712,996) and then widens itself to 1920 on its own. koko keeps 1712, so every ⌃⌥⌘→/← round trip puts it back at 1712, the app widens it again, and `scripts/smoke.sh displays` reports it off by 208 pt. Owner decision (2026-11-23): koko accepts the frame an app settles on after koko restores it as the window's free placement, the same way Issue 14 follows other apps' moves.

**Blocked by:** 15

**Status:** resolved

**Notes:**

- What changes: for a free window, the frame an app settles on after answering koko's restore becomes its free placement, when it differs from what koko asked for. The question is when the app has "settled": the first answer may be partway (an Electron window can answer at once and resize again shortly after). Look at the observation stream on the real Mac for T3 Code and VS Code before choosing (the first frame after the restore, or the last one within a short window, or the next observation with no koko effect pending).
- What stays: koko's own frames (the restore it asked for, parking, the move below the bar) never become a placement; a zoned window still goes back to its zone; Issue 15's cut is a platform bug, not an app answer, and must be fixed there, not accepted here.
- An app that keeps fighting (resizes every time koko restores it) must not make koko loop: koko restores once per restore event, as today.
- Specs: `docs/spec/zones-drag-and-snap.md` and `docs/spec/displays.md` (what updates a free placement).
- Multiple displays: the answer can arrive on either display; both in the hand check.

- [x] Test first: a core test where a free window is restored by koko, the next observation shows the app put it at another size, and a later switch away and back restores it at the app's size. It fails before the change.
- [x] A core test: when the app answers with exactly koko's frame, nothing changes; a zoned window that answers with another size still goes back to its zone.
- [x] The specs say a free window keeps the frame its app settles on after a restore.
- [x] The typecheck check and the full suite pass.
- [x] **Done in `.scratch/daily-workflow-gaps/issues/20-the-open-hand-checks-of-daily-workflow-gaps.md` (2026-11-23).** Manual check after install (agent on the owner's Mac, recorded in Comments): the owner's T3 Code window (moved, never closed) comes back from three ⌃⌥⌘→/← round trips at the width it ends at the first time, and `scripts/smoke.sh displays` passes 3 runs out of 3. Never close T3 Code or Herdr.

## Comments
- 2026-11-23, owner: accept the app's size; open it and run it.
- 2026-11-23, deliver (branch issue/16-koko-keeps-the-frame-an-app-settles-on-after-a-restore): a free window now keeps the frame its app answers koko's restore with on its own display (WorkspaceState+Observed.swift), with core tests in OtherAppMovesTests and specs in zones-drag-and-snap.md, displays.md and parking-and-rescue.md. Review round 1 APPROVED (fixes: parking-and-rescue.md clause limited to the mapped answer, park-point case listed as a known limitation, doc comment grammar); round 2 APPROVED with no findings. Tests: swift build --build-tests exit 0, scripts/lint.sh exit 0, OtherAppMovesTests exit 0, full suite at 652331e 882 tests in 73 suites passed. The manual check after install is still open.
- 2026-11-23, hand check by the agent on the owner's Mac (main at c3f9757 installed with scripts/install.sh, arrangement A unless said; settings.json and state.json backed up first and restored byte for byte after; the HUD read through Accessibility):
  - The owner's T3 Code window, zoned in workspace 2's zone 1 (1164 pt): 3 ⌃⌥⌘→/← round trips, back at (-242,-996,1164,996) each time. Pass.
  - The same window sent to workspace 4 (free there) and set to 1712 pt wide through Accessibility: 3 round trips, back at (-242,-996,1712,996) each time, and its free placement follows the frame. Pass. T3 Code did not widen itself to 1920 this time, so the original case was not reproduced. The send removed T3 Code's seat in workspace 2 as the spec says; the restored backup put it back.
  - Not done: `scripts/smoke.sh displays` 3 of 3 (same reason as Issue 15). The criterion stays open.
- 2026-11-23, Mac session (agent on the owner's Mac, main at 288abe5 installed with scripts/install.sh, arrangement A; settings.json and state.json backed up at 16:07; "Click wallpaper to reveal desktop" set to "Only in Stage Manager" by the owner for displays, race and prompts):
  - Smoke: setup, desk_check, parking (six arrangements, twice), zones and inset (Halves on both displays: the AW2724HF on workspace 4, since workspace 2 is now 52.2 / 47.8) pass. displays: run 1 failed on the smoke's own check ("one new iTerm window opens, or one titled None among them": iTerm restored the owner's old windows when the smoke launched it), then runs 2, 3 and 4 passed in a row. teardown passes.
  - With the steps recorded above, this manual check is met.
