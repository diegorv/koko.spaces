# Issue 02 discovery: Profiles page

Same shape as `work/01` (model projection + view + docs + manual check); what differs is an Engine method the window calls.

## Files that change

- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift`: `Page.profiles` after `.displays` (`:18-58`), title "Profiles", symbol `person.crop.rectangle.stack`, note `profilesNote`; new `ProfileItem` (name, ruleCount); `profiles: [ProfileItem]` in settings order and `activeProfile: String?` (nil when no profile has that name), from the init's `profiles` / `activeProfile` (`:207-212`); the page's strings (picker, add, remove, confirmation, rule count).
- `Sources/KokoPlatform/Engine/Engine+Settings.swift`: `package func changeProfile(_ change: ProfileChange) async -> String?`, which runs the existing `profileReply` (`:93`) with `CommandResolver.resolveProfileChange`, exactly as `Engine+ReadModel.swift:145-148` does for `koko profile`, and returns the failure's `message` (the text the CLI prints after `koko: `), nil on success.
- `Sources/KokoSpaces/SettingsWindowView.swift:94-97`: `.displays` drops `slotRulesSection`; new `.profiles` case: the active-profile picker, the profile rows with a rule count, "Add Profile…" (an alert with a name field) and a remove button per row (an alert naming what goes), a refusal line under the control that made it, and `slotRulesSection` (unchanged, read-only).
- Tests: `Tests/KokoCoreTests/SettingsWindowModelTests.swift:37-53` (page list, notes) plus a new projection test; `Tests/KokoPlatformTests/EngineProfilesTests.swift`: three tests (use, add + duplicate, remove of the active one) against the real `settings.json` via the file's `launchedEngine`/`onDisk` helpers.
- Docs: `docs/spec/menu-bar-and-login.md:102-104` (six pages, the Profiles page, slot rules moved), `docs/manual-checks.md` new check 13 (confirmation and live update).

## Plan

1. Model tests (red) → model. 2. Engine tests (red) → `changeProfile`. 3. View. 4. Docs. 5. Targeted checks.

## Prior art

- `the displays page lists the active profile's slot rules ...` (model test) and `profile and display-rule commands round-trip through settings.json ...` (`EngineProfilesTests`) for the real-file round trip; the Hotkeys page's `Refusal` for showing a refusal in place.

## Defaults taken and risks

- **No "None" in the picker.** The core has no way to clear the active profile without removing it (`ProfileChange` has `add`, `remove`, `use`, rules; `use` needs a known name). Per the Issue, "None" is left out. While no profile is active the picker shows a "No active profile" placeholder entry that exists only in that state, so choosing it can never clear anything.
- **Saved arrangements are not deleted by `profile remove`.** They live in `WorkspaceState.savedArrangements` keyed by the profile name, and `displayProfilesChanged` (`WorkspaceState+Handle.swift:135`) does not prune them: they stop applying, and come back if a profile of that name is added again. The confirmation must not claim more than the CLI does, so it says the rules and preferences are removed and the saved arrangements stop applying. Changing what removal does is out of scope ("exactly as with `koko profile`"). Flagged for review.
- The Engine test asserts the window's refusal text equals the CLI's `failure.message` for the same request, so "the CLI's text" is checked, not restated.
- The `app` string `profileReply` carries only labels the discarded reply; the window passes a fixed label.
- Live update needs no code: the view already reads `engine.settings`, which `profileReply` and the display-chosen profile both write (`EngineProfilesTests` "the profile the DELL chooses is written ..."). Checked by hand (check 13).
