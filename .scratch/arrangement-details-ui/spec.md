# What a saved arrangement holds, in the Settings window

The settings-profiles-ui spec (`.scratch/archived/settings-profiles-ui/spec.md`) gave the Profiles page a "Saved arrangements" section: the connected combination, whether it is saved, save, apply and remove, and the list of saved combinations. It shows nowhere which workspace each display shows when an arrangement applies; only `koko arrangement list` (its `shown`) says so. Setting up the `home` profile, the owner read the Displays page's preferred-slot pickers as that spread and was confused.

This spec shows, in the window, what each saved arrangement puts on each display.

## Decisions

Settled with the owner on 2026-11-28.

- **Each saved arrangement row lists its slots and their workspaces**, by the workspace's current number and name.
- **Read-only.** Nothing here changes a saved arrangement.
- **The Displays page stays as it is.** Its note already says preferences count only when no saved arrangement covers the combination.

Settled with the owner on 2026-11-28, after a Replace Saved Arrangement that nothing could confirm (Issue 02):

- **Each saved arrangement records when it was saved.** `koko arrangement list` and the Profiles page's rows show the time; a save from before has none until it is saved again.
- **`koko arrangement show [<combination>]` prints one saved arrangement in full**: each slot's workspace and each saved workspace's zones and window placements. `list` stays short and gains only the time.

## Out of scope

- Editing a saved arrangement's workspaces, zones or placements.
- Showing the zones or placements a saved arrangement holds in the Settings window (the CLI's `show` prints them).

## Testing

`SettingsWindowModel` is a pure projection, tested in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`; the rows on screen are a hand check in `docs/manual-checks.md` (check 16). The save time is stamped by the Engine from an injected wall clock and stored by the core, tested in `Tests/KokoCoreTests/SavedArrangementTests.swift` and `RuntimeStateCodecTests.swift`; `koko arrangement show` and `list` are tested as the other `koko` commands are, in `Tests/KokoCoreTests`.

## Issues

| # | Issue | Blocked by |
|---|---|---|
| 01 | Saved arrangements say which workspace each display shows | none |
| 02 | A saved arrangement says when it was saved and what layouts it holds | none |
