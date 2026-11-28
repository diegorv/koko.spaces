# 01 discovery: named variants per workspace

The Issue's Notes name every file; line numbers moved with Issue 06 but the names hold (checked on main at 57e971a).

## Files that change

- Model: new `Workspace/Variant.swift`; `Workspace/Workspace.swift:3-26` (`variants`, `activeVariant`, computed `arrangements`, `forgetPlacements(of:)`, `refusal(forVariantName:renaming:)`); `Zones/` gets `Arrangement.replaceZones(with:ids:)` (extracted from `WorkspaceState+BuildMode.swift:67-77`).
- Core rules: new `WorkspaceState+Variants.swift` (`activateVariant`, cycle/choose/add/rename/delete), `WorkspaceState+Membership.swift:36-38, 92-94`, `WorkspaceState+DisplayChange.swift:133-165` (every variant), `WorkspaceState+Relaunch.swift:36, 74-75`, `WorkspaceState+Handle.swift:12, 94-117`, `Invariant.swift` / `WorkspaceState+Invariants.swift` (invariant 11), `RuntimeState/RuntimeStateCodec.swift` (schema 4).
- Events and keys: `Events/Event.swift` (five cases, `launched.variants`), `Hotkeys/HotkeySettings.swift`, `+Codable.swift`, `HotkeyRow.swift`.
- Settings: new `Settings/VariantDefinition.swift`, `UserSettings.swift`, `UserSettings+Codable.swift`, `SettingsCodec.swift:36-68`, `TemplateNameRefusal.swift` doc; new `WorkspaceState+VariantDefinitions.swift`.
- Platform: `Settings/SettingsField.swift`, `Settings/LiveSettingsFile.swift:52-60`, `Engine.swift:36-40, 259-266`, `Engine+Launch.swift:27`, `Engine+Settings.swift:42-45`, new `Engine+Variants.swift`.
- UI: `BuildModePanelModel.swift`, `NamePromptModel.swift`, `BuildModePanelView.swift`, `NamePromptView.swift`, `NamePromptController.swift:66-72`, new `VariantDeleteConfirmation.swift`.
- Docs: the six spec files and `GLOSSARY.md` the Issue lists.

## Plan (each step test-first, one commit)

1. Model + schema 4 + invariant 11 + `forgetPlacements`: `RuntimeStateCodecTests`, `InvariantTests`, `NewWorkspaceTests`, `FirstLaunchTests`, membership case in `VariantTests`.
2. `replaceZones`, `activateVariant`, the five events and name refusal: `VariantTests` (the 2026-11-22 repro first; `BuildModeTests` stay green for the template rule).
3. Display change seeds every variant: `DisplayChangeTests`. 4. Relaunch on the first variant: `RelaunchTests`.
5. ⌃⌥⌘L: `HotkeySettingsTests`, `HotkeyBindingTests`, `HotkeyRowTests`, `EngineHotkeyTests`.
6. settings.json copy: `SettingsCodecTests`, `UserSettingsTests`, new `VariantDefinitionsTests`, `LiveSettingsFileTests`.
7. Engine write, prompts, restore defaults: new `EngineVariantsTests`. 8. Panel and prompt models: `BuildModePanelModelTests`, `NamePromptModelTests`, then the views.
9. `RandomEvents` + `variantChanges` counter. 10. Spec and glossary.

## Prior art

- `TwoDisplayDesk` (fixture A) and `PutInZoneTests.desk` for the repro; `BuildModeTests` for `chooseTemplate`; `ZoneDividerTests` for a divider drag.
- `EngineTemplatesTests` for the prompt open/confirm/cancel shape and `saveSettings` recording; `TemplateOverwriteConfirmation.swift` for the alert.

## Risks and defaults

- Defaults: every "Default taken" in the Issue's Notes, as written. `cycleVariant` acts in the normal and building views only (not show all).
- `Event.launched` gains a fourth value: the one 3-element pattern (`RandomSequenceTests:161`) gains a `_`; no assertion changes.
- `decodeReportingHotkeys` gains a `variantsError` in its result tuple; its caller logs it.
- Relaunch: activation restores sit between `rescue`'s restores and `reassertEveryDisplay()`, so every restore still precedes every park.
- The manual check on the owner's Mac (install, real apps, smoke script) is outside this build step.
