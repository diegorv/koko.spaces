# 20: The keyboard goes to koko when no window is shown

**What to build:** Issue 16's desktop focus does not work on the real Mac. On Finder's desktop AXScrollArea, AXMain and AXFocused read as not settable; the writes return success and change nothing, so activating Finder makes its window parked in another workspace key. After a switch to an empty workspace the desk then follows that window away: one Finder activation sends several `activated` events, the first clears `isFinderActivationPending` and a later one, naming the parked window, starts the switch (`scripts/smoke.sh prompts` and `race`, Issue 16 Comments). Instead, when the active workspace has no shown member (the last send, a switch to an empty workspace), activate koko itself: koko has no window there, so no window holds the keyboard and no Finder window comes forward. Remove the Finder desktop path and the pending-activation flag if nothing needs them any more, and take ⌘Q away from koko's main menu so a reflex ⌘Q on an empty workspace does not quit koko.

**Files:** Sources/KokoCore/, Sources/KokoPlatform/, Sources/KokoSpaces/, Tests/KokoCoreTests/, Tests/KokoPlatformTests/, scripts/smoke/, docs/spec/, GLOSSARY.md

**Blocked by:** none

**Status:** resolved

**Notes:**

- Prototype on the real Mac, 2026-11-21: `LiveWindowSystem.focusDesktop()` replaced by `NSApp.activate()`, and `kk.check_keyboard_not_parked` accepting koko's bundle with no window. `scripts/smoke.sh prompts` passed whole (after the last send and after a switch to empty workspace 3 the front app is koko with no focused window and the desk stays put) and `race` passed 20 of 20. macOS accepted the activation from a hotkey and from a `koko://switch` URL.
- While koko is active the menu bar shows its default menus (koko.spaces, Edit, View, Window, Help), whose koko.spaces menu holds "Quit koko.spaces" on ⌘Q. Quit stays in the status menu. Keep the other default items unless discovery finds one that does harm.
- `activate(pid:focusedWindow:)` (`WorkspaceState+Activated.swift`) already clears the focused window for an untracked app; koko's own windows are not tracked, so its activation should start no switch. A reducer test should pin that.
- `NSApp.activate()` can be refused (cooperative activation); then the keyboard stays where it was, as before Issue 16. Say in the effect's doc comment that this is accepted; log nothing new unless a refusal can be detected.
- The effect name and the glossary term "desktop focus" no longer describe the result; rename if it reads better (for example `focusNothing` or `activateKoko`), and update `docs/spec/` (send and switching behaviors, Issue 16's evidence lines) and GLOSSARY.md.
- While in `docs/spec/`: the "Biggest gaps" column of `docs/spec/README.md` (lines 53, 58, 59, 62, 63) still says Settings changes are lost or never written; Issue 19 fixed that (`work/19/review-2.md`, the minor finding left open). Correct those cells.
- Multiple displays: which display's menu bar shows koko's menus is untested; say so in the spec.

- [x] Test first (SW-20): the reducer yields the same no-window focus effect for the last send and for a switch to a workspace with no shown member; koko's own activation afterwards changes neither the desk nor any membership.
- [x] Test first: the Engine with the fake window system carries the effect out by activating koko, not Finder, and no parked window ends up focused.
- [x] `scripts/smoke/kk.py` accepts koko in front with no focused window as "no window holds the keyboard".
- [x] ⌘Q is not bound in koko's main menu; Quit in the status menu still quits.
- [x] Manual check after install: `scripts/smoke.sh prompts` and `scripts/smoke.sh race` pass with a Finder window parked in workspace 2.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-21, branch `issue/20-the-keyboard-goes-to-koko-when-no-window-is-shown`: when no window is shown (the last send, or a switch to a workspace with no shown member) koko activates itself (`.activateKoko`, `NSApp.activate()`) instead of focusing Finder's desktop; Quit is unbound from koko's main menu (the status menu's Quit stays); `scripts/smoke/kk.py` accepts koko in front with no focused window; spec and glossary updated. Review round 1: APPROVED (`work/20/review.md`; finding 1 left to the owner's ⌘Q hand check, nits 2-3 optional and not applied). Full suite at 6988245: 225 + 450 tests passed, exit 0. Still open: the manual smoke check (`scripts/smoke.sh prompts` and `race` with a Finder window parked in workspace 2) and the ⌘Q hand check, both on the installed app.
- 2026-11-21, smoke on the real Mac (MacBook Air + AW2724HF above, main at 7631a67 installed, Issues 19 and 20 in): `scripts/smoke.sh prompts` passes the keyboard and desk checks after the last send and after a switch to empty workspace 3 (koko in front, no focused window) and `race` passes 20 of 20, with a Finder window parked in workspace 2; the only prompts failures are Issue 21's first-prompt selection. ⌘Q with koko in front on an empty workspace does not quit it; Quit in the status menu still does, and after the relaunch `desk_check` passes. Multiple displays: the menu bar of the built-in display was the one checked.
