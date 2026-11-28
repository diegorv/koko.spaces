# 04: A preferred-slot picker for each workspace

**What to build:** On the Displays page, each workspace's preferred slot becomes a picker instead of read-only text, so the owner sets it without `koko prefer`.

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- One row per workspace number, as today, with a picker listing "None" and every slot `koko prefer` accepts in the active profile: `built-in`, each of its rules' slots, and each connected display's slot from `koko rules`.
- Choosing a slot is `koko prefer <ws> <slot>`; choosing "None" is `koko prefer <ws> --clear`. Both go through `CommandResolver.resolvePrefer` and the `profileReply` path. A refusal is shown in place with the CLI's text.
- With no active profile the pickers are disabled and the footer says why, as `koko prefer` refuses then.
- A preference is kept per profile, so changing the active profile changes what the pickers show.
- The page note stays as it is: it already says when the preference is read.

- [ ] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: with `pessoal` active and a rule for `externo 01`, each workspace row offers None, `built-in` and `externo 01`, and shows the stored preference.
- [ ] Test first: with no active profile, the rows are disabled with their reason.
- [ ] Test first, in `Tests/KokoPlatformTests`: setting workspace 3 to `externo 01` through the window's Engine method writes `{"3": "externo 01"}` into `pessoal`'s `preferredDisplays` in `settings.json`, as `koko prefer 3 "externo 01"` does; "None" removes it.
- [ ] The picker is hand-checked (`docs/manual-checks.md`).
- [ ] `docs/spec/` (the Settings window's section) updated.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-28: opened from the settings-profiles-ui spec (`.scratch/settings-profiles-ui/spec.md`).
