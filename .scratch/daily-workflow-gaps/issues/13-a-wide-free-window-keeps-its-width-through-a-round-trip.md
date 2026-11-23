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
- [ ] Manual check after install (agent on the owner's Mac, recorded in Comments): a free window about 1700 pt wide on the AW2724HF comes back within 2 pt of its frame after ⌃⌥⌘→ and ⌃⌥⌘←, three times each in arrangements A and B, and `scripts/smoke.sh displays` passes in A and B. Never close T3 Code or Herdr.

## Comments
- 2026-11-23, owner: run it. No choice was given on what to remember, so the criteria stand: the window keeps the frame it had before the move until the user moves or resizes it; a resize on the other display is kept, scaled as today. Matches Issue 02's "a move there and back puts every window back at its frame".
- 2026-11-23, agent (branch issue/13-a-wide-free-window-keeps-its-width-through-a-round-trip): a free window centred on another display keeps its free placement when it is observed clamped on the smaller display, so ⌃⌥⌘← puts it back at its frame; the bar rule still moves it below the bar, and koko's restores clear `barMovedFrom` so later round trips get the below-bar move too. displays.md and bar-bridge.md updated. Full suite at 001d939: 865 tests in 72 suites, exit=0. Reviews: round 1 CHANGES_REQUESTED (blocker on trips 2-3 fixed, wording fixes), round 2 APPROVED, round 3 APPROVED. The manual check after install on the owner's Mac is still open.
