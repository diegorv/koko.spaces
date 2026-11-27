# 01: Profiles and slot rules: identity by slot

**What to build:** A named profile holds slot rules. A rule names a slot and matches a monitor by `name contains <text>` or by a UUID in a list. The core classifies each connected monitor with the active profile's rules and identifies it by its slot (with `#<index>` when two monitors match the same rule). The built-in panel is always `built-in`. An unclassified monitor keeps its UUID key.

The active profile is set by hand in this Issue (`koko profile use <name>`); automatic choice is Issue 02. A new profile starts with no rules, and with no rules every monitor is unclassified, so an existing setup behaves as it does today.

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- Settings: `profiles` in `settings.json`, each with `name`, `rules` and empty slots for later Issues. Rule order is the creation order, used as the tie-break.
- `Display.name` (`Sources/KokoCore/Displays/Display.swift`) is optional and may be empty on the first observation. A monitor whose name is not known yet matches only UUID rules, and is unclassified until a later observation brings the name. Do not guess the name.
- `DisplayID` keeps the UUID and the position index as it is. Slots are a layer on top, used for everything the owner sees and for keys in the profile.
- CLI: `koko profile list|add <name>|remove <name>|use <name>`, and `koko display-rule add <profile> <slot> --name <text>|--uuid <uuid>`, `remove`, `list`, and `add-uuid <profile> <slot> <uuid>`. `koko state` and `koko rules` print each monitor's slot, or `unclassified` with its UUID, so the owner can copy a UUID from there.
- Settings: the Displays page lists the active profile's rules. Adding a rule in Settings is optional for this Issue; the CLI is enough.
- Changing rules re-classifies connected monitors. A monitor whose slot changes is a display change for the core (it does not move windows by itself).

- [ ] Test first, in `Tests/KokoCoreTests`: a monitor named "DELL P2725HE" matches a rule `name contains "DELL"` and gets slot `externo 01`; the built-in panel is `built-in` whatever its name.
- [ ] Test first: a monitor whose UUID is in a rule's list matches it even when its name matches another rule, and the UUID rule wins.
- [ ] Test first: two monitors matching the same rule get `externo 01#0` and `externo 01#1` by position, and a monitor with no name matches only UUID rules.
- [ ] Test first: the same display matches different slots in two profiles (DELL = `externo 01` in `trabalho`, `externo 03` in a profile that says so), and the active profile decides.
- [ ] Test first, in `Tests/KokoPlatformTests`: `koko profile` and `koko display-rule` round-trip through the CLI, and an unknown profile or slot is a usage error.
- [ ] `koko state` and `koko rules` show each monitor's slot or `unclassified` with its UUID.
- [ ] Specs (`docs/spec/displays.md`, `docs/spec/cli.md`), the glossary (slot, profile) and the skill updated.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-27: opened from the display-profiles spec (`.scratch/display-profiles/spec.md`).
