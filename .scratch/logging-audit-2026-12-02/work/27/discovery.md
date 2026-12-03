# 27 discovery: variants, arrangements, profiles, the desk view, and what the JSON files hold

No `spec.md` in the feature folder; the Issue holds the decisions. Lines at b5214e59 (Issue 09 merged). Repeats `work/24` (pure `EventChangeLines` rows, temp-folder `EventLogFile`, literal e2e fixtures in `changed`); only what differs is below.

## Files that change

- `Sources/KokoPlatform/Engine/EventChangeLines.swift:23-58` (`lines`): after the active-profile row, new rows `workspaceLines`, `variantLines`, `arrangementLines`, `profileListLine`, view and build display.
- `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:12-24` (`readRuntimeState`): `state.json missing` / `state.json loaded: …` at notice, `runtime-state`. `:79` (`startWrite` guard): the skip line.
- `Sources/KokoPlatform/Engine/Engine+Settings.swift:281` (guard): the skip line; `:302` (after `saveSettings`): `settings.json written: …`.
- `Sources/KokoPlatform/Engine/Engine+VariantRecovery.swift:5-30` (`VariantMirrorPersistence`): two flags, one per file, "skip already written".
- `Sources/KokoPlatform/Settings/LiveSettingsFile.swift:44-90` (`load`): `settings.json missing; created from the defaults` and `settings.json loaded: …`.
- Tests: `EventChangeLinesTests`, `LiveSettingsFileTests`, `EngineDispatchTests` (wiring, its `launchedEngine(loggingTo:)` `:68`), `VariantMirrorRecoveryTests` (blocked via the archive failure of `:152`), `e2e/src/fixtures/events.ts` `changed` (the oracle test loops over it).
- `docs/spec/persistence-and-recovery.md:242-263`: one bullet for the new lines, evidence list.

## Plan (tests first, each seen failing)

1. Pure tests for each new row and a "none of these changed" test, then the rows.
2. LiveSettingsFile load tests (missing, loaded with counts, set aside keeps its line), then `load`.
3. Engine wiring: launch with and without a persisted state (the loaded/missing line), a border width change writes `settings.json written: focusBorderWidth=<w>`, a failed save writes none; then the code.
4. Blocked mirror: two skipped writes of each file, one line each at `.error`; then the flags.
5. e2e fixtures, spec bullet, lint.

## Defaults taken (open questions)

- The launch writes no workspace or arrangement line: its `before` is the unlaunched state, so every restored workspace and saved arrangement would read as new; the `state.json loaded` line counts them.
- Indexes from 0 (active variant, profile), as `EventLogLine` writes a variant's index.
- Arrangement lines in order of profile name, then combination; `workspaces <w>` counts the entry's workspaces after the event (before it, for a removal). Private part `<profile>: <combination>`.
- Profiles `changed`: a profile kept by name whose rules or preferred displays differ. Private `added <names>; removed <names>; changed <names>`, `none` for an empty group.
- `variant definitions <v>`: every definition across numbers; `templates <t>`: `settings.templates.count`; `hotkeys default` when equal to `HotkeySettings()` after the unusable-hotkeys fallback.
- A set-aside settings.json keeps its `settings unreadable, set aside` line and writes no loaded line.
- `settings.json written:` fields in `SettingsField` declaration order; Double values as Swift prints them (`6.0`).
- Skip reason `blocked` when `mirrors.blocked`, else `unsettled` (`settleUncertainMirror()` returned false).

## Risks

- A display profile rename is a removal plus an addition (profiles are keyed by name).
- Not read on two displays (arrangements keyed by combination, build display).
