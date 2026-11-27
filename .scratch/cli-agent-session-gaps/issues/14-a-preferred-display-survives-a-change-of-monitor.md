# 14: A preferred display survives a change of monitor

**What to build:** A workspace's preferred display is stored as a display key, `<CoreGraphics UUID>#<index>` (`docs/spec/displays.md:11`, `:71`). On 2026-11-27 the owner unplugged their Dell, moved desks and plugged in another Dell. The new monitor has another UUID (`C9E1608B…` where the old one was `54E9D74A…`), so koko treated it as a display it had never seen:

- The three preferred displays (workspaces 2, 3 and 4) still named the old key, which is no longer connected. They are ignored, silently, and `koko rules` keeps printing the dead key.
- The event log shows the reassignment at the display change: `shown [MacBook:id4, old Dell:id2] -> [MacBook:id2, new Dell:id4]`. The two displays exchanged workspaces: the MacBook went from the Spotify workspace to the Herdr and GitHub Desktop one, and the new Dell took Spotify. The owner expected each workspace to go back to its preferred monitor.
- Every move of desk or monitor therefore needs `koko prefer` run again for each workspace.

The owner's intent is a role, not a device: "this workspace belongs on the external monitor" or "on the laptop". Decide how a preference should name a display so it survives a monitor swap, and how koko treats a preference whose display is gone.

**Files:** Sources/KokoCore/Settings/UserSettings.swift, Sources/KokoCore/Displays/DisplayID.swift, Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift, Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift, Sources/KokoCore/Command/CommandResolver.swift, docs/spec/displays.md, docs/adr/0011-a-workspace-may-prefer-a-display.md, GLOSSARY.md, skills/koko/SKILL.md

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- Blocked by: none (related: 05 shows preferences in `koko state`; 11 would make them steer switches).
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

- A preference names a role (built-in, external, main) instead of a display key, and resolves to a connected display at use time.
- The Mac's own panel is always `built-in`; every other display is `external`. There may be zero, one or several externals.
- `main` is the display that carries the menu bar at that moment, so it follows the arrangement (A or B, `displays.md:203`).
- With several externals connected, `external` resolves to the one that is main; when no external is main (the MacBook carries the menu bar), the leftmost external. The leftmost fallback is assumed, not asked.
- A role with no connected display (for example `external` with only the MacBook) is inactive: ignored, and `koko rules` and `koko state` say it is inactive.
- No rewriting of a preference when a monitor changes: a role does not name a device.
- The crossing of workspaces at a display change is a bug of its own. Reproduce it first; if the cause needs a decision, set `needs-info` and name it.
- Switches steered by a preference are Issue 11's. This Issue ships first, and Issue 11 reads the role.

**Triage findings, 2026-11-27:**

- Today's code reads a preference only as a display key (`WorkspaceState+DisplayAssignment.swift:66-75`, `+AppRules.swift`). A monitor with a new UUID has no `returning` entry (keyed by `DisplayID`), so the replug gives it the lowest empty hidden workspace through the fill rule; the old key in `preferredDisplays` matches nothing and is ignored with no sign.
- The core does not know which display is built-in: `Display` has `isMain` and `name` only. Reading it needs `CGDisplayIsBuiltin` in `LiveDisplayProvider`, as an observed field that is not saved (like `name`).
- The exact steps that crossed the two workspaces are not traced. The local event log (`koko log`) held 30 lines on 2026-11-27 and no display change; events `#2600` and `#2602` were not in it.
- In that log the Dell is `54E9D74A…#0`, the key this Issue calls the old one, so which unit is "new" is not confirmed.

**Questions that were asked:**

1. Should a preference name a role (main, built-in, external) or stay a device key?
2. With a new monitor and the old one gone, should koko rewrite the preference to the new display on its own, ask, or leave it dead?
3. Should the crossing of the two workspaces at the display change be treated as a bug of its own?
4. With several externals, which one is `external`? What does `main` mean when the menu bar moves? (asked in triage; see Owner decisions)

- [ ] Test first, with a core display model: a preference `external` resolves to the one external display on fixture A, and a workspace that prefers it opens there after a replug with a different UUID.
- [ ] Test first: with two externals, `external` is the main one when an external is main, else the leftmost; `built-in` is always the Mac's panel; `main` follows the menu bar when the arrangement changes.
- [ ] Test first: a role with no connected display is inactive, nothing moves because of it, and `koko rules` / `koko state` mark it inactive.
- [ ] Test first: the crossing. Unplug the Dell, plug another with a new UUID, and assert no workspace with members is shown on a display that did not hold it, unless a preference names that display. If it cannot be reproduced, say what was tried.
- [ ] Existing preferences saved as display keys keep working (a key that is connected still resolves), or are migrated to a role; say which in the Comments.
- [ ] `koko prefer` accepts `built-in`, `external` and `main` as the display; `koko rules`, `koko state` and the Settings Displays page show the role.
- [ ] ADR-0011, the glossary, `displays.md`, `cli.md` and the skill updated.
- [ ] The typecheck check and the full suite pass.

**Questions that were asked:**

1. Should a preference name a role (main, built-in, external) or stay a device key?
2. With a new monitor and the old one gone, should koko rewrite the preference to the new display on its own, ask, or leave it dead?
3. Should the crossing of the two workspaces at the display change be treated as a bug of its own?

- [ ] Triage: trace how the display change assigned `id2` to the MacBook and `id4` to the new display (events `#2600`, `#2602`), and write the cause here.
- [ ] Triage: the owner's answers to the questions above, then test-first criteria and a status.

## Comments

- 2026-11-27: opened from a question the owner asked after changing desks: "os workspaces nao deveriam ter voltado para as preferencias dos monitores?".
- 2026-11-27: the owner answered the open questions in a survey (see Owner decisions). Status set to `needs-triage`.
- 2026-11-27: triage with the owner: the roles, the several-externals rule and the inactive role are decided (see Owner decisions). Status set to `ready-for-agent`.
