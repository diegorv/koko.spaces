# Issue 08 discovery: the Hotkeys page groups its rows

## Files that change

- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:69-83` (next to `HotkeyItem`): a `HotkeySection` struct (`title`, `items`), Hashable like `HotkeyItem` so a test compares it with `==` (a tuple, as the Issue's example, is not Equatable).
- `:450-451` and `:510-523`: a `hotkeySections: [HotkeySection]` property, built from `hotkeys` by a static table of titles and rows; each section keeps its rows in `HotkeyRow` order by filtering `hotkeys`. The flat `hotkeys` stays (its tests and the unavailable tests read it).
- `Sources/KokoSpaces/SettingsWindowView.swift:99` and `:182-204`: `hotkeysSection` becomes one `Section` per `hotkeySections` entry, its header the title; the first header holds the page's `note` above the title. Rows, the refusal under a row and the Unavailable label are drawn as today.
- `Tests/KokoCoreTests/SettingsWindowModelTests.swift` (after `:110`): two tests, written first.
- `docs/spec/send-and-hotkeys.md:48`: the rows are listed by section. `docs/spec/menu-bar-and-login.md` does not list the hotkey rows (`:102` only says the page marks unavailable rows), so it stays.

## Plan

1. Test first: `hotkeySections` titles and rows are Workspaces (switchFamily, newWorkspace, showAll, back, reorderRight, reorderLeft), Windows (sendFamily, zoneFamily, cycle), Layout (buildMode, cycleVariant), Displays (moveToNextDisplay, moveToPreviousDisplay). Second test: every `HotkeyRow.allCases` row is in exactly one section (count of sections containing it == 1), so a new case missing from the table fails. Run the file, see it fail to compile/fail. Commit.
2. Model: the struct, the table and the property. Run the file. Commit.
3. View. Typecheck. Commit.
4. Spec. Commit. Targeted checks: typecheck + lint, `SettingsWindowModelTests`, `HotkeyRowTests` (asserts row titles; none change).

## Prior art

- `SettingsWindowModelTests."each hotkey row shows its combination…"` (`:88`) for building the model and comparing items.
- Multi-section pages with the note in a header: `SettingsWindowView.swift:361-393` (Displays page).

## Defaults taken

- Order inside Workspaces: the Issue lists "…New workspace, Previous workspace, Show all windows…" but also says each section lists its rows "in `HotkeyRow` order", where `showAll` comes before `back`. The explicit order rule wins: Show all windows, then Previous workspace.
- The Issue says "14 rows"; `HotkeyRow` has 13 cases and the Issue's sections list those 13. No row is added.
- Section titles are model constants (`hotkeySections[i].title`), not a new enum.

## Risks

- What SwiftUI draws (the note above the first header, four sections) is a by-hand check; it is not run in this step. No `E2E:` line: nothing moves on the desk. Multi-display: not affected.
