# 02: Profiles page: list, add, remove and choose the active profile

**What to build:** A new Profiles page in the Settings sidebar where the owner sees every profile, picks the active one, adds a profile and removes one, without the CLI.

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- A new `SettingsWindowModel.Page.profiles`, after Displays in the sidebar, with its own SF Symbol and note.
- A picker for the active profile, listing every profile plus "None". Choosing one is `koko profile use <name>`; "None" leaves no profile active, as removing the active profile does today. If the core has no way to clear the active profile without removing it, say so in discovery and leave "None" out rather than adding a new command.
- A list of the profiles in the order added, each with the number of slot rules it has. An "Add profile" button asks for a name; a "Remove" action on each row asks for confirmation first, naming what goes with the profile: its slot rules, its monitor preferences and its saved arrangements.
- Every change goes through `CommandResolver.resolveProfileChange` and the Engine's `profileReply` path (or one Engine method both share), so the settings file and the core change exactly as with `koko profile`. A refusal (a duplicate or blank name) is shown next to the control with the CLI's text.
- The slot rules section moves from the Displays page to this page, read-only for now (Issue 03 makes it editable).
- The page follows the state live: a profile the displays choose, or a `koko profile use` from a terminal, updates the picker.

- [ ] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: the Profiles page is listed after Displays; the model gives each profile with its rule count and the active one.
- [ ] Test first, in `Tests/KokoPlatformTests`: the Engine method the picker calls makes `pessoal` active and writes `activeProfile` to the real `settings.json`, as `koko profile use pessoal` does.
- [ ] Test first: adding a profile through the window's Engine method writes it to `settings.json`; adding a duplicate name is refused with the CLI's text and writes nothing.
- [ ] Test first: removing a profile through the window's Engine method removes it from `settings.json` and leaves no profile active when it was the active one.
- [ ] The slot rules section is on the Profiles page and no longer on Displays.
- [ ] The confirmation and the live update are hand-checked (`docs/manual-checks.md`).
- [ ] `docs/spec/` (the Settings window's section) updated.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-28: opened from the settings-profiles-ui spec (`.scratch/settings-profiles-ui/spec.md`).
