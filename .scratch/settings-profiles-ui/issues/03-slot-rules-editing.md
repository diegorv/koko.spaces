# 03: Slot rules editing, with "Name this display" from a connected display

**What to build:** The owner names a monitor from the Settings window: a connected display that is unclassified gets a "Name this display" button, and the active profile's slot rules can be added and removed on the Profiles page.

**Blocked by:** 01, 02

**Status:** ready-for-agent

**Notes:**

- On the Displays page (Issue 01's rows), an external display that is `unclassified` in the active profile shows "Name this display". It asks for a slot name, suggesting the next free `externo NN`, and whether to match by the display's name or its UUID (name by default, as `--name <display name>`). It adds the rule to the active profile, as `koko display-rule add`.
- With no active profile the button is disabled, with the reason as its help text.
- On the Profiles page, each rule of the active profile shows its slot and its match (name text or UUIDs), with "Remove" (as `koko display-rule remove`). An "Add rule" button takes a slot and a name text or a UUID.
- Every change goes through `CommandResolver.resolveProfileChange` (`addRule`, `removeRule`) and the `profileReply` path. A refusal (a duplicate slot, a blank match, an unreadable UUID) is shown in place with the CLI's text.
- A rule change reclassifies the displays at once, as the CLI does; no window moves. Issue 01's rows show the new slot.

- [ ] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: on fixture A with `pessoal` active and no rules, the AW2724HF's row offers "Name this display" with `externo 01` suggested; with a rule for it, the row offers nothing.
- [ ] Test first: with no active profile, the action is disabled with its reason.
- [ ] Test first, in `Tests/KokoPlatformTests`: naming the AW2724HF `externo 01` by name through the window's Engine method writes the same rule to `settings.json` as `koko display-rule add pessoal "externo 01" --name AW2724HF`, and the display's slot becomes `externo 01`.
- [ ] Test first: removing a rule through the window's Engine method removes it from `settings.json` and the display becomes `unclassified`.
- [ ] Test first: a duplicate slot is refused with the CLI's text and writes nothing.
- [ ] The dialog and the reclassification on screen are hand-checked (`docs/manual-checks.md`).
- [ ] `docs/spec/` (the Settings window's section) updated.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-28: opened from the settings-profiles-ui spec (`.scratch/settings-profiles-ui/spec.md`).
