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
- Removing a profile deletes its saved arrangements (the owner's decision on Issue 02's open question). Today `koko profile remove` keeps them in the state under the profile's name (`displayProfilesChanged` in `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift` only replaces the profiles), and they apply again if a profile of that name is added. The change is in the core, so the CLI and the window delete them alike. Then the remove alert's text (`SettingsWindowModel.removeProfileDetail`) says they are removed, and `docs/spec/menu-bar-and-login.md`, the `koko profile remove` section of `docs/spec/cli.md` and `docs/spec/displays.md` say so too. Manual check 13 in `docs/manual-checks.md` quotes the alert, so update it as well.

- [ ] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: with `pessoal` active on `built-in,externo 01` and nothing saved, the section shows the combination, "Not saved", Save enabled and Apply and Remove disabled; with one saved, "Saved" and all three enabled.
- [ ] Test first: the list gives one row per saved combination of the active profile only.
- [ ] Test first, in `Tests/KokoPlatformTests`: saving through the window's Engine method stores the same saved arrangement in `state.json` as `koko arrangement save`; removing it forgets it.
- [ ] Test first: saving with no active profile is refused with the CLI's text and saves nothing.
- [ ] Test first, in the core: removing a profile with saved arrangements deletes them from the state; adding a profile of the same name afterwards finds none, and another profile's saved arrangements stay.
- [ ] Test first: the remove profile alert's text says its saved arrangements are removed.
- [ ] The confirmations, Apply and the live combination are hand-checked (`docs/manual-checks.md`), with the lid open and closed.
- [ ] `docs/spec/` (the Settings window's section) updated.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-28: opened from the settings-profiles-ui spec (`.scratch/settings-profiles-ui/spec.md`).
- 2026-11-28: the owner answered Issue 02's open question: removing a profile should delete its saved arrangements. That change is in this Issue (see Notes).
