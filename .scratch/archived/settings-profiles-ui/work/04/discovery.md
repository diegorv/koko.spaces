# Issue 04 discovery: a preferred-slot picker for each workspace

Same shape as `work/03` (model projection + view + Engine tests on the real `settings.json` + docs + manual check). What differs: one new Engine method, since `changeProfile` runs only a `ProfileChange` and `koko prefer` resolves with `CommandResolver.resolvePrefer`.

## Files that change

- `Sources/KokoCore/Displays/SlotRule.swift`: new `SlotRule.preferable(rules:displays:)`, the slots `koko prefer` accepts (`built-in`, the rules' slots, then each connected display's slot in reading order not already listed), moved out of `resolvePrefer` (`CommandResolver.swift:898-903`) so the window and the CLI list the same slots; `resolvePrefer` calls it.
- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift`: `WorkspaceDisplayItem` (`:182-196`) gains `preferredSlot: String?` (the stored one; `slot` stays as a computed "None"-or-slot), `slots: [String]` (the picker's choices after None: `preferable`, plus the stored slot when it is not among them) and `disabledReason: String?` (set while no profile is active). New `noActivePreferenceReason`. Built at `:404-407`; init doc (`:359-364`) no longer says read-only.
- `Sources/KokoPlatform/Engine/Engine+Settings.swift`: new `setPreferredSlot(_:for:) async -> String?` beside `changeProfile` (`:116-128`): `profileReply` with `resolvePrefer(workspace: String(number), …)`, returning the refusal's message.
- `Sources/KokoSpaces/SettingsWindowView.swift`: `workspaceDisplaysSection` (`:335-351`) draws a Picker per row (None tagged nil), disabled with the reason as help, the reason in the footer with the hint; `ProfileControl` (`:354-363`) gains `.prefer(Int)` so a refusal shows under the row.
- Tests: `Tests/KokoCoreTests/SettingsWindowModelTests.swift` (the two model criteria); `Tests/KokoPlatformTests/EngineProfilesTests.swift` (set 3 to `externo 01` equals `koko prefer 3 "externo 01"` on disk; None removes it; a refusal has the CLI's text). Existing `resolvePrefer` tests in `EngineProfilesTests` and CommandResolver tests cover the moved list.
- Docs: `docs/spec/menu-bar-and-login.md` (Displays paragraph, evidence), `docs/manual-checks.md` new check 15.

## Plan

1. Model tests (red) → `SlotRule.preferable` + model. 2. Engine test (red) → `setPreferredSlot`. 3. View. 4. Docs. 5. Targeted checks.

## Prior art

- `a workspace display row shows the slot its number prefers…` and `named(_:)` (fixture A with AW2724HF) in the model tests; `koko prefer by slot and --clear round-trip…` and the `change(_:on:)` / `run(_:on:)` helpers in `EngineProfilesTests`.

## Defaults taken and risks

- **Workspace 3 must exist** for `koko prefer 3`, so the Engine test makes it first (`process(.newWorkspace)`); a window row for a number no workspace has is refused in place with the CLI's "No workspace 3".
- **The disabled reason**: "No active profile. Choose one on the Profiles page to set a preferred slot.", in the style of Issue 03's `noActiveProfileReason`; the footer shows it above the single-display hint.
- **A stored slot no longer known** (its rule removed, a `#1` display gone) is still listed in its row's picker, so the row shows it.
- The page note is unchanged, as the Issue asks.
