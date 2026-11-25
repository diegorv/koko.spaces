# 16: The keyboard never stays with a parked window

**What to build:** Two cases still leave the keyboard with a parked, invisible window (review of Issue 02, `work/02/review.md` finding 4 and `work/02/review-2.md` finding 1). First, after the last send, koko activates Finder; when Finder has a window parked in another workspace, `NSRunningApplication.activate()` most likely makes that off-screen window key, so typing reaches an invisible Finder window. Second, a switch to an empty workspace focuses nothing (`focusEffect` in `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:177` returns no effect), so the app in front keeps the keyboard while its window is now parked. In both cases give the keyboard to the desktop without bringing any Finder window forward, and make the smoke check see which window holds the keyboard, not only which app is in front.

**Files:** Sources/KokoCore/Workspace/, Sources/KokoPlatform/, Tests/KokoCoreTests/, Tests/KokoPlatformTests/, scripts/smoke/

**Blocked by:** none

**Status:** resolved

**Notes:**

- The last-send rule is in `sendFrontWindow` (`WorkspaceState+Send.swift`): it returns `[park, .activateApp(.finder)]` and sets `isFinderActivationPending`, which stops the activation that follows from switching the desk. If the desktop gets the keyboard without a Finder window coming forward, that flag and its known limits (`work/02/review-2.md` Resolution 3) may no longer be needed. Keep it only if the new path still produces a Finder `activated` naming a parked window.
- Candidates for the desktop focus: setting focus on Finder's desktop element through Accessibility, or activating Finder in a way that brings no window front. Neither has been checked on the real Mac. Discovery must say which one it picks and why; only the smoke run proves it.
- The switch case and the send case should end in the same effect, so one rule covers "no shown member left in the active workspace".
- `scripts/smoke/prompts.py` checks only that the front app is not TextEdit or Calculator. `smoke.sh setup` already parks a Finder window in workspace 2, which is the case that breaks.
- Multiple displays: the desktop exists on every display; which display's desktop gets the keyboard is untested. Say so in the Issue's Comments after the smoke run.

- [x] Test first (SW-20): a reducer test where a switch lands on an empty workspace yields the desktop-focus effect; a switch to a workspace with a shown member still focuses that member, as today.
- [x] Test first: the last send while a Finder window is parked in another workspace yields the same desktop-focus effect, and no parked window ends up focused or switched to (reducer, plus an Engine test with the fake window system).
- [x] `scripts/smoke.sh prompts` checks, after the last send and after a switch to an empty workspace, that the window holding the keyboard (the front app's focused window) is not a parked one, or that no window holds it.
- [ ] Manual check after install: `scripts/smoke.sh prompts` passes with a Finder window parked in workspace 2.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-21, branch `issue/16-the-keyboard-never-stays-with-a-parked-window`: a switch to a workspace with no shown member and the last send now end in one `focusDesktop` effect, which focuses Finder's desktop through Accessibility before activating Finder, so no parked window takes the keyboard; `scripts/smoke.sh prompts` checks the window holding the keyboard after the last send and an empty switch. Full suite: 449 tests in 54 suites passed (exit=0). Reviews: round 1 CHANGES_REQUESTED (fix round ran), round 2 APPROVED. The manual smoke run after install with a Finder window parked in workspace 2 is still open; multiple displays untested.
- 2026-11-21, smoke on the real Mac (MacBook Air + AW2724HF above, build of main at ed680c5 installed): `scripts/smoke.sh prompts` fails twice in a row: after the last send and after a switch to an empty workspace, the keyboard is with Finder's window parked in workspace 2. A probe shows why: on Finder's desktop AXScrollArea both AXMain and AXFocused read as not settable, the writes return success, and Finder's focused and main window stay the parked one, so `activate()` makes it key. After the switch to empty workspace 3 the desk then follows it to workspace 2: one Finder activation sends several `activated` events (the focus notification, then the post-scan one), the first clears `isFinderActivationPending` and a later one, naming the parked window, starts the switch. `scripts/smoke.sh race` (whose AWAY workspace is empty) fails 15 of 20 for the same reason. Multiple displays: not reached.
- 2026-11-21, smoke on the real Mac (MacBook Air + AW2724HF above, main at 7631a67 installed, Issues 19 and 20 in): superseded by Issue 20: koko now activates itself instead of focusing Finder's desktop; `scripts/smoke.sh prompts` passes the keyboard and desk checks and `race` passes 20 of 20 with a Finder window parked in workspace 2. This Issue's manual criterion is left open as a record of the failed approach.
