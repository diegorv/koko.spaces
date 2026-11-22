# 03 discovery: an app's new window opens in its own workspace

The Issue's Notes name every file and function; Issues 06, 01, 05 and 04 moved the lines, names hold (main at 082cd99).

## Files that change

- Settings: new `Settings/AppRule.swift`; `Settings/UserSettings.swift:7-52` (`appRules`, `preferredDisplays`, `withDefaultsRestored`); `Settings/UserSettings+Codable.swift:6-48` (two keys, entry-level fallback); `KokoPlatform/Settings/SettingsField.swift` (two cases).
- Core: `Events/Event.swift` (`.appRulesChanged`); `Workspace/WorkspaceState.swift:60-121` (two transient fields, CodingKeys doc); `WorkspaceState+Handle.swift:23-103` (handle the event); `WorkspaceState+Relaunch.swift:43-50` (reset); `WorkspaceState+Membership.swift:6-22` (`joinWorkspace(at:on:)`); `WorkspaceState+Observed.swift:233-267` (`apply`: ruled newcomers skip `seatNewcomer`, then `followAppRules`, then below-bar and re-parks, one focus); new `WorkspaceState+AppRules.swift`.
- Engine: `Engine+Launch.swift:27-31` (send after `.launched`); `Engine+Settings.swift` (two setters, `restoreDefaults`).
- Settings window: `SettingsWindow/SettingsWindowModel.swift` (rows + titles), `KokoPlatform/Displays/LiveDisplayProvider.swift` (`names()`), `KokoSpaces/SettingsWindowView.swift` (two sections).
- Tests: new `AppRulesTests`; `SettingsCodecTests`, `UserSettingsTests`, `LiveSettingsFileTests`, `EngineSettingsTests`, `EngineTests`, `RelaunchTests`, `SettingsWindowModelTests`, `RandomEvents` + `RandomSequenceTests` (two counters, two exhaustive switches).
- Docs: the five spec files, `GLOSSARY.md`, ADR-0010 status, new ADR-0011, `future-candidates.md`.

## Plan (each step test-first, one commit)

1. Settings: `AppRule`, keys, decoding drops, `withDefaultsRestored`, `SettingsField` → `SettingsCodecTests`, `UserSettingsTests`, `LiveSettingsFileTests`.
2. Core rule: event, transient fields, relaunch reset, `joinWorkspace(at:on:)`, `followAppRules` → `AppRulesTests`, `RelaunchTests`.
3. Engine: launch event, setters, restore defaults → `EngineSettingsTests`, `EngineTests`.
4. Random runs: `RandomEvents` draws from `escapes`, counters `ruledJoins`, `ruledSwitches`.
5. Settings window model, `names()`, view → `SettingsWindowModelTests`.
6. Specs, glossary, ADR-0011.

## Prior art

- `TwoDisplayDesk` (fixture A) and `OtherDisplayWorkspaceTests` for focus on the AW; `SeatsTests` (Halves, `put`, newcomer seating) for the seat criterion; `LeftAloneComebackTests` for the left-alone one; `RelaunchTests` for a persisted relaunch; `SettingsCodecTests` variants entries for the entry-level fallback; `EngineSettingsTests` hand-edit cases for `setAppRule`.
- Workspace 2 hidden in fixture A: focus the AW, `newWorkspace` (3 there), end build mode, focus the MacBook.

## Risks and defaults

- Defaults: every "Default taken" in the Issue's Notes, as written.
- Seat display for a ruled newcomer that does not decide the switch: the display that shows its workspace after the switch (T for the decider's workspace), else its own display.
- A ruled newcomer restored onto another display keeps its free placement on its own display (the Notes' "as a send to a hidden workspace records it"); the next re-assert maps it again.
- If the build gets too big, the split the Notes allow is after the Engine (step 3).
- The manual check on the owner's Mac (install, real apps, smoke script) is outside this build step.
