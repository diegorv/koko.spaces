# Display profiles

The owner works in several places with different monitors: at the office, a built-in panel with or without Dell P2725HE monitors, and a portable monitor, with the lid open or closed; at home, LG monitors. Today koko identifies a monitor by its UUID, so every new desk is a new configuration: the layout and the workspace on each monitor do not carry over, and the owner has to set them again.

This spec adds three things: **slots** (a monitor named by a rule, not by its device), **profiles** (a named environment with its own slot rules, monitor preferences and saved arrangements), and **saved arrangements** (the workspace on each monitor and the layout, per profile and monitor combination, applied only when the owner saves it).

## Decisions

Settled with the owner on 2026-11-27.

- **Slots.** A rule names a slot, such as `externo 01`, and matches a monitor by `name contains <text>` or by a UUID in a list. A monitor matching several rules takes the most specific one (UUID over name); among equal rules, the one created first. Two monitors that match the same rule are told apart by position, as `externo 01#0` and `externo 01#1`, the same way koko already tells identical monitors apart.
- **The built-in panel** is always the slot `built-in`, whatever its name. Every other display matches a rule or is unclassified.
- **Unclassified monitors** keep their current identity (the UUID key). Nothing breaks for them.
- **Rules belong to a profile.** In `trabalho`, DELL = `externo 01` and the portable monitor = `externo 02`. In `casa`, LG = `externo 01` and the portable monitor = `externo 02`. A slot means the same thing inside a profile, not across profiles.
- **Profiles** own: their slot rules, their monitor preferences, and their saved arrangements. Workspaces, app rules and everything else stay global.
- **Choosing the profile is automatic.** The profile whose rules match a connected monitor is active. When none matches, or more than one does (the MacBook alone, or the MacBook with the portable monitor when both profiles match it), the last active profile stays. `koko profile use <name>` changes it by hand. The change is announced on the HUD.
- **A saved arrangement** belongs to a (profile, monitor combination) pair. It stores the workspace on each slot and the layout of each workspace (zones and window placements), and it is written when the owner runs `koko arrangement save`, and replaced when koko quits (amended by `.scratch/arrangement-autosave/spec.md`, 2026-11-28: a quit replaces only an arrangement already saved by hand). Applying a saved arrangement uses exactly what was saved. Nothing is copied from another combination, and no combination gets an arrangement the owner never saved.
- **A combination with no saved arrangement keeps what is on screen** and announces it on the HUD ("combinação nova, sem arranjo salvo"). Existing monitors keep their workspaces. A new monitor gets a workspace of its own: the hidden workspace whose preference names its slot, else the lowest hidden empty one, else a new one. The rule for a new monitor is the current rule plus the preference; this is the reading of the owner's "keep what is on screen", to confirm in Issue 04.
- **Monitor preferences** name a slot, not a display key. `koko prefer <ws> <slot>` stores it in the active profile. They decide only the new monitor's workspace (above) and steer a switch (Issue 04's question below).
- **The old preference model is dropped.** Issue 14 (roles `built-in`, `external`, `main`) is `wontfix` and replaced by this spec. Issue 11 (a switch opens a hidden workspace on its preferred display) keeps its decisions, but reads the slot from the active profile.

## Out of scope

- Workspaces, app rules and per-workspace variants stay global. A profile with its own set of workspaces is a later spec.
- A display-change crossing (Issue 14's reproduction) is not reproduced here. If it still happens after slots land, it becomes a bug Issue of its own.
- Automatic memory of the last state of a combination, except at a quit (amended by `.scratch/arrangement-autosave/spec.md`, 2026-11-28): a quit replaces the connected combination's saved arrangement when it has one. A combination the owner never saved is not remembered.
- Copying a layout from a "similar" combination.

## Open for Issue 04

- Whether a switch with no display, from a hotkey or URL, steers to the preferred slot's display (Issue 11). Decided in Issue 11; it reads the profile here.

## Issues

| # | Issue | Blocked by |
|---|---|---|
| 01 | Profiles and slot rules: identity by slot, `koko profile` and `koko display-rule` | none |
| 02 | Automatic profile choice, with the last profile kept when ambiguous | 01 |
| 03 | Saved arrangements per profile and combination: `koko arrangement save`, apply, and the HUD note for a combination with none | 01 |
| 04 | Monitor preferences per profile, by slot: the workspace of a new monitor, and `koko prefer` by slot | 01 |

Issue 11 of `cli-agent-session-gaps` (switch to the preferred display) depends on 04 and is not in this ledger: the ledger format names only numbers of its own feature, so that dependency needs a decision (see the hand-off note in the commit).
