# 04: Monitor preferences per profile, by slot

**What to build:** A workspace's preferred monitor is a slot of the active profile (`koko prefer <ws> <slot>`), not a display key. It decides which workspace a monitor that has just arrived gets, when no saved arrangement covers that combination.

**Blocked by:** 01

**Status:** ready-for-agent

**Notes:**

- Storage: `preferredDisplays` moves into the profile, keyed by workspace number, valued by slot. The existing `koko prefer` keys are migrated to slots only where a rule of the profile names that monitor; the others are dropped with a line in the Comments of the build's result.
- Reading the preference: only when a monitor arrives and the combination has no saved arrangement (Issue 03). Pick the lowest-numbered hidden workspace whose preference is that slot; else the lowest-numbered hidden empty one; else a new one. A workspace another monitor shows is never picked.
- Nothing else reads it in this Issue. Steering of switches is Issue 11 of `cli-agent-session-gaps`, which is not in this ledger.
- `koko prefer <ws> --clear` removes the preference. `koko rules` and `koko state` show the slot, or `none`.
- Settings: the Displays page shows the slot of each workspace's preference. Editing it in Settings is optional here.

- [ ] Test first, in `Tests/KokoCoreTests`: a monitor with slot `externo 01` arrives with no arrangement; the hidden workspace preferring `externo 01` is shown on it, not the lowest-numbered empty one.
- [ ] Test first: with no workspace preferring the slot, the lowest-numbered hidden empty workspace is used; with none, a new one.
- [ ] Test first: a workspace another monitor shows is never taken, even when it prefers the new slot.
- [ ] Test first: a combination with a saved arrangement ignores the preference (the saved arrangement decides).
- [ ] Test first: switching profiles reads that profile's preferences only.
- [ ] Test first, in `Tests/KokoPlatformTests`: `koko prefer <ws> <slot>` and `--clear` round-trip; an unknown slot is a usage error.
- [ ] Specs, the glossary and the skill updated.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-27: opened from the display-profiles spec (`.scratch/display-profiles/spec.md`).
