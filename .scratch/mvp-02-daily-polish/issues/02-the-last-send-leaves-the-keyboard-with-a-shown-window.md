# 02: The last send leaves the keyboard with a shown window

**What to build:** After sending the front window to another workspace, the keyboard must never stay with a parked window. Sending already focuses the active workspace's next shown member; when none is left, nothing is focused and the sent window, now parked and invisible, keeps the keyboard (found by `scripts/smoke.sh prompts` on 2026-11-20). When no shown member is left, focus Finder (the desktop) instead.

**Blocked by:** none

**Status:** resolved

**Notes:**

- `sendFrontWindow(toNumber:)` returns the park plus `focusShownMember(ofWorkspaceAt:preferring:)`, which returns nothing when the workspace has no shown member. The new case is that empty result only.
- Finder is the natural target: activating it gives the desktop, never a parked window. A new effect (activate an app by bundle id) is needed; the Engine carries it out through `NSRunningApplication`/`NSWorkspace`, off the main thread like other effects.
- Show all is not involved: a send during show all keeps the window shown (existing behaviour).

- [x] Test first (SW-20): a reducer test where the active workspace's only shown member is sent away yields the park and an effect that activates Finder; with another shown member left it still focuses that member, as today.
- [x] The Engine carries out the new effect.
- [x] After install, the focus check in `scripts/smoke.sh prompts` passes.
- [x] The typecheck check and the full suite pass.
- 2026-11-21, smoke on the real Mac (MacBook Air + AW2724HF above, build of main at ed680c5 installed): `scripts/smoke.sh prompts`: after the last send the front app is Finder and the desk stays on workspace 1, but the keyboard is with Finder's window parked in workspace 2 (`ax focused` names it), so the focus check fails. See Issue 16.
- 2026-11-21, smoke on the real Mac (MacBook Air + AW2724HF above, main at 7631a67 installed, Issues 19 and 20 in): `scripts/smoke.sh prompts`: after the last send koko is in front with no focused window, so no window holds the keyboard, and the desk stays on workspace 1 (through Issue 20's change).
