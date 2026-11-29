# What a saved arrangement holds, in the Settings window

The settings-profiles-ui spec (`.scratch/archived/settings-profiles-ui/spec.md`) gave the Profiles page a "Saved arrangements" section: the connected combination, whether it is saved, save, apply and remove, and the list of saved combinations. It shows nowhere which workspace each display shows when an arrangement applies; only `koko arrangement list` (its `shown`) says so. Setting up the `home` profile, the owner read the Displays page's preferred-slot pickers as that spread and was confused.

This spec shows, in the window, what each saved arrangement puts on each display.

## Decisions

Settled with the owner on 2026-11-28.

- **Each saved arrangement row lists its slots and their workspaces**, by the workspace's current number and name.
- **Read-only.** Nothing here changes a saved arrangement.
- **The Displays page stays as it is.** Its note already says preferences count only when no saved arrangement covers the combination. (Amended on 2026-11-29 by Issue 03, below.)

Settled with the owner on 2026-11-28, after a Replace Saved Arrangement that nothing could confirm (Issue 02):

- **Each saved arrangement records when it was saved.** `koko arrangement list` and the Profiles page's rows show the time; a save from before has none until it is saved again.
- **`koko arrangement show [<combination>]` prints one saved arrangement in full**: each slot's workspace and each saved workspace's zones and window placements. `list` stays short and gains only the time.

Settled with the owner on 2026-11-29, after the Profiles page's slot lines next to five workspaces all preferring `Alienware` confused the owner (Issue 03):

- **The Displays page names the connected combination's saved arrangement.** Above the 1-to-9 pickers, a line says whether the connected combination has one and lists its slots as the Profiles page does; its note says in plain words when the preferred displays count. The pickers, the connected display rows and the single-display hint stay as they are.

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
| 03 | The Displays page says when a saved arrangement decides instead of the preferred displays | none |
