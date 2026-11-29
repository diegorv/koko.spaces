# 02: A saved arrangement says when it was saved and what layouts it holds

**What to build:** Each saved arrangement records when it was saved. `koko arrangement list` and the Settings window's Profiles page show that time, and a new `koko arrangement show [<combination>]` prints one saved arrangement in full: the workspace each slot shows, and each saved workspace's zones and window placements. The owner can then check that a Replace Saved Arrangement really rewrote the positions, and see what an apply will do, without unplugging anything.

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- The save time: a new `savedAt` on `SavedArrangement` (`Sources/KokoCore/Displays/SavedArrangement.swift`), a wall-clock time. The core has no wall clock (the Engine's `Scheduler.now` is monotonic), so the Engine stamps it: `Event.saveArrangement` carries the time it was asked for, read from an injected wall clock, so tests fix it. Every save stamps it: `koko arrangement save`, the menu's Save/Replace Saved Arrangement, the Settings window's Save Current Arrangement, and arrangement-autosave Issue 01's save on quit once that lands.
- `state.json` keeps it in each saved arrangement as an ISO 8601 UTC string. It is an added optional key: a saved arrangement written before it decodes with none, and the schema version stays (as `savedArrangements` itself did, `docs/spec/persistence-and-recovery.md`). Nothing is back-filled: an older save has no time until it is saved again.
- `koko arrangement list`: each entry gains `savedAt`, the UTC time to the second as `koko log` prints it (`2026-11-28T23:20:05Z`), or `null` for a save from before.
- `koko arrangement show [<combination>]`: a read, like `list`, with no flag; without a combination it shows the connected one. It prints pretty-printed JSON with sorted keys: `{"combination","profile","savedAt","shown","workspaces"}`, for the active profile only.
  - `shown`: by slot, the workspace that slot shows, as `{"id","number","name"}` with the workspace's number and name now (as Issue 01's rows title it), or `null` for one deleted since.
  - `workspaces`: one per saved workspace, in the saved order: `{"id","number","name","variant","variantName","zones","windows"}`. `zones` and `windows` use `koko state`'s keys for a workspace's zones and windows (`docs/spec/koko-state.md`), reduced to what a saved arrangement holds: each zone's `number`, `x`, `y`, `width`, `height`, `accordion` and `apps` (its seats); each placed window's `app`, `bundleId`, `title` and `key` as the member is named now (`null` for a member gone since), `placement` (`"zone"` or `"free"`), `zoneNumber` for a zone placement or `frame` for a free one, and `slot`, the slot of the display the placement names.
  - With no active profile: `refused`, the same text as `apply`. A combination the active profile has not saved: `usage` (exit 2) with the saved combinations as `choices`, as `apply` and `remove` do. Usage errors (an unknown flag, more than one combination) are decided before any connection.
- The Settings window: each row of "Saved arrangements" (`SettingsWindowModel.SavedArrangementItem`, `Sources/KokoSpaces/SettingsWindowView.swift`) gains a line under its slot lines, `Saved <date and time>` in the system's medium date and short time style, local time zone. A save from before has no line. The top row (connected combination, "Saved" or "Not saved") stays as it is.
- Read-only apart from the stamp: `show` and the new lines change nothing, and an apply reads nothing new.
- `koko arrangement --help` (`Sources/KokoCore/ReadModel/KokoCommandHelp.swift`) lists `show`.
- This amends the spec's Out of scope line "Showing the zones or placements a saved arrangement holds": the CLI shows them now; the window still does not.
- No `E2E:` line: nothing moves on the desk. The window's lines are a hand check.

- [ ] Test first, in `Tests/KokoCoreTests/SavedArrangementTests.swift`: a save stamped at a fixed time stores that time, and a second save at a later time replaces it.
- [ ] Test first, in `Tests/KokoCoreTests/RuntimeStateCodecTests.swift`: a saved arrangement round-trips with `savedAt`, and one written without it decodes with none; the schema version is unchanged.
- [ ] Test first, in `Tests/KokoCoreTests`: `arrangement list` prints `savedAt` per entry, `null` for a save without one.
- [ ] Test first: with `home` active and `Alienware,built-in` saved with workspace 2 on `Alienware` (two windows in zones 1 and 2) and workspace 5 on `built-in`, `koko arrangement show` prints that combination with each slot's workspace and each window's zone number and slot; a workspace renamed since shows its new name, one deleted since is `null` in `shown`, a member gone since has `null` app and title; with no active profile it is `refused`, and with an unsaved combination `usage` with the saved ones as `choices`.
- [ ] Test first, in `Tests/KokoPlatformTests`: the menu's Save Arrangement, over a saved one, stamps the Engine's wall clock into `state.json`.
- [ ] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: a saved arrangement with a time has a `Saved …` line, one without has none.
- [ ] By hand: manual check 16 in `docs/manual-checks.md` gains a step: Replace Saved Arrangement, then the row's `Saved …` line shows the new time, and `koko arrangement show` lists the windows where they are now.
- [ ] `docs/spec/cli.md` (`koko arrangement`), `docs/spec/displays.md`, `docs/spec/persistence-and-recovery.md` (the `savedArrangements` key) and `docs/spec/menu-bar-and-login.md` (the Settings window) updated.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-28: opened from the owner's feedback after clicking Replace Saved Arrangement: `koko arrangement list` shows neither when a save happened nor the positions it holds, so nothing can confirm that the replace rewrote them. Owner's choices: save time and positions; positions in a new `koko arrangement show`, with `list` gaining only the time; the window shows the time too.
