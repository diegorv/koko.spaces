# Issue 05 discovery: the connected arrangement is listed once

## Files that change

- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:217-238` (`CurrentArrangementItem`): gains `shown: [String]` and `savedLine: String?` (default `[]`, nil), the subtitle of the top row.
- `:240-259` (`SavedArrangementItem`): drops `isConnected`; `:363-364` `connectedArrangementTitle` goes (only the view and one test read them).
- `:567-580` (the init): one `SavedArrangementItem` is built per saved entry by the code that builds the rows today; the connected one's `shown`/`savedLine` go to `currentArrangement`, and `savedArrangements` holds the others. Same code for both, no copy. Issue 09 can read the lines from `currentArrangement.shown` on the same model; no static helper is extracted ahead of it.
- `Sources/KokoSpaces/SettingsWindowView.swift:633-686`: the top `LabeledContent` gets the subtitle (slot lines, then the save line) in its label, as the rows draw it; the rows lose the "Connected" text. The top Remove keeps its `.remove(... control: .arrangement)` alert; the rows keep theirs.
- `Tests/KokoCoreTests/SettingsWindowModelTests.swift:632-720`: new tests first; existing tests adapted (below).
- `docs/spec/menu-bar-and-login.md:110` (the "Saved arrangements" sentences) and its evidence line numbers; `docs/manual-checks.md:533-570` (check 16, step 2, 6 and 9 expectations).

## Plan

1. Tests first in `SettingsWindowModelTests`: (a) `home` active, `Alienware` connected and saved (shown `Alienware` → workspace 2, with `savedAt`), `Alienware,built-in` also saved: `currentArrangement.shown == ["Alienware: Workspace 2"]`, its `savedLine` is the save time, `savedArrangements.map(\.combination) == ["Alienware,built-in"]`. (b) connected not saved: `currentArrangement.shown == []`, `savedLine == nil`, the list holds every saved combination. See them fail to compile, then change the model. Commit.
2. View change. Commit.
3. Docs. Commit. Targeted checks: typecheck, `SettingsWindowModelTests`.

## Existing tests that change

- "the list has one row per combination…": `both` is connected, so the list now holds only `externo 01`; expected items drop `isConnected`.
- `homeRows`: its connected combination is `Alienware,built-in`, the one it lists; make the connected one `Alienware` so the row stays in the list. What it asserts is unchanged.
- "a saved arrangement with a time has a Saved line…": uses connected `both`; move the timed entry to a combination that is not connected (`externo 01`) and the untimed one to `built-in`.
- "the saved arrangements texts": drop the `connectedArrangementTitle` line (the constant is removed, as the Issue asks).

## Risks and defaults

- With no active profile, `saved` is empty, so the top row has no subtitle (as today, nothing is listed).
- The by-hand criterion (one row, one remove control) needs the running app; a dev copy of koko moves real windows, so it is left for the owner unless `agent-desktop` can read it from a running copy.
- Multi-display: core-tested with fixture combinations only; the lid-closed path of check 16 not checked by hand.
