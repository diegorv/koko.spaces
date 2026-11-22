# 21: A focused window that crosses displays keeps the hotkeys on the real Mac

**What to build:** Issue 19 made `cross` (`Sources/KokoCore/Workspace/WorkspaceState+Membership.swift`) give the keyboard to the focused window that moves to the other display: when `focusedWindow == key`, the window becomes `lastFocused` there and its display the focused display. `CrossingDisplaysTests` pass, but on the real Mac the rule does not take effect. The send after the crossing acts as if `focusedWindow` were not that window, so `focusedWindow` is probably nil or another window when the crossing comes. Find what the real event sequence leaves in `focusedWindow` (and `focusedDisplay`), reproduce it in an Engine test with the events in the order and with the contents the platform sends, and fix it.

Seen on 2026-11-22 with main at 3718b55 installed (MacBook Air M4 main at (0,0), AW2724HF above at (-242,-1080), arrangement A). Workspace 1 is shown on the MacBook and is empty, so koko is in front. Workspace 2 is shown on the AW (Herdr, T3 Code, GitHub Desktop). Terminal is not running.

1. `open -a Terminal`. Its new window opens on the MacBook and joins workspace 1. Terminal is in front, and the Accessibility focused window is that window.
2. System Events sets the window's position onto the AW (an Accessibility move by another app). The window joins workspace 2 and Terminal stays in front.
3. ⌃⌥⌘⇧1.

Expected: Terminal goes back to workspace 1 on the MacBook. Seen: nothing changes.

A second run, with a drag: Terminal is on the AW in workspace 2. A click on its title bar, then a drag of it onto the MacBook: it joins workspace 1 (where GitHub Desktop was the most recently focused member) and stays in front. ⌃⌥⌘⇧2 then sent GitHub Desktop to workspace 2, not Terminal.

**Files:** Sources/KokoCore/, Sources/KokoPlatform/, Tests/KokoCoreTests/, Tests/KokoPlatformTests/, docs/spec/

**Blocked by:** none

**Status:** resolved

**Notes:**

- Issue 18 found the same kind of gap: the core rule was right and tested, but the platform's event order did not reach it (the post-scan activation named the wrong app). Start from Issue 18's Engine test, which replays the platform's trigger order (`LiveObservationTriggers.handle`: `.focusChanged` sends `.activated` at once and asks for a scan; `.appActivated` asks for a scan; the scan sends `observed`, then `.activated` with the frontmost window).
- More data, 2026-11-22 (an exploratory run with the owner's real apps, `explore.py` seed 2): KokoBrain shown in workspace 2 on the AW, activated, then moved onto the MacBook (showing 4) by Accessibility and ⌃⌥⌘⇧4 sent at once with no new activation: afterwards KokoBrain was in workspace 2 and not on screen. The same move alone, three times, joined the MacBook's workspace within 0.5 s, so the send right after the crossing is the step that goes wrong, as in run 1.
- Candidates to check, not conclusions: the first `.activated` of a just-opened window comes before the window is tracked and clears `focusedWindow` (`WorkspaceState+Activated.swift`, the untracked branch); the post-scan activation may not come for an app that was already frontmost; koko's own activation, or a focus effect, may clear `focusedWindow` after it was set; a click on the title bar of the app already in front sends no activation.
- If `focusedWindow` cannot be trusted at the crossing, the rule may read the frontmost app's focused window from the observation instead. Pick the smallest change that holds for both runs above.
- Multiple displays: this is a two-display behaviour. The hand check below is on two displays, in arrangement A.

- [x] Test first (SW-20): an Engine test that replays run 1 (launch, the platform's activation and scan order, the Accessibility move) fails before the fix and, after it, a send with the MacBook's number sends the Terminal window back.
- [x] Test first: the same for run 2 (click, drag, drop on the other display), where the send sends the dragged window and not the other display's previous most recent member.
- [x] docs/spec/send-and-hotkeys.md states what the rule reads, with its evidence.
- [x] Manual check after install (agent on the owner's Mac, arrangement A; recorded in Comments): runs 1 and 2 send Terminal back. `scripts/smoke.sh displays` passes in A and B.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-22, branch `issue/21-issue-19-holds-on-the-real-mac`: Engine tests replay runs 1 and 2 and the send now targets the focused window after it crosses displays; docs/spec/send-and-hotkeys.md states what the rule reads. Full suite: 647 tests in 63 suites passed (exit 0). Reviews: round 1 CHANGES_REQUESTED (review.md), fix round ran, round 2 APPROVED (review-2.md). The manual check on the owner's Mac (runs 1 and 2, `scripts/smoke.sh displays` in A and B) is not yet done.

- Hand check, 2026-11-22, by the agent on the owner's Mac (arrangement A, main at fa62bd1 installed): run 1 (a new Terminal window moved onto the AW by Accessibility, then ⌃⌥⌘⇧3) and run 2 (the Terminal window dragged by its title bar onto the MacBook, then ⌃⌥⌘⇧1) each sent Terminal back, 3 times out of 3. `scripts/smoke.sh displays` sent the Chrome (A) and VS Code (B) windows to the other display's workspace; its only failure is the desktop-click step, which is Issue 22.

- Hand check, 2026-11-22, by the agent on the owner's Mac (arrangement A, main at 8cd19d8 installed), after Issue 22: `scripts/smoke.sh displays` passed in A and B.
