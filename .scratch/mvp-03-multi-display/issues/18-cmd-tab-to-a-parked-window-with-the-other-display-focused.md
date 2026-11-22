# 18: ⌘Tab to a parked window works with the other display focused

**What to build:** Issue 09 says that ⌘Tab (or a Dock click) to a parked window of a hidden workspace shows that workspace on the focused display (branch 4 of `activate`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift`). On the real Mac it works only when the MacBook (main) is the focused display. With the AW2724HF focused, nothing changes: the app comes to the front with its window still parked, so the keyboard is with a window nobody can see. `state.json` does not change either, so the core makes no switch. `FocusedDisplaySwitchTests` passes for the same case, so the gap is between the real events and the core: the events koko gets, their order, or their contents. Find the cause, reproduce it in a test, and fix it.

Seen on 2026-11-22 with main at 613f31a installed (MacBook Air M4 main at (0,0), AW2724HF above at (-242,-1080), arrangement A), every time, five runs:

1. The MacBook shows workspace 4 (empty), so workspace 1 (TextEdit "koko smoke", Calculator) is hidden and its windows are parked at the MacBook's corner, TextEdit at (1469,858). The AW shows workspace 2 (a Finder window, Herdr).
2. `tell application "Finder" to activate`, then a click (`scripts/smoke/pointer.swift`) inside the Finder window on the AW. The AW is now focused: ⌃⌥⌘4 at this point switches only the AW, as Issue 09 wants.
3. `tell application "TextEdit" to activate`.

Expected: the AW shows workspace 1, with TextEdit and Calculator mapped onto it, and the keyboard is with TextEdit. Seen: the desk stays (4, 2), TextEdit is the front app, and its window stays parked at (1469,858). Polling `state.json` every 50 ms for 4 s shows no change at all. It is the same with step 2 done by `activate` alone (Finder's focused window was then nil). With the MacBook focused (koko front, after the switch to the empty workspace 4), step 3 shows workspace 1 on the MacBook within a second.

**Files:** Sources/KokoCore/, Sources/KokoPlatform/, Tests/KokoCoreTests/, Tests/KokoPlatformTests/, docs/spec/

**Blocked by:** none

**Status:** resolved

**Notes:**

- Start where the real event path leaves what `FocusedDisplaySwitchTests` covers. An activation reaches the core twice: at once from the Accessibility focus notification (`LiveObservationTriggers.handle`, `.focusChanged`), and again after the scan with the observation's `frontmostWindow` (`Engine.requestScan(thenActivate:)`). Each can arrive with a different window, or nil, and the scan's `observed` comes before the second one. Also check what the click in step 2 leaves behind (`WorkspaceState+Pointer.swift`, the drag state), and whether a hidden workspace's window parked at the MacBook's corner is seen differently once the AW is the target, for example by `followComebacks` or the park-point rule.
- The fix must keep Issue 09's rule: the target display (`focusedDisplay ?? main`) switches, and a window of a workspace already shown on some display switches nothing.
- Reproduce with an Engine test (fixture A, the events in the order the platform sends them), not only a core test that calls `activate` directly. That direct test already passes.
- Multiple displays: this is a two-display behaviour. The hand check below is on two displays, in arrangement A.

- [x] Test first (SW-20): a test that fails before the fix reproduces the steps above, with the events and the window ids the platform sends, and after the fix shows workspace 1 on the AW, TextEdit restored on the AW and focused.
- [x] With the MacBook focused, the same steps still show workspace 1 on the MacBook (existing tests keep passing).
- [x] docs/spec/switching-and-show-all.md states the rule and its evidence. If the cause is a platform event order, the spec says so.
- [x] Manual check after install (agent or owner, arrangement A; recorded in Comments): the three steps above show workspace 1 on the AW with TextEdit in front and not parked. `scripts/smoke.sh displays` and `prompts` still pass.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-22, branch `issue/18-cmd-tab-to-a-parked-window-with-the-other-display-focused`: ⌘Tab to a parked window now shows its workspace on the focused display (AW) instead of the MacBook; Engine test SW-20 reproduces the platform event order; spec records the rule and the frontmost-app activation window. Fix round: comment rewrap in LiveWindowSystem.swift and spec tidy. Tests: `swift build --build-tests` exit 0, 0 warnings; `scripts/lint.sh` exit 0; full suite at e2d95ac exit=0 (253 tests in 38 suites, 640 tests in 63 suites). Reviews: round 1 APPROVED, round 2 APPROVED (fix round ran). The manual check after install is still open for the owner.

- Hand check, 2026-11-22, by the agent on the owner's Mac (arrangement A, main at aa752dc installed), with real apps instead of TextEdit: a Terminal window in workspace 3 was parked by a switch of the MacBook to the empty workspace 4; a click on Herdr's title bar on the AW2724HF, then activating Terminal, showed workspace 3 on the AW with Terminal in front at (19,-855), not parked (before the fix nothing changed). With GitHub Desktop on the MacBook clicked instead, the same activation showed workspace 3 on the MacBook. `scripts/smoke.sh prompts main` and `prompts other` passed. `displays` failed at two steps that are not this Issue's: no bare desktop point on the AW, which the owner's T3 Code and Herdr windows covered, and B's "sent with ⌃⌥⌘⇧2", which is Issue 19. This criterion stays open until `displays` passes after Issue 19 and Issue 20.

- Hand check, 2026-11-22, by the agent on the owner's Mac (arrangement A, main at fa62bd1 installed): ⌘Tab to a parked window works on either focused display (see Issue 18's earlier Comments); `prompts` waits on Issue 23 and `displays` on Issue 22.

- Hand check, 2026-11-22, by the agent on the owner's Mac (arrangement A, main at ca9fd10 installed, smoke at c0ab0eb with the owner's real apps): `scripts/smoke.sh` setup, desk_check, zones, inset, parking (six arrangements) and displays (A and B) passed, and prompts main, prompts other, race main and race other passed, except one known corner case: in race other, run 9 (Spotify activated, then a switch 0 ms later) once left the desk on Spotify's workspace (1 run in about 20; with 50 ms or more it held).
