# Issue 18 discovery: the as-built spec covers MVP 02

Docs only: every change is under `docs/spec/`. The spec was last written at `2059ad6` (MVP 01 snapshot); Issues 01–17 landed after it (`746f17d`..`5666321`), touching 121 code and test files.

## Files that change

- `docs/spec/README.md:5-7` snapshot sentence and "nothing from MVP 02"; capability table (`:46-62`), multi-display summary (`:64-68`), divergences (`:70-80`).
- `parking-and-rescue.md` (01 corner choice `:7-13`, `:141`, `:145`, fixed values `:161`; 03 failed-move log line `:79-85`; 04 running rescue `:127-137`, `:150`).
- `send-and-hotkeys.md` (02/16 last send and desktop focus; 06 ⌃⌥⌘B; 07 ⌃⌥⌘C; 11 hotkeys from `settings.json`; 14 recording in Settings; 17 ⌘-only refused).
- `switching-and-show-all.md` (06 toggle back; 16 switch to an empty workspace focuses the desktop; "no back to previous" gap goes).
- `workspaces.md` and `menu-bar-and-login.md` (05 Delete ▸ submenu, any workspace; 12 Settings… ⌘, and the Settings window, launch at login out of the menu).
- `permissions-and-setup.md` (launch at login no longer in the menu; menu rows refs).
- `focus-border.md` (08 read from `settings.json`; 13 live apply from Settings). `bar-bridge.md` (08/13 inset from `settings.json`, set in Settings, relaunch).
- `build-mode-and-templates.md` (09 Save as template…; 10 rename and overwrite).
- `persistence-and-recovery.md` (08 `settings.json`: copy of defaults keys once, `.bad`, migrations).
- `zones-drag-and-snap.md` (07 removes "no cycling windows in one zone"), `displays.md` (01 corner), `windows-come-and-go.md` (04 new off-screen window).
- New `koko-state.md` (15): no existing file fits a CLI.

## Plan

1. Move every existing `file:line` from `2059ad6` to `main` with a script that maps old lines through `git diff -U0` hunks; refs whose lines changed (82) are fixed by hand. Check every quoted test name exists as a test function on `main` (5 are gone: renamed by Issues 01, 05, 11).
2. Per Issue, add or rewrite the behaviors in the file its notes name, in the spec format (tags, evidence line), and update "Not covered", "Multiple displays", "Fixed values", "Divergences", "Open points".
3. Known gaps from the Issue's notes into "Not covered": ⌘W does not close Settings or setup (`work/12/review.md` 5); hotkey labels follow US key positions (`work/14/review.md` 6); open manual checks of 01, 02, 03, 05, 09, 10, 12, 13, 14 (and 16).
4. README: snapshot line names `main` at the commit before this Issue; table counts recomputed from the files.

## Checks

- No Swift changes, so no test files; the targeted checks are the typecheck (`swift build --build-tests && scripts/lint.sh`) to show nothing else moved, plus the remap script re-run with zero problems and `git diff --stat main` limited to `docs/spec/` (and this work folder).

## Defaults taken

- Evidence `hand-checked` only where an Issue's Comments record a result; none of 01–17 records one, so all MVP 02 behaviors are `tested` or `untested`.
- Settings window behaviors live in `menu-bar-and-login.md` (12), its border and inset rows in `focus-border.md` and `bar-bridge.md` (13), its hotkey rows in `send-and-hotkeys.md` (14), `settings.json` in `persistence-and-recovery.md` (08), following the Issue's "Likely files".
- Unchanged MVP 01 behaviors keep their text; only their line numbers move.

## Risks

- Size: about 15 files of dense prose; a reviewer can check refs with the same script.
- A range whose end lines kept their place but whose middle changed maps silently; spot-check ranges in files Issues 01–17 rewrote (`WorkspaceState+Observed.swift`, `EffectDispatcher.swift`, `HotkeyService.swift`).
