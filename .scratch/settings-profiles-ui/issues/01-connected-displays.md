# 01: Connected displays on the Displays page

**What to build:** The Displays page lists every connected display, so the owner can see how koko names each one without `koko state`.

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- A "Connected displays" section, first on the Displays page, one row per display in reading order (the order of `koko state`'s `displays`): the display's name, its slot in the active profile (`built-in`, a rule's slot such as `externo 01`, or `unclassified`), and whether it is the main display.
- The UUID is shown on each external display's row with a button that copies it, since `koko display-rule add-uuid` takes it. The built-in panel has no copy button: its slot never comes from a rule.
- With no active profile, external displays show `unclassified` and the section footer says `koko profile use <name>` chooses one (reuse `noActiveProfileTitle` wording where it fits).
- The rows come from the Engine's state, so plugging in or unplugging a monitor, or closing the lid, updates the list while the window is open.
- Read-only here. Issue 03 adds the button that names a display.

- [ ] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: on fixture A with `pessoal` active and a rule naming the AW2724HF `externo 01`, the model gives two rows in reading order, the AW2724HF as `externo 01` and main, the MacBook panel as `built-in`.
- [ ] Test first: with no active profile, the external display's slot is `unclassified` and the footer names `koko profile use`.
- [ ] Test first: an unclassified display's row carries its UUID; the built-in panel's carries none.
- [ ] The section updates when the displays change while the window is open (by hand, in `docs/manual-checks.md`).
- [ ] `docs/spec/` (the Settings window's section) updated.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-28: opened from the settings-profiles-ui spec (`.scratch/settings-profiles-ui/spec.md`).
