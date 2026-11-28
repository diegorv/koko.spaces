# 05: Saved arrangements on the Profiles page: save, apply, remove

**What to build:** A "Saved arrangements" section on the Profiles page shows the connected combination, whether it has a saved arrangement in the active profile, and buttons to save, apply and remove it, plus the list of everything saved.

**Blocked by:** 02

**Status:** ready-for-agent

**Notes:**

- The top of the section names the connected combination (such as `built-in,externo 01`, or `externo 01` with the lid closed) and says "Saved" or "Not saved", as `koko state`'s `arrangement` does.
- "Save current arrangement" is `koko arrangement save`; when the combination already has one, it asks for confirmation first, since the save replaces it. "Apply" is `koko arrangement apply` and is enabled only when the connected combination has one. "Remove" is `koko arrangement remove` and asks for confirmation.
- Below, the list of saved arrangements of the active profile, one row per combination, from the same listing as `koko arrangement list`, each with "Remove". Applying one that is not connected is not offered, as the CLI refuses it.
- Every action goes through `CommandResolver.resolveArrangement` and the Engine's arrangement path, so a refusal (no active profile, a desk with no window) is shown in place with the CLI's text.
- With no active profile the section says `koko profile use <name>` or the picker above chooses one, and its buttons are disabled.
- The section follows the state live: closing the lid or plugging in a monitor changes the combination shown.
- Apply moves windows exactly as `koko arrangement apply` does; this Issue changes nothing on the desk, so it has no `E2E:` line.

- [ ] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: with `pessoal` active on `built-in,externo 01` and nothing saved, the section shows the combination, "Not saved", Save enabled and Apply and Remove disabled; with one saved, "Saved" and all three enabled.
- [ ] Test first: the list gives one row per saved combination of the active profile only.
- [ ] Test first, in `Tests/KokoPlatformTests`: saving through the window's Engine method stores the same saved arrangement in `state.json` as `koko arrangement save`; removing it forgets it.
- [ ] Test first: saving with no active profile is refused with the CLI's text and saves nothing.
- [ ] The confirmations, Apply and the live combination are hand-checked (`docs/manual-checks.md`), with the lid open and closed.
- [ ] `docs/spec/` (the Settings window's section) updated.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-28: opened from the settings-profiles-ui spec (`.scratch/settings-profiles-ui/spec.md`).
