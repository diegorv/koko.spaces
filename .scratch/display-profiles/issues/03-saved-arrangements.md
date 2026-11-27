# 03: Saved arrangements per profile and monitor combination

**What to build:** The owner saves the current desk for the active profile and the current monitor combination: which workspace each slot shows, and the layout of each workspace (zones and window placements). When the same combination comes back in the same profile, koko applies exactly what was saved. A combination with no saved arrangement keeps what is on screen and says so on the HUD.

**Blocked by:** 01

**Status:** ready-for-agent

**Notes:**

- Key: (profile, sorted slots of the connected monitors, with the lid state). The lid state is the built-in panel being connected or not. An unclassified monitor is keyed by its UUID, as in Issue 01.
- The arrangement stores, per slot: the workspace shown. Per workspace: the zones and placements for that combination (the existing per-combination arrangement, now keyed by slot instead of UUID).
- Nothing is copied from another combination. Nothing is remembered without `save`. A saved arrangement is replaced only by another `save`.
- Applying: a switch of each monitor to its saved workspace, then the saved layout. This goes through the same switch and layout code as today; no new placement rules.
- A workspace in a saved arrangement that no longer exists (deleted since) is skipped on apply and reported on the HUD.
- CLI: `koko arrangement save` (for the active profile and combination), `koko arrangement apply [<combination>]`, `koko arrangement list`, `koko arrangement remove`. `koko state` shows whether the current combination has a saved arrangement.
- A combination with no saved arrangement: nothing moves; the HUD says "combinação nova, sem arranjo salvo". The new-monitor rule (workspace for a monitor that just arrived) is in Issue 04.

- [ ] Test first, in `Tests/KokoCoreTests`: saving with the built-in panel and the Dell stores each slot's workspace and each workspace's layout under that key.
- [ ] Test first: after the Dell is unplugged and replugged, the same combination applies the saved workspaces and layouts exactly, and nothing from another combination leaks in.
- [ ] Test first: a combination with no saved arrangement moves no window, and the HUD announcement is shown once.
- [ ] Test first: the same combination in another profile has its own saved arrangement, and saving in one does not change the other.
- [ ] Test first: a saved workspace that was deleted is skipped on apply and reported.
- [ ] Test first, in `Tests/KokoPlatformTests`: `koko arrangement save|apply|list|remove` round-trip through the CLI; `save` on an empty desk is refused as a usage error.
- [ ] Specs, the glossary (arrangement, combination) and the skill updated.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-27: opened from the display-profiles spec (`.scratch/display-profiles/spec.md`).
