# 02: Automatic profile choice, keeping the last profile when ambiguous

**What to build:** koko chooses the active profile by itself when the monitors change. The profile whose rules match a connected monitor wins. If no profile matches, or more than one does, the last active profile stays. A change of profile is announced on the HUD, and `koko profile use` still works and stays until the next change.

**Blocked by:** 01

**Status:** ready-for-agent

**Notes:**

- "Matches" means: at least one connected monitor is classified by one of the profile's rules. The built-in panel is not a match on its own, so the MacBook alone keeps the last profile.
- "More than one matches" (the portable monitor is in both profiles' rules) keeps the last profile. Do not pick by order.
- The last active profile is saved in `settings.json` so a relaunch keeps it.
- A profile change is a display-change observation for the core: it re-classifies the monitors, and the arrangement lookup (Issue 03) runs after it.
- Announce the change on the HUD with the profile name and the matching monitor, for example "perfil: trabalho (DELL P2725HE)".

- [ ] Test first, in `Tests/KokoCoreTests`: with the Dell connected and rules in `trabalho`, the active profile becomes `trabalho`; with the LG connected, `casa`.
- [ ] Test first: with only the built-in panel, the last active profile stays.
- [ ] Test first: with the portable monitor connected and both profiles matching it, the last active profile stays.
- [ ] Test first: a relaunch restores the last active profile from `settings.json`.
- [ ] Test first: a profile change produces one HUD announcement, and no announcement when the profile stays the same.
- [ ] Test first: `koko profile use` sets the profile until the next change, and the next change follows the rules again.
- [ ] Specs and the skill updated.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-27: opened from the display-profiles spec (`.scratch/display-profiles/spec.md`).
