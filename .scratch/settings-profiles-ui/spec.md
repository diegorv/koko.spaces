# Settings UI for profiles and displays

The display-profiles spec (`.scratch/display-profiles/spec.md`) added profiles, slot rules, monitor preferences by slot and saved arrangements, but only the CLI can change them. The Settings window shows two read-only lists on the Displays page: each workspace's preferred slot and the active profile's slot rules. To create a profile, name a monitor, set a preference or save an arrangement, the owner has to open a terminal and copy UUIDs from `koko state`.

This spec gives each of those a control in the Settings window, in small steps that each ship on their own.

## Decisions

Settled with the owner on 2026-11-28.

- **Scope.** Only profiles, displays, slot rules, preferences and saved arrangements. The General, Hotkeys, Apps and Appearance pages stay as they are.
- **Two pages.** A new **Profiles** page holds the profiles, the active profile, the active profile's slot rules and the saved arrangements. The **Displays** page holds the connected displays and each workspace's preferred slot. The slot rules section moves from Displays to Profiles.
- **One path for the CLI and the window.** Every change the window makes goes through the same resolver the CLI uses (`CommandResolver.resolveProfileChange`, `resolvePrefer`, `resolveArrangement`) and the same Engine write (`profileReply` and the arrangement path), so a refusal the CLI gives (a duplicate name, an unknown slot, a desk with no window) is the refusal the window shows, with the same text. No rule is checked twice.
- **Refusals are shown in place**, as the Hotkeys page shows a refused shortcut: next to the control, until the next change.
- **Destructive actions ask first.** Removing a profile (its rules, preferences and saved arrangements go with it) and removing a saved arrangement each ask for confirmation, naming what is lost.
- **Strings are in English**, as every other Settings string is.
- **The window follows the state live.** Plugging in a monitor, a profile chosen by the displays, or a `koko` command run in a terminal while the window is open updates what it shows.

## Out of scope

- The other Settings pages.
- Editing the zones or placements of a saved arrangement. Only save, apply and remove.
- A profile with its own workspaces (out of scope in display-profiles too).
- The open decisions of display-profiles (the choice at launch, the HUD language, the readers of the preference): they are the owner's to settle separately.

## Testing

`SettingsWindowModel` is a pure projection, tested in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`. Each Engine method the window calls is tested in `Tests/KokoPlatformTests`, against the same settings file the CLI writes. The SwiftUI view itself has no unit test: each Issue adds its hand check to `docs/manual-checks.md`. No Issue changes what happens on the desk (the window calls behaviour the CLI already has), so none carries an `E2E:` line.

## Issues

| # | Issue | Blocked by |
|---|---|---|
| 01 | Connected displays on the Displays page | none |
| 02 | Profiles page: list, add, remove and choose the active profile | none |
| 03 | Slot rules editing, with "Name this display" from a connected display | 01, 02 |
| 04 | A preferred-slot picker for each workspace | none |
| 05 | Saved arrangements on the Profiles page: save, apply, remove | 02 |
| 06 | The active profile and "Save arrangement" in the status menu | 05 |
| 07 | Saved arrangements say which workspace each display shows | none |
