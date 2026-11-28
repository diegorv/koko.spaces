# 06: The active profile and "Save arrangement" in the status menu

**What to build:** The koko status menu shows the active profile and offers "Save arrangement", so the most common action after arranging the desk needs neither the Settings window nor the CLI.

**Blocked by:** 05

**Status:** ready-for-agent

**Notes:**

- A disabled line in the status menu names the active profile and the connected combination, such as `Profile: pessoal (built-in,externo 01)`, or `No active profile`.
- "Save arrangement" runs the same Engine method as Issue 05's Save button. When the combination already has a saved arrangement it is titled "Replace saved arrangement" instead of asking for confirmation, since a menu has no room for a dialog. With no active profile it is disabled.
- The outcome (saved, or the refusal's text) is announced on the HUD, as other menu actions are.
- "Profiles…" opens the Settings window on the Profiles page, as the unavailable hotkeys row opens Hotkeys (`SettingsNavigation`).
- The status menu has its own model (a sibling of `SettingsWindowModel`); its tests go there.

- [ ] Test first, in the status menu model's tests: with `pessoal` active on `built-in,externo 01` and nothing saved, the menu shows the profile line and "Save arrangement"; with one saved, "Replace saved arrangement"; with no active profile, `No active profile` and the item disabled.
- [ ] Test first, in `Tests/KokoPlatformTests`: the menu item's action saves the arrangement as Issue 05's button does and announces it on the HUD.
- [ ] The menu and "Profiles…" are hand-checked (`docs/manual-checks.md`).
- [ ] `docs/spec/` (the status menu's section) updated.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-28: opened from the settings-profiles-ui spec (`.scratch/settings-profiles-ui/spec.md`).
