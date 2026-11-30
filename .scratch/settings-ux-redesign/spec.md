# Settings window and status menu redesign

The Settings window and the status menu show koko's model as the code holds it. To answer "what does each display show when I plug it in?", the owner meets six concepts on two pages: profile, slot, slot rule, combination, saved arrangement and preferred display. Long notes explain the pages, UUIDs fill rows, and the same monitor shows up in three roles. The workspace, the app's central object, has no page: its name is renamed from the menu, it is deleted from a submenu, its app rules sit on the Apps page by app, and its preferred display sits on the Displays page. In the menu, two checkmarks don't say which display shows which workspace.

This spec reorganises both around what the owner wants to do. `.scratch/archived/menu-settings-usability/spec.md` left "reorganising the Displays and Profiles pages" for later; this is that later.

## Decisions

Settled with the owner on 2026-11-30, through an HTML survey and a SwiftUI prototype run on the owner's own `state.json` and `settings.json`. Both are on the throwaway branch `prototype/settings-ux-redesign` (`.scratch/settings-ux-redesign/prototype/`, `Sources/KokoUXPrototype`). Run the prototype with `swift run KokoUXPrototype` there. It is the reference for layout, not for code.

- **The status menu keeps the 1–9 list and says where each workspace is.** A shown workspace's row ends with `on <display>`, and an empty one reads `empty` instead of `0 windows`. The focused display's workspace gets a section headed by its name and display, holding Arrange on Screen…, Rename… and Delete…. The Delete Workspace submenu goes: deleting another workspace is done on the Workspaces page. The disabled `Profile: home (Alienware,built-in)` row, Replace Saved Arrangement and Profiles… become one submenu, `Profile home · Alienware + Built-in`, with the save time, Save or Replace Saved Arrangement, Apply Saved Arrangement and Display Settings….
- **Five pages: General, Workspaces, Displays, Hotkeys, Appearance.** Apps and Profiles go.
- **A Workspaces page.** A row of small boxes on top, one per workspace, each with its name and the display showing it, else `Hidden`, and a `+` box for a new workspace. Under them is the selected workspace's detail: name, number with move left/right, the display showing it, its preferred display, its windows by app, "New windows of these apps open here" (the app rules that open in it, each with Switch to it), its variants, Arrange on Screen… and Delete Workspace…. The owner tried a list column and a grid of large cards first and kept the small boxes.
- **One Displays page, scoped by the profile.** The profile picker is at the top, with why it is active ("Chosen by the connected displays: Alienware is connected."). The page says that what follows belongs to that profile. Then come:
  - the connected displays drawn where macOS places them, each with its name and the workspace it shows;
  - the selected display's name field, or Name This Display… for an unnamed one, and its model, with the UUID behind an info button and Copy UUID;
  - the connected combination's saved arrangement, with Apply and Replace with Current, or Save Current Arrangement;
  - collapsed sections for the other saved arrangements and for the profiles;
  - a pointer to the Workspaces page for preferred displays.
- **Words.** Profile and Saved arrangement stay as they are. On screen, a slot is a display's *name* ("Display names in home", "Not named in this profile") and a combination is its displays joined by ` + ` in reading order (`Alienware + Built-in`), with `built-in` written `Built-in`. The glossary, the specs and the CLI keep slot and combination.
- **Renaming a display carries everything along.** A named display's name field renames its slot rule in the active profile, and that profile's preferred displays and saved arrangements follow the new name. Nothing is lost. This is new; today a slot can only be added or removed.
- **A save keeps the rules of apps that are not on the desk.** Every arrangement save (CLI, menu, Settings) still replaces the rule of each app whose windows are all in one numbered workspace, keeping its `switch`. It no longer removes the rules of apps with no window on the desk. This amends `.scratch/arrangement-app-rules/spec.md`. The owner chose it over keeping today's behaviour, never touching rules, and marking rules learned or set by hand.
- **Small fixes.**
  - The bar top inset moves to General.
  - Restore defaults splits by page: Restore Default Hotkeys at the end of Hotkeys, Restore Defaults at the end of Appearance (the border width and the accordion padding).
  - The Hotkeys page's note becomes a hint on each family row ("Digits 1–9 · click to change the modifiers").
  - UUIDs leave the rows.
  - The HUD line `combinação nova, sem arranjo salvo` becomes English like the rest of the UI.
- **Assumed, not asked** (flag in review if wrong):
  - Arrange on Screen… on the Workspaces page is enabled only for a workspace a display shows, since build mode works on a shown workspace.
  - Variants are listed there, not managed; the build-mode panel still manages them.
  - The menu bar label keeps the main display first (the owner's earlier answers 7 and 14).

## Out of scope

- Highlighting the focused display in the menu bar label (unknown whether a status item can style part of its text).
- Editing a saved arrangement's contents, or a profile with its own workspaces.
- The build-mode panel, the setup window and the name prompt.

## Testing

`StatusMenuModel` and `SettingsWindowModel` are pure projections, tested in `Tests/KokoCoreTests/StatusMenuModelTests.swift` and `SettingsWindowModelTests.swift`. A page's rows, titles, texts and which rows it lists are tested there first. The two behaviour changes are core logic and are tested in the core: the save's rules in `AppRulesFromDeskTests`, the slot rename in the profile change and settings codec tests. Each change the window makes goes through the resolver and Engine path the CLI uses, as `.scratch/archived/settings-profiles-ui/spec.md` decided, so a refusal reads the same in both. What SwiftUI draws is checked by hand or with `agent-desktop snapshot --app koko.spaces`, and each Issue adds or updates its check in `docs/manual-checks.md`. No Issue moves a window, so none has an `E2E:` line. Issue 02 changes where a later new window opens, but no scenario covers a save, so its check goes to `docs/manual-checks.md`.

## Issues

| # | Issue | Blocked by |
|---|---|---|
| 01 | Display names and combinations read as the owner sees them | none |
| 02 | A save keeps the app rules of apps that are not on the desk | none |
| 03 | Renaming a display carries its preferences and saved arrangements | none |
| 04 | General, Hotkeys and Appearance: the small fixes | none |
| 05 | The Workspaces page, which takes over the Apps page | 01 |
| 06 | One Displays page scoped by the profile, which takes over the Profiles page | 01, 03, 05 |
| 07 | The status menu says where each workspace is and groups the focused one's actions | 01, 06 |
