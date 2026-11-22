# 22: A click on a display's bare desktop makes it the focused display

**What to build:** Issue 09 makes every mouse-down the focused display's source, so a click on the AW2724HF's bare desktop, then ⌃⌥⌘ and a digit, switches the AW alone. On the real Mac this holds only when no other app's window had the keyboard. With a window on the MacBook focused (T3 Code or Herdr, by activation or a click), a click on the AW's bare desktop, then ⌃⌥⌘2, switches the MacBook instead. A click on a window's title bar on the AW still works. Find what moves `focusedDisplay` back to the MacBook after the click, reproduce it in an Engine test with the platform's event order, and fix it.

Seen on 2026-11-22 with main at fa62bd1 installed (MacBook Air M4 main, AW2724HF above at (-242,-1080), arrangement A), 4 runs out of 4: the MacBook showed workspace 3 (T3 Code, Herdr), the AW workspace 1. T3 Code (or Herdr) activated; a click (`scripts/smoke/pointer.swift`) at a bare point of the AW, (1582,-105); Finder became the front app with no focused window; ⌃⌥⌘2 switched the MacBook to 2 and left the AW on 1. With Finder or koko in front before the click, the same steps switched the AW. With GitHub Desktop's title bar on the AW clicked instead of the desktop, they switched the AW too. `scripts/smoke.sh displays` fails at "A: ⌃⌥⌘N switched AW2724HF" for this reason (its Terminal window on the MacBook has the keyboard before the click).

**Files:** Sources/KokoCore/, Sources/KokoPlatform/, Tests/KokoCoreTests/, Tests/KokoPlatformTests/, docs/spec/

**Blocked by:** none

**Status:** resolved

**Notes:**

- A lead, not a conclusion: Issue 18 made the post-scan activation name the app frontmost at the scan. A desktop click makes Finder the front app with no focused window, which keeps `focusedDisplay`, but a scan already in flight from the previous app, or a late focus notification of the app that lost the keyboard, can still deliver an activation of T3 Code's window and set `focusedDisplay` back to its display. Check the order with Issue 18's Engine test helpers.
- The rule to keep (owner answer 2): the focused display is the display of the window you type in or last clicked, and a click on a bare desktop counts as a click there. An activation that comes after the click and names a window that no longer has the keyboard must not move it back.
- Multiple displays: two-display behaviour, hand check in arrangement A.

- [x] Test first (SW-20): an Engine test with T3 Code's window focused on the MacBook, a pointer down and up on the AW's bare desktop, Finder's activation with no window and the post-scan activation in the platform's order: ⌃⌥⌘ and a hidden workspace's number then switches the AW only. It fails before the fix.
- [x] The cases that work today keep working: a click on a window on either display, ⌘Tab, and a desktop click with Finder or koko in front.
- [x] docs/spec/switching-and-show-all.md states the rule and its evidence.
- [x] Manual check after install (agent on the owner's Mac, arrangement A; recorded in Comments): with T3 Code focused on the MacBook, a click on the AW's bare desktop then ⌃⌥⌘ and a hidden number switches the AW only, 4 runs out of 4; `scripts/smoke.sh displays` passes in A and B.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-22, branch issue/22-a-desktop-click-focuses-its-display: a click on a display's bare desktop now makes it the focused display; a later activation naming a window that lost the keyboard no longer moves it back. Full suite: 651 tests in 63 suites passed (exit 0). Reviews: round 1 CHANGES_REQUESTED, fix round ran, round 2 APPROVED. Manual check after install still open.

- Hand check, 2026-11-22, by the agent on the owner's Mac (arrangement A, main at 8cd19d8 installed): with T3 Code or Herdr focused on the MacBook (by activation, and by activation plus a click), a click on the AW's bare desktop then ⌃⌥⌘2 switched the AW only, 4 runs out of 4. `scripts/smoke.sh displays` passed in A and B.
