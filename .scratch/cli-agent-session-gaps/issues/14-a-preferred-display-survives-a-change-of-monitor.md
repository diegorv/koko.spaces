# 14: A preferred display survives a change of monitor

**What to build:** A workspace's preferred display is stored as a display key, `<CoreGraphics UUID>#<index>` (`docs/spec/displays.md:11`, `:71`). On 2026-11-27 the owner unplugged their Dell, moved desks and plugged in another Dell. The new monitor has another UUID (`C9E1608B…` where the old one was `54E9D74A…`), so koko treated it as a display it had never seen:

- The three preferred displays (workspaces 2, 3 and 4) still named the old key, which is no longer connected. They are ignored, silently, and `koko rules` keeps printing the dead key.
- The event log shows the reassignment at the display change: `shown [MacBook:id4, old Dell:id2] -> [MacBook:id2, new Dell:id4]`. The two displays exchanged workspaces: the MacBook went from the Spotify workspace to the Herdr and GitHub Desktop one, and the new Dell took Spotify. The owner expected each workspace to go back to its preferred monitor.
- Every move of desk or monitor therefore needs `koko prefer` run again for each workspace.

The owner's intent is a role, not a device: "this workspace belongs on the external monitor" or "on the laptop". Decide how a preference should name a display so it survives a monitor swap, and how koko treats a preference whose display is gone.

**Files:** Sources/KokoCore/Settings/UserSettings.swift, Sources/KokoCore/Displays/DisplayID.swift, Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift, Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift, Sources/KokoCore/Command/CommandResolver.swift, docs/spec/displays.md, docs/adr/0011-a-workspace-may-prefer-a-display.md, GLOSSARY.md, skills/koko/SKILL.md

**Blocked by:** none

**Status:** needs-triage

**Notes:**

- Blocked by: none (related: 06 shows preferences in `koko state`; 11 would make them steer switches).
- Observed on the owner's Mac on 2026-11-27, from `koko state`, `koko rules` and the `events` log of that run. Not reproduced and not yet traced in the code. The reassignment rule that exchanged the two workspaces has not been read: triage starts there.
- Not confirmed: that the new Dell is a different unit. That follows only from the UUID being different.
- Ideas to weigh, none chosen:
  - **A role instead of a key.** A preference names "main", "built-in" or "external". It resolves to a connected display at use time. Open: how to pick among two external displays, and what "main" means when the owner changes the menu-bar display (arrangement A and B, `displays.md:203`).
  - **Learn the replacement.** When a preferred display disappears and exactly one unknown display of the same name or size class appears, offer to rewrite the key, or rewrite it and say so in the HUD.
  - **Tell the owner.** At minimum, `koko rules` and `koko state` mark a preference whose display is not connected, so a client does not trust it. Today nothing says it is dead.
  - **Keep the key,** and document that a new monitor needs new `prefer` calls.
- Also decide what the display change should do with the workspaces when no preference matches. Today it crossed them over; the spec's replug rule gives a display "its returning workspace" only for a display it knew (`displays.md:194`).
- A new e2e scenario is not part of this Issue. The hand checks of unplug and replug are listed as out of scope in `.scratch/real-e2e/spec.md` (decision 17).

**Owner decisions, 2026-11-27:**

- A preference names a role (built-in, external, main) instead of a display key, and resolves to a connected display at use time. Still open for triage: which of two external displays, and what "main" means when the menu-bar display changes.
- The triage still starts by reading the rule that crossed the two workspaces at the display change.

**Questions that were asked:**

1. Should a preference name a role (main, built-in, external) or stay a device key?
2. With a new monitor and the old one gone, should koko rewrite the preference to the new display on its own, ask, or leave it dead?
3. Should the crossing of the two workspaces at the display change be treated as a bug of its own?

- [ ] Triage: trace how the display change assigned `id2` to the MacBook and `id4` to the new display (events `#2600`, `#2602`), and write the cause here.
- [ ] Triage: the owner's answers to the questions above, then test-first criteria and a status.

## Comments

- 2026-11-27: opened from a question the owner asked after changing desks: "os workspaces nao deveriam ter voltado para as preferencias dos monitores?".
- 2026-11-27: the owner answered the open questions in a survey (see Owner decisions). Status set to `needs-triage`.
