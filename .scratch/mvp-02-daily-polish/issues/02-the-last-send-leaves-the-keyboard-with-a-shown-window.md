# 02: The last send leaves the keyboard with a shown window

**What to build:** After sending the front window to another workspace, the keyboard must never stay with a parked window. Sending already focuses the active workspace's next shown member; when none is left, nothing is focused and the sent window, now parked and invisible, keeps the keyboard (found by `scripts/smoke.sh prompts` on 2026-11-20). When no shown member is left, focus Finder (the desktop) instead.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

**Notes:**

- `sendFrontWindow(toNumber:)` returns the park plus `focusShownMember(ofWorkspaceAt:preferring:)`, which returns nothing when the workspace has no shown member. The new case is that empty result only.
- Finder is the natural target: activating it gives the desktop, never a parked window. A new effect (activate an app by bundle id) is needed; the Engine carries it out through `NSRunningApplication`/`NSWorkspace`, off the main thread like other effects.
- Show all is not involved: a send during show all keeps the window shown (existing behaviour).

- [ ] Test first (SW-20): a reducer test where the active workspace's only shown member is sent away yields the park and an effect that activates Finder; with another shown member left it still focuses that member, as today.
- [ ] The Engine carries out the new effect.
- [ ] After install, the focus check in `scripts/smoke.sh prompts` passes.
- [ ] The typecheck check and the full suite pass.
