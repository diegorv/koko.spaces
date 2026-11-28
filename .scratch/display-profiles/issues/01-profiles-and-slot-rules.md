# 01: Profiles and slot rules: identity by slot

**What to build:** A named profile holds slot rules. A rule names a slot and matches a monitor by `name contains <text>` or by a UUID in a list. The core classifies each connected monitor with the active profile's rules and identifies it by its slot (with `#<index>` when two monitors match the same rule). The built-in panel is always `built-in`. An unclassified monitor keeps its UUID key.

The active profile is set by hand in this Issue (`koko profile use <name>`); automatic choice is Issue 02. A new profile starts with no rules, and with no rules every monitor is unclassified, so an existing setup behaves as it does today.

**Blocked by:** none

**Status:** resolved

**Notes:**

- Settings: `profiles` in `settings.json`, each with `name`, `rules` and empty slots for later Issues. Rule order is the creation order, used as the tie-break.
- `Display.name` (`Sources/KokoCore/Displays/Display.swift`) is optional and may be empty on the first observation. A monitor whose name is not known yet matches only UUID rules, and is unclassified until a later observation brings the name. Do not guess the name.
- `DisplayID` keeps the UUID and the position index as it is. Slots are a layer on top, used for everything the owner sees and for keys in the profile.
- CLI: `koko profile list|add <name>|remove <name>|use <name>`, and `koko display-rule add <profile> <slot> --name <text>|--uuid <uuid>`, `remove`, `list`, and `add-uuid <profile> <slot> <uuid>`. `koko state` and `koko rules` print each monitor's slot, or `unclassified` with its UUID, so the owner can copy a UUID from there.
- Settings: the Displays page lists the active profile's rules. Adding a rule in Settings is optional for this Issue; the CLI is enough.
- Changing rules re-classifies connected monitors. A monitor whose slot changes is a display change for the core (it does not move windows by itself).

- [x] Test first, in `Tests/KokoCoreTests`: a monitor named "DELL P2725HE" matches a rule `name contains "DELL"` and gets slot `externo 01`; the built-in panel is `built-in` whatever its name.
- [x] Test first: a monitor whose UUID is in a rule's list matches it even when its name matches another rule, and the UUID rule wins.
- [x] Test first: two monitors matching the same rule get `externo 01#0` and `externo 01#1` by position, and a monitor with no name matches only UUID rules.
- [x] Test first: the same display matches different slots in two profiles (DELL = `externo 01` in `trabalho`, `externo 03` in a profile that says so), and the active profile decides.
- [x] Test first, in `Tests/KokoPlatformTests`: `koko profile` and `koko display-rule` round-trip through the CLI, and an unknown profile or slot is a usage error.
- [x] `koko state` and `koko rules` show each monitor's slot or `unclassified` with its UUID.
- [x] Specs (`docs/spec/displays.md`, `docs/spec/cli.md`), the glossary (slot, profile) and the skill updated.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-27: opened from the display-profiles spec (`.scratch/display-profiles/spec.md`).

- 2026-11-27, branch `issue/01-profiles-and-slot-rules`: docs(display-profiles): discovery for profiles and slot rules; feat(displays): classify connected displays by the active profile's slot rules; feat(cli): koko profile and koko display-rule edit the settings' display profiles; feat(state): koko state gives each display its slot and UUID, at schema 8; feat(settings): the Displays page lists the active profile's slot rules; docs: slots and profiles in the displays, CLI and koko state specs, glossary and skill; test: profiles reply wire form, dry-run profile edit and the profiles event log line; docs(display-profiles): review of profiles and slot rules; fix: refuse slot rules with no match or a bad UUID, test the launch profiles, document profile errors and keys; docs(display-profiles): re-review of profiles and slot rules. Deliver: Review round 1 (claude, .scratch/display-profiles/work/01/review.md): APPROVED, with 4 minor findings. All 4 are fixed in commit 72702ea5: 1. Fixed (Engine+Launch.swift:38 had no test): added the EngineProfilesTests case "the active profile of the settings gives the displays their slots right after launch". It launches with `trabalho` active and checks engine.state.slots. It fails when `send(profilesEvent)` is removed and passes when it is put back. 2. Fixed (docs/spec/cli.md:42-44): the error column now lists `usage` for profile remove|use, display-rule list and display-rule add|remove|add-uuid. It lists `refused` only for profile add and display-rule add|add-uuid. 3. Fixed (docs/spec/persistence-and-recovery.md:135): the paragraph now covers the `profiles` and `activeProfile` keys: their shape, how a bad or missing value reads, the built-in values, and that both are sent to the core at launch. 4. Fixed (ProfileChange.swift:63): ProfileChange.applied now refuses a rule that has neither non-blank nameContains nor a UUID. It also refuses any UUID that UUID(uuidString:) cannot read, on addRule and on addUUID. ProfileChangeTests has a case for each, and cli.md describes it. The existing duplicate-slot test case now gives its rule name text, because the new check would otherwise refuse that rule before the duplicate check runs. The case still tests the duplicate refusal. No nits were raised. Checks: typecheck (swift build --build-tests && scripts/lint.sh) exit 0. scripts/test-file.sh Tests/KokoCoreTests/ProfileChangeTests.swift exit 0, after failing before the fix. scripts/test-file.sh Tests/KokoPlatformTests/EngineProfilesTests.swift exit 0, after the new test failed with the launch line removed. Not checked: the e2e lanes, since no e2e file changed. Tests: exit=0 at 08aef8b4 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/display-profiles/01-deliver.log). Reviews: round 1: APPROVED (.scratch/display-profiles/work/01/review.md, by claude); round 2: APPROVED (.scratch/display-profiles/work/01/review-2.md, by claude).
