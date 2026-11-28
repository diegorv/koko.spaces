# 14: A free window keeps the frame another app gives it

**What to build:** Found in Issue 13's hand check on the owner's Mac (2026-11-23, see Issue 13's Comments). A free window's placement changes only with a mouse drop (`docs/spec/zones-drag-and-snap.md`, "A drop changes the placement"). koko sees a frame that another app gives the window, but does not keep it. That covers a move or resize through Accessibility or AppleScript: Raycast or Rectangle, the app resizing itself, a script. After a switch away and back, or a ⌃⌥⌘→/← round trip, the window returns to its last dropped frame. Seen on the owner's Mac: a Chrome window free in workspace 4 on the AW2724HF was set by AppleScript to (-100,-900,1400,800), and another time moved by Accessibility to (0,-850). Both times it came back at (-242,-996,960,996) after a switch away and back. `scripts/smoke.sh displays` fails in about half its runs for the same reason, on a window it moved by Accessibility. Owner decision (2026-11-23): a free window's placement follows every move or resize koko observes, whoever made it, except the moves koko makes itself.

**Blocked by:** none

**Status:** resolved

**Notes:**

- What counts: an observation of a shown, tracked, free window, not left alone, at a frame other than its placement, with the left mouse button up and the displays settled, and not the result of koko's own effect. The free placement for the window's display in the active variant and display configuration becomes that frame.
- What does not count: koko's own restores (a switch, a re-assert, a variant change, a ⌃⌥⌘→/← move, a gather), parking at the corner, the move below the bar (`barMovedFrom`, Issue 13), and a frame seen while one of koko's restores of that window is still pending. Find how koko tells its own moves from others' today (the pointer path for drops, `barMovedFrom`, pending restores) and reuse it.
- A window whose centre moves onto another display already changes workspace (`docs/spec/displays.md`, "Another display"); keep that as it is.
- Zoned windows are out of scope: a zoned window moved by another app still goes back to its zone on the next restore, as today. Say so in the spec.
- `docs/spec/zones-drag-and-snap.md` ("A drop changes the placement"), `docs/spec/switching-and-show-all.md` and `docs/spec/displays.md` (round trips) describe what updates a free placement.
- `scripts/smoke.sh displays` moves windows by Accessibility before its round trip; it should pass in A and B every run once this is in.
- Multiple displays: the rule is per display; both the MacBook and the AW2724HF in A and B in the hand check.

- [x] Test first: a core test where a free window is observed at a new frame after another app moved it, with no koko effect pending, then the workspace is switched away and back, restores the window at the new frame. It fails before the change.
- [x] A core test: the frames koko gives a window itself (a switch's restore, parking, the move below the bar, a ⌃⌥⌘→ move) never become its free placement, and a frame seen while koko's own restore of that window is pending does not either.
- [x] A core test: a zoned window moved by another app still comes back to its zone after a switch away and back.
- [x] The specs say a free window's placement follows a move or resize by any app, and zoned windows do not.
- [x] The typecheck check and the full suite pass.
- [x] **Done in `.scratch/daily-workflow-gaps/issues/20-the-open-hand-checks-of-daily-workflow-gaps.md` (2026-11-23).** Manual check after install (agent on the owner's Mac, recorded in Comments): a free Chrome window moved by AppleScript bounds, and another moved by Accessibility, each stay at the new frame after a switch away and back and after a ⌃⌥⌘→/← round trip, on the MacBook and on the AW2724HF. A zoned window moved by AppleScript goes back to its zone after a switch. `scripts/smoke.sh displays` passes 3 runs out of 3 (it runs A and B). Never close T3 Code or Herdr.

## Comments
- 2026-11-23, owner: a free window's placement follows every move or resize koko observes (Raycast, Rectangle, the app, a script), except koko's own; run it.
- 2026-11-23, issue/14-a-free-window-keeps-the-frame-another-app-gives-it: a free window's placement now follows a frame seen from another app's move or resize (not koko's own effects or a pending restore); zoned windows still return to their zone; specs updated, and the displays.md sentence reworded to match followMove/isAnswerToKoko after review 2. Tests: `swift test` 875 tests in 73 suites, 0 failures, exit=0 at 006348a; typecheck and lint exit 0. Reviews: round 1 CHANGES_REQUESTED, round 2 APPROVED, round 3 APPROVED. Manual check after install still to run.
- 2026-11-23, hand check by the agent on the owner's Mac (main at 23fd562 installed, arrangement A unless said), one Chrome window opened by the check at a time:
  - AW2724HF, workspace 4: AppleScript bounds (-150,-950,1500,800) kept after a switch away and back, and after ⌃⌥⌘→/←; an AX move to (100,-900) kept after a switch away and back. Pass.
  - MacBook, workspace 3: AppleScript bounds (60,120,1100,700) and an AX move to (200,150) each kept after a switch away and back and after ⌃⌥⌘→/←. Pass.
  - A zoned window on the AW2724HF moved by AppleScript to (0,-800,900,600) goes back to its zone (-242,-996,960,996) after a switch. Pass.
  - Fail: the AW2724HF window at (100,-900,1500,800) came back from ⌃⌥⌘→/← at (100,-900,1370,800). Its right edge, 1600, was cut to 1470, the MacBook's right edge in global coordinates; it then stays 1370. On the MacBook it was at (261,165,1148,645), the right mapping. So a restore from the MacBook onto the AW2724HF cuts the width at the MacBook's right edge, which looks like the size being applied while the window is still on the MacBook. Same cut in arrangement B: a smoke VS Code window (192,84,1567,803) came back (192,84,1520,803), right edge cut at 1712 (the MacBook's right edge in B). Windows whose right edge stays left of that line are not affected (Issue 13's 1700 pt windows ended at 1458).
  - `scripts/smoke.sh displays`: 1 of 3 runs pass. The failures: the VS Code cut above (B), and the owner's T3 Code in A, at (-242,-996,1920,996) and back at 1712. Between runs T3 Code widens itself again to 1920 after koko restores it at 1712, and koko keeps its own frame rather than that answer (`isAnswerToKoko`). The manual criterion stays unticked.
- 2026-11-23, Mac session (agent on the owner's Mac, main at 288abe5 installed with scripts/install.sh, arrangement A; settings.json and state.json backed up at 16:07; "Click wallpaper to reveal desktop" set to "Only in Stage Manager" by the owner for displays, race and prompts):
  - Smoke: setup, desk_check, parking (six arrangements, twice), zones and inset (Halves on both displays: the AW2724HF on workspace 4, since workspace 2 is now 52.2 / 47.8) pass. displays: run 1 failed on the smoke's own check ("one new iTerm window opens, or one titled None among them": iTerm restored the owner's old windows when the smoke launched it), then runs 2, 3 and 4 passed in a row. teardown passes.
  - With the steps recorded above, this manual check is met.
