# Issue 05 discovery: saved arrangements on the Profiles page

Same shape as `work/04` (model projection + view + Engine method tested on the files the CLI writes + docs + manual check). What differs: the input is the `koko arrangement list` listing, the Engine path is `.arrangement` (`commandReply` with `resolveArrangement`, not `profileReply`), the file checked is `state.json` (the fake runtime state file's bytes), and there is one core change (removing a profile deletes its saved arrangements).

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:135-146` (`displayProfilesChanged`): before taking the new list, drop `savedArrangements` of every profile in the old `displayProfiles` that the new list no longer names. Only a removal deletes: the launch's first event (old list empty) deletes nothing, so a state read at launch keeps its arrangements.
- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift`: new `CurrentArrangementItem` (combination, `isSaved`, `status` "Saved"/"Not saved", `disabledReason`, `canSave`/`canApply`/`canRemove`) and `SavedArrangementItem` (combination, `isConnected`); `init` takes `arrangements: CommandReply.ArrangementsListing` (default: none active, empty); rows are the listing's entries whose profile is the listing's `active`. New strings (section title, buttons, two alerts, the no-profile reason). `removeProfileDetail` (`:283-286`) says the saved arrangements are removed.
- `Sources/KokoPlatform/Engine/Engine+ReadModel.swift:150-159`: the `.arrangement` case body moves into `arrangementReply(app:action:isDryRun:ifRevision:)` in `Engine+Settings.swift`, which the CLI case and a new `changeArrangement(_:) async -> String?` (beside `setPreferredSlot`) both call.
- `Sources/KokoSpaces/SettingsWindowView.swift`: `savedArrangementsSection` after `slotRulesSection` on Profiles (`:102-104`); model built with `CommandReply.ArrangementsListing(state: engine.state)` (`:31-41`), so it follows the state live; `ProfileControl` gains `.arrangement` (Save/Apply/Remove) and `.removeArrangement(String)`; a confirm alert for Save over an existing one and for each Remove.
- Tests: `SettingsWindowModelTests` (the two model criteria, the alert text), `EngineArrangementTests` (window save equals CLI save in `state.json`; window remove forgets; no active profile refused with the CLI's text, nothing saved), `SavedArrangementTests` (core: remove deletes, re-add finds none, the other profile's stay).
- Docs: `docs/spec/menu-bar-and-login.md` (Profiles paragraph: new section, remove alert text, drop the "open question" sentence), `docs/spec/cli.md:684` (`profile remove`), `docs/spec/displays.md:39` (a removed profile's saved arrangements go), `docs/manual-checks.md` check 13's alert quote and new check 16.

## Plan

1. Core test (red) -> `displayProfilesChanged` prune. 2. Model tests (red) -> model + `removeProfileDetail`. 3. Engine tests (red) -> `arrangementReply` / `changeArrangement`. 4. View. 5. Docs, manual check 16. 6. Targeted checks.

## Prior art

- `applying swaps a saved workspace another display shows, and removing forgets the saved arrangement` and the `state(_:active:profiles:)` helper in `SavedArrangementTests`.
- `koko arrangement save, list, apply and remove round-trip through the CLI` and `launchedEngine`/`run` in `EngineArrangementTests`; `FakeRuntimeStateFile.writtenState()` for `state.json`.
- `with no active profile the workspace rows are disabled with their reason` in the model tests.

## Defaults taken and risks

- Button titles follow the window's title case: "Save Current Arrangement", "Apply", "Remove" (the Issue writes "Save current arrangement").
- The section reads the active profile from the listing (`state.activeProfile`, what `resolveArrangement` reads), not the settings.
- No-profile text: "No active profile: koko profile use <name> or the picker above chooses one".
- Save is not disabled on an empty desk: the CLI's refusal shows in place.
- Saved arrangements orphaned by a remove before this change stay in the state (only a removal seen by the core deletes); the docs say a remove deletes them.
