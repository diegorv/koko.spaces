# 19: The focused window keeps the hotkeys when it crosses displays

**What to build:** When the window that has the keyboard moves to the other display, it joins the workspace shown there (Issue 06), but the hotkeys do not follow it. Two things go wrong:

- The focused display stays the old one. A drag sets `focusedDisplay` on its mouse-down (`WorkspaceState+Pointer.swift`), on the display the drag starts from. Nothing changes it when the window lands on the other display: no activation comes, because the app and its focused window are the same as before.
- The window does not become the most recently focused member (`lastFocused`) of the workspace it joins. `sendFrontWindow` sends that workspace's `lastFocused` (`WorkspaceState+Send.swift`), so a send from the new display sends another window.

The window with the keyboard is on the new display, so the focused display is now the new display (owner answer 2: "the window you type in or last clicked"), and ⌃⌥⌘⇧n sends that window.

Seen on 2026-11-22 with main at c8e4ed1 installed (MacBook Air M4 main at (0,0), AW2724HF above at (-242,-1080), arrangement A):

1. Calculator is in workspace 1 on the MacBook, and TextEdit is in workspace 2 on the AW. A click on Calculator's title bar, then on TextEdit's: TextEdit has the keyboard.
2. TextEdit is dragged by its title bar onto the MacBook (`scripts/smoke/drag.swift`). It joins workspace 1 and stays in front.
3. ⌃⌥⌘⇧2.

Expected: TextEdit goes back to workspace 2 and shows on the AW. Seen: nothing changes. The AW is still the focused display, and workspace 2's `lastFocused` names the member that left. When the window is moved by Accessibility instead of a drag, the same send sends the wrong window. `scripts/smoke.sh displays` (Issue 10's "sent with ⌃⌥⌘⇧2" step, in A and B) fails for this reason: its new TextEdit window joins the AW's workspace when it opens, moves to the MacBook by Accessibility, and the send then sends setup's other TextEdit window. With a click on the window that does not cross (Issue 10's manual check), sends in both directions work.

**Files:** Sources/KokoCore/, Tests/KokoCoreTests/, docs/spec/

**Blocked by:** none

**Status:** resolved

**Notes:**

- The crossing is in the `observed` rule (Issue 06's move of a member to the workspace shown on the display that now holds the window's centre). When the window that crosses is `focusedWindow`, the crossing also makes it the target workspace's `lastFocused` and the head of `focusHistory` (`markFocused`), and sets `focusedDisplay` to its new display. A window that crosses without the keyboard changes neither.
- A drag that ends on the other display has a mouse-up there. During koko's drag, the drop decides (MVP 02 Issue 22). The rule above can sit at the crossing or at the drop. Pick the smaller change, as long as the Accessibility move (no mouse at all) is covered too.
- Owner answer 5 (after a send the keyboard stays on the source display) is not affected: this is about the window that moves by itself, not about a send.
- Multiple displays: this is a two-display behaviour. The hand check below is on two displays, in arrangements A and B.

- [x] Test first (SW-20): the focused window dragged onto the other display joins the workspace shown there, becomes its `lastFocused`, and the new display becomes the focused display. ⌃⌥⌘⇧ with the old display's workspace number then sends it back.
- [x] Test first: the same with the window moved by an observation only (no pointer events), as an Accessibility move by another app is seen.
- [x] Test first: a window that crosses without being `focusedWindow` changes neither `lastFocused` nor `focusedDisplay`.
- [x] docs/spec/send-and-hotkeys.md and docs/spec/displays.md state the rule and its evidence.
- [x] Manual check after install (agent or owner, arrangements A and B; recorded in Comments): the three steps above send TextEdit back to the AW's workspace, and `scripts/smoke.sh displays` passes in A and B.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-22, branch `issue/19-the-focused-window-keeps-the-hotkeys-across-displays`: `cross` now gives the keyboard to the focused window that moves to the other display (it joins the shown workspace as `lastFocused`, and that display becomes the focused display); a window crossing without the keyboard changes neither. Tests in `CrossingDisplaysTests` cover drag (⇧ drop and snap), observation-only move and the non-focused case, in arrangements A and B; specs updated. Review fixes: `focusedDisplay` doc comment, switching-and-show-all.md definition, a snap-branch test. Typecheck exit 0 (0 warnings), lint exit 0, full suite at ebc7051 exit 0 (0 failures). Reviews: round 1 APPROVED (3 findings, fixed), round 2 APPROVED (no findings). The manual check after install in arrangements A and B is still open.

- Hand check, 2026-11-22, by the agent on the owner's Mac (arrangement A, main at 3718b55 installed), with Terminal instead of TextEdit: failed. A Terminal window moved from the MacBook onto the AW by Accessibility joined workspace 2 in front, but ⌃⌥⌘⇧1 then did nothing; after a click and a drag of Terminal from the AW onto the MacBook, ⌃⌥⌘⇧2 sent GitHub Desktop (workspace 1's previous most recent member) instead. The core rule needs `focusedWindow` to be the crossing window, which the real event sequence apparently does not leave. Filed as Issue 21; this criterion stays open.

- Hand check, 2026-11-22, by the agent on the owner's Mac (arrangement A, main at fa62bd1 installed), after Issue 21: the focused window keeps the hotkeys across displays: Issue 21's runs 1 and 2 passed 3 times out of 3 each. This criterion stays open only for `scripts/smoke.sh displays`, which waits on Issue 22.

- Hand check, 2026-11-22, by the agent on the owner's Mac (arrangement A, main at 8cd19d8 installed), after Issues 21 and 22: `scripts/smoke.sh displays` passed in A and B.
