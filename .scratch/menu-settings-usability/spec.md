# Usability of the status menu and the Settings window

A review of the status menu and the six Settings pages, read from the code and from the running app (an Accessibility snapshot of the menu and a screenshot of each page, on 2026-11-29), found places where a click removes something without asking while its neighbours ask, where the window shows CLI commands or controls that can only be refused, where the same saved arrangement is listed twice, and where the developer's Debug submenu sits in every menu.

This spec fixes those with small changes. It does not reorganise the Displays and Profiles pages.

## Decisions

Settled with the owner on 2026-11-29.

- **The menu's Replace Saved Arrangement keeps saving without asking.** The decision of `.scratch/arrangement-app-rules/spec.md` stands. Instead, the Apps page says that every arrangement save replaces its rules, so a hand edit there is not lost by surprise (Issue 02).
- **Removing an app rule or a slot rule asks first**, as removing a profile or a saved arrangement already does. No undo.
- **The Debug submenu shows only while ⌥ is held when the menu opens.** This amends `docs/spec/menu-bar-and-login.md`'s Out of scope line "hiding the Debug submenu in a release build". The e2e scenarios read tracked windows from `koko state`, not from Debug, so they are not affected.
- **Displays and Profiles get small fixes only**: the connected combination's saved arrangement is listed once on the Profiles page, the window's texts lose their CLI commands, and the Displays page lists only the workspace numbers a preference can be set for or is set for. Reorganising the two pages is left for later.
- **The Displays page names the connected combination's saved arrangement** (Issue 09), as decided on 2026-11-29 in `.scratch/arrangement-details-ui/spec.md`, which opened it as its Issue 03; it moved here with the other Settings window fixes.

Accepted with the review on 2026-11-29:

- **Rename… names the workspace it renames**, as `Rename "Workspace 2"…`.
- **The Apps page rows keep one layout**: each row on one line at the window's default width, whatever the app's name.
- **The Hotkeys page groups its rows** in sections instead of one list of 14.

## Out of scope

- A confirmation in the status menu for Replace Saved Arrangement (see above).
- Moving slot rules, display naming and preferred displays into one page, or any other new page structure.
- A "Relaunch now" button for the bar top inset, app icons on the Apps page, adding an app from the running apps, clearing or resetting one hotkey.
- The build-mode panel, the setup window and the name prompt, which the review did not cover.

## Testing

`StatusMenuModel` and `SettingsWindowModel` are pure projections, tested in `Tests/KokoCoreTests/StatusMenuModelTests.swift` and `SettingsWindowModelTests.swift`: titles, rows, the texts and which rows a page lists are tested there first. What SwiftUI draws (an alert opening, a submenu showing with ⌥, a row's layout) is checked by hand, or read with `agent-desktop snapshot --app koko.spaces` where the Accessibility tree shows it. No Issue moves a window, so none has an `E2E:` line.

## Issues

| # | Issue | Blocked by |
|---|---|---|
| 01 | Removing an app rule or a slot rule asks first | none |
| 02 | The Apps page says an arrangement save replaces its rules, and its rows keep one layout | none |
| 03 | The Debug submenu shows only while ⌥ is held | none |
| 04 | Rename… names the workspace it renames | none |
| 05 | The Profiles page lists the connected combination's saved arrangement once | none |
| 06 | The Settings window's texts name no CLI command | none |
| 07 | The Displays page lists only the workspace numbers a preference applies to | 09 |
| 08 | The Hotkeys page groups its rows | none |
| 09 | The Displays page says when a saved arrangement decides instead of the preferred displays | none |
