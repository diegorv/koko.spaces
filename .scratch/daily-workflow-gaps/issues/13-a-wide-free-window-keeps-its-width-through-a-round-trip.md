# 13: A wide free window keeps its width through a round trip

**What to build:** Found in the full regression on the owner's Mac (2026-11-23, main at 11c065d installed, see the Comments of Issue 02). In arrangement B (AW2724HF main, MacBook below at (242,1080)), the owner's T3 Code window was free on the AW2724HF at (0,84,1712,996). `scripts/smoke.sh displays` and a direct check both pressed ⌃⌥⌘→ and then ⌃⌥⌘←. The window came back at (0,84,1920,996): 208 pt wider. That happened once in four round trips, on the first trip after the window was 1712 wide; after that it stayed 1920 and came back unchanged. Arrangement A had no failure, and zoned windows came back exactly every time. Issue 02 promises that "a move there and back puts every window back at its frame". With this Issue, a free window that is wider (or taller) than the smaller display can hold still comes back at its own frame.

**Blocked by:** none

**Status:** resolved

**Notes:**

- Reproduce first on the real Mac. Put a free window about 1700 pt wide on the AW2724HF (T3 Code, VS Code or Chrome); mapped onto the 1470 pt MacBook it should be about 1300 pt. Press ⌃⌥⌘→ and record its frame on the MacBook and its stored free placement (state.json). Press ⌃⌥⌘← and record its frame back. Do this in A and in B.
- Reading, not checked: the proportional map gives about 1311 pt on the MacBook. The app (or macOS, at the screen edge) seems to keep the window wider, up to the MacBook's 1470, and koko then keeps the observed frame as the free placement (`docs/spec/displays.md`, "A frame from another display is mapped onto the display that restores it": "macOS may clamp the restored frame … koko keeps what the next observation reports"). Mapping 1470 back gives 1920. So the original width is lost in the observation the move triggers, not in the map itself.
- Where to look: `WorkspaceState+MoveWorkspace.swift` (the move), `WorkspaceState+Switch.swift` (`frame(_:mappedOnto:)`), and where an observation after a restore replaces a free placement (`WorkspaceState+Observed.swift`).
- Decide in the Issue's discussion what the window should remember: the frame it had before the move (kept until the user moves or resizes it), or the frame the app accepted. Record the choice in `docs/spec/displays.md`.
- Multiple displays: needs two displays of different sizes; the MacBook and the AW2724HF in A and B. Three displays not covered.

- [x] Test first: a core test with a free window wider than the target display can hold, where the platform reports a clamped frame after the move, comes back at its original frame after ⌃⌥⌘→ and ⌃⌥⌘←. It fails before the change.
- [x] A free window the user resizes on the other display keeps the new size when it comes back, scaled as today.
- [x] `docs/spec/displays.md` says what a round trip keeps for a window the smaller display cannot hold.
- [x] The typecheck check and the full suite pass.
- [x] **Done in `.scratch/daily-workflow-gaps/issues/20-the-open-hand-checks-of-daily-workflow-gaps.md` (2026-11-23).** Manual check after install (agent on the owner's Mac, recorded in Comments): a free window about 1700 pt wide on the AW2724HF comes back within 2 pt of its frame after ⌃⌥⌘→ and ⌃⌥⌘←, three times each in arrangements A and B, and `scripts/smoke.sh displays` passes in A and B. Never close T3 Code or Herdr.

## Comments
- 2026-11-23, owner: run it. No choice was given on what to remember, so the criteria stand: the window keeps the frame it had before the move until the user moves or resizes it; a resize on the other display is kept, scaled as today. Matches Issue 02's "a move there and back puts every window back at its frame".
- 2026-11-23, agent (branch issue/13-a-wide-free-window-keeps-its-width-through-a-round-trip): a free window centred on another display keeps its free placement when it is observed clamped on the smaller display, so ⌃⌥⌘← puts it back at its frame; the bar rule still moves it below the bar, and koko's restores clear `barMovedFrom` so later round trips get the below-bar move too. displays.md and bar-bridge.md updated. Full suite at 001d939: 865 tests in 72 suites, exit=0. Reviews: round 1 CHANGES_REQUESTED (blocker on trips 2-3 fixed, wording fixes), round 2 APPROVED, round 3 APPROVED. The manual check after install on the owner's Mac is still open.
- 2026-11-23, hand check by the agent on the owner's Mac (main at b7f3549 installed):
  - A Chrome window opened by the check, free in workspace 4 on the AW2724HF and widened to 1700 pt by dragging its right edge: ⌃⌥⌘→ shows it at 1302 pt on the MacBook, ⌃⌥⌘← brings it back at exactly 1700. Arrangement A 3 of 3 ((-242,-996,1700,996)), arrangement B 3 of 3 ((0,84,1700,996)). Pass.
  - A free VS Code window widened to 1567 pt by a drag: 4 of 4 round trips back exact. Every tracked window, the owner's T3 Code included, back within 2 pt after two round trips in A and two in B. Pass.
  - `scripts/smoke.sh displays`: 2 of 4 runs fail on one window each (A or B), a window the smoke moved onto the AW2724HF by Accessibility, for example VS Code at (-50,-996,1567,803) back at (-50,-996,1520,803). Not met, so the criterion stays unticked.
  - Cause found while checking: a free window's placement changes only with a mouse drop (`docs/spec/zones-drag-and-snap.md`, "A drop changes the placement"). A frame changed by Accessibility or AppleScript (the smoke's moves, Raycast or Rectangle, an app resizing itself) is seen but not kept: after a switch away and back the window returns to its last dropped frame. Seen twice on a Chrome window in workspace 4 (AppleScript bounds (-100,-900,1400,800) and an AX move to (0,-850)), both back at (-242,-996,960,996). The smoke's round-trip check compares against the moved frame. This is the specified rule, and changing it is a product decision for the owner.
- 2026-11-23, Mac session (agent on the owner's Mac, main at 288abe5 installed with scripts/install.sh, arrangement A; settings.json and state.json backed up at 16:07; "Click wallpaper to reveal desktop" set to "Only in Stage Manager" by the owner for displays, race and prompts):
  - Smoke: setup, desk_check, parking (six arrangements, twice), zones and inset (Halves on both displays: the AW2724HF on workspace 4, since workspace 2 is now 52.2 / 47.8) pass. displays: run 1 failed on the smoke's own check ("one new iTerm window opens, or one titled None among them": iTerm restored the owner's old windows when the smoke launched it), then runs 2, 3 and 4 passed in a row. teardown passes.
  - With the steps recorded above, this manual check is met.
