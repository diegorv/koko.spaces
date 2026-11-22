# 02: Move the shown workspace to the other display

**What to build:** A workspace shown on one display can be shown on the other only in two steps: switch the first display away from it, then switch the other display to it (a switch to a workspace another display shows only moves the focus, owner answer 1 of MVP 03). On 2026-11-22, moving the Spotify workspace from the MacBook to the AW and back worked in two steps each way, and Spotify filled the AW's zone. The owner asked for one command (MVP 03 owner answer 9, "after MVP 03"), like AeroSpace's `move-workspace-to-monitor`.

**Files:** Sources/KokoCore/, Sources/KokoPlatform/, Sources/KokoSpaces/, Tests/KokoCoreTests/, Tests/KokoPlatformTests/, docs/spec/, docs/decisions/future-candidates.md

**Blocked by:** none

**Status:** needs-triage

**Notes:**

- Listed in `docs/decisions/future-candidates.md`, "After MVP 03 (owner-requested)".
- Likely shape: a hotkey (and a status menu item) moves the focused display's workspace to the other display; the other display's workspace goes back to... (open question 2); the keyboard follows the moved workspace; windows map with Issue 04's helper, zones re-resolve on the new display (MVP 03 Issue 12).
- Open questions for the owner:
  1. Which hotkey? (AeroSpace uses `move-workspace-to-monitor --wrap-around next`.)
  2. What does the display it lands on stop showing: swap the two workspaces, or the target display's workspace goes hidden and the source display shows its previous workspace (or an empty one)?
  3. With three displays (not tested yet), "next" or "the one the pointer is on"?
- Multiple displays: two-display only today.

- [ ] The owner answers the open questions (recorded in Comments), then the Issue is set to ready-for-agent with test-first criteria.

## Comments

- 2026-11-22, owner's answers (survey):
  1. Hotkey: ⌃⌥⌘→ and ⌃⌥⌘← move the focused display's workspace to the next display (cycling with more than two).
  2. The two workspaces swap displays: neither display is left empty.
  3. Three displays: next and previous in display order (follows from 1).

- 2026-11-22, owner's answers to the remaining questions (survey):
  4. The keyboard goes with the moved workspace: the same app keeps the focus on the other display.
  Every question is answered: next step, test-first criteria and ready-for-agent.
