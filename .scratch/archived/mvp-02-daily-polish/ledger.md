# Ledger: mvp-02-daily-polish

This file is the source of truth for the progress of the [mvp-02-daily-polish](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run mvp-02-daily-polish
```

Add Issue numbers to force them; `--all` runs every available Issue in sequence; `--all --parallel` runs the ones that touch different files at the same time.

## Process

The `relay-lite:workflow` workflow, one worktree per Issue at `<repo>.worktrees/issue-NN-slug`: build (discovery + implement), review (Claude or Codex), fix and re-review while changes are requested, deliver. Only deliver runs the full suite. Formats: relay-lite's `docs/format.md`.

## Statuses

| Status | Meaning |
|---|---|
| `todo` | Not started. |
| `in-progress` | Set by `/relay-lite:run` on `base` before it launches the Issue; still there after a run means it was interrupted (the worktree and branch may exist). `/relay-lite:run` asks what to do about it only when run with no Issue numbers (`--all` too), or when it is one of the named Issues or in the "Blocked by" of one; skip records nothing (no status change, no Log line, no commit), so the question comes back on the next such run. |
| `blocked` | Nothing was delivered: the build refused the Issue or returned nothing, the suite failing, a review or re-review that returned nothing, a re-review that still requests changes, a rebase conflict in source files, a failed push. The reason is in the Log; the worktree is kept. `/relay-lite:run` asks what to do about it only when run with no Issue numbers (`--all` too), or when it is one of the named Issues or in the "Blocked by" of one; skip records nothing (no status change, no Log line, no commit), so the question comes back on the next such run. |
| `in-review` | `pr` delivery: the PR is open, not merged yet; its URL is in Branch / PR. The next run checks it and sets `done` or `todo`. relay-lite does not delete the remote branch `issue/NN-slug` when the PR is merged or closed (GitHub does on merge if the repository auto-deletes head branches); after a close, delete it or renumber the Issue before the Issue runs again, or its push is rejected. |
| `done` | Delivered, and the Issue file says `Status: resolved`. |
| `wontfix` | Closed without work. |

## Next up

An Issue can start when its status is `todo` and every Issue in its "Blocked by" is `done`. Among those, take the lowest number.

## Issues

**Branch / PR**: in `merge` delivery `issue/NN-slug (<short sha>)`, the short sha of the Issue's squash commit on `base` (the `sha` deliver returns), written by `/relay-lite:run` in its `done` commit; in `pr` delivery the PR URL while `in-review`, then `<PR URL> (<short merge sha>)` once `/relay-lite:run` finds it merged; cleared when it finds the PR closed and sets the row back to `todo` (the URL stays in the `pr closed` Log line). **Merged**: always a date (YYYY-MM-DD); in `merge` delivery the date `/relay-lite:run` wrote the row, after the squash commit; in `pr` delivery the date `/relay-lite:run` recorded the merge. Both cells stay empty on a row `/relay-lite:ledger` created as `done` from an Issue file already `Status: resolved`.

| # | Issue | Blocked by | Status | Branch / PR | Merged |
|---|---|---|---|---|---|
| 01 | [Parked windows stay out of sight beside any neighbour](issues/01-parked-windows-stay-out-of-sight-beside-any-neighbour.md) | none | done | issue/01-parked-windows-stay-out-of-sight-beside-any-neighbour (218ee26) | 2026-11-21 |
| 02 | [The last send leaves the keyboard with a shown window](issues/02-the-last-send-leaves-the-keyboard-with-a-shown-window.md) | none | done | issue/02-the-last-send-leaves-the-keyboard-with-a-shown-window (96cb1f1) | 2026-11-21 |
| 03 | [A failed move says which window and effect](issues/03-a-failed-move-says-which-window-and-effect.md) | none | done | issue/03-a-failed-move-says-which-window-and-effect (d3fd1ea) | 2026-11-21 |
| 04 | [A window that appears off-screen is rescued at once](issues/04-a-window-that-appears-off-screen-is-rescued-at-once.md) | none | done | issue/04-a-window-that-appears-off-screen-is-rescued-at-once (f6cb2c0) | 2026-11-21 |
| 05 | [Delete any workspace from a submenu](issues/05-delete-any-workspace-from-a-submenu.md) | none | done | issue/05-delete-any-workspace-from-a-submenu (83ee4ef) | 2026-11-21 |
| 06 | [⌃⌥⌘B toggles back to the previous workspace](issues/06-ctrl-opt-cmd-b-toggles-back-to-the-previous-workspace.md) | none | done | issue/06-ctrl-opt-cmd-b-toggles-back-to-the-previous-workspace (a9b26c8) | 2026-11-21 |
| 07 | [⌃⌥⌘C cycles the windows stacked in a zone](issues/07-ctrl-opt-cmd-c-cycles-the-windows-stacked-in-a-zone.md) | none | done | issue/07-ctrl-opt-cmd-c-cycles-the-windows-stacked-in-a-zone (6f7dcd4) | 2026-11-21 |
| 08 | [settings.json replaces the defaults keys](issues/08-settings-json-replaces-the-defaults-keys.md) | none | done | issue/08-settings-json-replaces-the-defaults-keys (34cbef6) | 2026-11-21 |
| 09 | [Save the zones as your own template](issues/09-save-the-zones-as-your-own-template.md) | 08 | done | issue/09-save-the-zones-as-your-own-template (f627be3) | 2026-11-21 |
| 10 | [Rename and overwrite your templates](issues/10-rename-and-overwrite-your-templates.md) | 09 | done | issue/10-rename-and-overwrite-your-templates (be3b281) | 2026-11-21 |
| 11 | [Hotkeys are read from settings.json](issues/11-hotkeys-are-read-from-settings-json.md) | 06, 07, 08 | done | issue/11-hotkeys-are-read-from-settings-json (39ae696) | 2026-11-21 |
| 12 | [A Settings window with launch at login and the version](issues/12-a-settings-window-with-launch-at-login-and-the-version.md) | 08 | done | issue/12-a-settings-window-with-launch-at-login-and-the-version (7f068cc) | 2026-11-21 |
| 13 | [Focus border and bar inset in Settings](issues/13-focus-border-and-bar-inset-in-settings.md) | 12 | done | issue/13-focus-border-and-bar-inset-in-settings (3ac37bc) | 2026-11-21 |
| 14 | [Record hotkeys in Settings](issues/14-record-hotkeys-in-settings.md) | 11, 12 | done | issue/14-record-hotkeys-in-settings (cc31de1) | 2026-11-21 |
| 15 | [koko state prints a versioned read model](issues/15-koko-state-prints-a-versioned-read-model.md) | none | done | issue/15-koko-state-prints-a-versioned-read-model (b779d6c) | 2026-11-21 |
| 16 | [The keyboard never stays with a parked window](issues/16-the-keyboard-never-stays-with-a-parked-window.md) | none | done | issue/16-the-keyboard-never-stays-with-a-parked-window (e88c661) | 2026-11-21 |
| 17 | [A ⌘-only hotkey is refused](issues/17-a-command-only-hotkey-is-refused.md) | none | done | issue/17-a-command-only-hotkey-is-refused (83514a7) | 2026-11-21 |
| 18 | [The as-built spec covers MVP 02](issues/18-the-as-built-spec-covers-mvp-02.md) | 16, 17 | done | issue/18-the-as-built-spec-covers-mvp-02 (cd29a71) | 2026-11-21 |
| 19 | [Settings window changes are written to settings.json](issues/19-settings-window-changes-are-written-to-settings-json.md) | none | done | issue/19-settings-window-changes-are-written-to-settings-json (93678f9) | 2026-11-21 |
| 20 | [The keyboard goes to koko when no window is shown](issues/20-the-keyboard-goes-to-koko-when-no-window-is-shown.md) | none | done | issue/20-the-keyboard-goes-to-koko-when-no-window-is-shown (8a1b531) | 2026-11-21 |
| 21 | [The first name prompt after launch selects its name](issues/21-the-first-name-prompt-after-launch-selects-its-name.md) | none | done | issue/21-the-first-name-prompt-after-launch-selects-its-name (f5c4286) | 2026-11-21 |
| 22 | [A dragged window stays while the button is down](issues/22-a-dragged-window-stays-while-the-button-is-down.md) | none | done | issue/22-a-dragged-window-stays-while-the-button-is-down (d7010c8) | 2026-11-21 |
| 23 | [The spec records the multi-display hand checks](issues/23-the-spec-records-the-multi-display-hand-checks.md) | 22 | done | issue/23-the-spec-records-the-multi-display-hand-checks (019eda7) | 2026-11-21 |

## Log

- 2026-11-20 23:38 — ledger created (15 Issues)
- 2026-11-20 23:38 — 01 — start — launched by /relay-lite:run — 27d2c6b
- 2026-11-20 23:39 — 01 — start — launched by /relay-lite:run — 27d2c6b
- 2026-11-21 00:03 — 01 — deliver — merged: parking corner picked so no neighbour display touches it; review CHANGES_REQUESTED then APPROVED (claude); 333 tests pass; smoke parking run on the Mac still open — 218ee26
- 2026-11-21 00:03 — 02 — start — launched by /relay-lite:run — 218ee26
- 2026-11-21 00:28 — 02 — deliver — merged: last send focuses Finder when no shown member is left; reviews CHANGES_REQUESTED, APPROVED, APPROVED (claude); 337 tests pass; smoke prompts check still open — 96cb1f1
- 2026-11-21 00:28 — 03 — start — launched by /relay-lite:run — 96cb1f1
- 2026-11-21 00:35 — 03 — deliver — merged: effect failure line names effect kind, window key and bundle id; reviews APPROVED, APPROVED (claude); 337 tests pass; real display-change finding still to record — d3fd1ea
- 2026-11-21 00:36 — 04 — start — launched by /relay-lite:run — d3fd1ea
- 2026-11-21 00:58 — 04 — deliver — merged: a window on no display is rescued once observations settle; reviews CHANGES_REQUESTED, APPROVED, APPROVED (claude); 345 tests pass — f6cb2c0
- 2026-11-21 00:58 — 05 — start — launched by /relay-lite:run — f6cb2c0
- 2026-11-21 01:11 — 05 — deliver — merged: Delete submenu lists every workspace, a non-active one hands its windows to the active one; reviews CHANGES_REQUESTED, APPROVED (claude); 354 tests pass; manual check after install open — 83ee4ef
- 2026-11-21 01:11 — 06 — start — launched by /relay-lite:run — 83ee4ef
- 2026-11-21 01:21 — 06 — deliver — merged: ctrl-opt-cmd-B switches to the previous workspace and back; reviews APPROVED, APPROVED (claude); 359 tests pass — a9b26c8
- 2026-11-21 01:21 — 07 — start — launched by /relay-lite:run — a9b26c8
- 2026-11-21 01:32 — 07 — deliver — merged: ctrl-opt-cmd-C brings forward the next window of the front window's zone, wrapping; reviews APPROVED, APPROVED (claude); 365 tests pass — 6f7dcd4
- 2026-11-21 01:32 — 08 — start — launched by /relay-lite:run — 6f7dcd4
- 2026-11-21 01:43 — 08 — deliver — merged: settings.json next to state.json, defaults keys copied once on first launch; reviews APPROVED, APPROVED (claude); 378 tests pass; sketchybar spec and smoke zones.py still use defaults write — 34cbef6
- 2026-11-21 01:43 — 09 — start — launched by /relay-lite:run — 34cbef6
- 2026-11-21 02:00 — 09 — deliver — merged: Save as template in build mode stores user templates after the built-in ones; reviews APPROVED, APPROVED (claude); 388 tests pass; manual check after install open — f627be3
- 2026-11-21 02:01 — 10 — start — launched by /relay-lite:run — f627be3
- 2026-11-21 02:13 — 10 — deliver — merged: own templates can be renamed and overwritten in build mode; reviews APPROVED, APPROVED (claude); 396 tests pass; manual check after install open — be3b281
- 2026-11-21 02:13 — 11 — start — launched by /relay-lite:run — be3b281
- 2026-11-21 02:34 — 11 — deliver — merged: hotkeys read from settings.json with fallback to defaults; reviews CHANGES_REQUESTED, APPROVED, APPROVED (claude); 407 tests pass — 39ae696
- 2026-11-21 02:34 — 12 — start — launched by /relay-lite:run — 39ae696
- 2026-11-21 02:46 — 12 — deliver — merged: Settings window (cmd-comma) with launch at login and version footer; reviews APPROVED, APPROVED (claude); 414 tests pass; manual check after install open — 7f068cc
- 2026-11-21 02:46 — 13 — start — launched by /relay-lite:run — 7f068cc
- 2026-11-21 02:58 — 13 — deliver — merged: Settings edits focus border colour/width (live) and bar inset (after relaunch); reviews APPROVED, APPROVED (claude); 420 tests pass; manual check after install open — 3ac37bc
- 2026-11-21 02:58 — 14 — start — launched by /relay-lite:run — 3ac37bc
- 2026-11-21 03:15 — 14 — deliver — merged: Settings records hotkeys per family and binding, refuses duplicates, applies live, restore defaults; reviews APPROVED, APPROVED (claude); 435 tests pass; manual check after install open — cc31de1
- 2026-11-21 03:15 — 15 — start — launched by /relay-lite:run — cc31de1
- 2026-11-21 03:30 — 15 — deliver — merged: koko state CLI prints a versioned JSON read model from state.json; reviews APPROVED, APPROVED (claude); 445 tests pass — b779d6c
- 2026-11-21 08:41 — ledger updated (added 16, 17, 18)
- 2026-11-21 08:42 — 16 — start — launched by /relay-lite:run — 5c06574
- 2026-11-21 09:05 — 16 — deliver — merged: focusDesktop effect sets AXMain/AXFocused on Finder's desktop then activates Finder, for last send and switch to an empty workspace; reviews CHANGES_REQUESTED, APPROVED (claude); 449 tests pass; smoke prompts on the Mac open — e88c661
- 2026-11-21 09:05 — 17 — start — launched by /relay-lite:run — e88c661
- 2026-11-21 09:13 — 17 — deliver — merged: a hotkey with only command (and shift) is refused on record and on load; reviews APPROVED, APPROVED (claude); 452 tests pass — 83514a7
- 2026-11-21 09:13 — 18 — start — launched by /relay-lite:run — 83514a7
- 2026-11-21 09:52 — 18 — deliver — merged: docs/spec brought up to date with MVP 02 Issues 01-17; reviews CHANGES_REQUESTED, APPROVED (claude); 452 tests pass — cd29a71
- 2026-11-21 16:36 — ledger updated (added 19, 20, 21)
- 2026-11-21 16:37 — 19 — start — launched by /relay-lite:run — c0ae67d
- 2026-11-21 17:11 — 19 — deliver — Merged as fix: write settings window changes to settings.json (Issue 19). Reviews: round 1 APPROVED, fix round, round 2 APPROVED. Full suite passed. Owner relaunch check open. — 93678f9
- 2026-11-21 17:11 — 20 — start — launched by /relay-lite:run — 6f75d59
- 2026-11-21 17:51 — 20 — deliver — Merged: koko activates itself when no window is shown; Quit unbound from the main menu. Review round 1 APPROVED. Full suite passed. Smoke and the Cmd-Q hand check open. — 8a1b531
- 2026-11-21 17:52 — 21 — start — launched by /relay-lite:run — 8a1b531
- 2026-11-21 18:06 — 21 — deliver — Merged: the first name prompt after launch selects its name. Reviews: round 1 APPROVED, fix round, round 2 APPROVED. Full suite passed. Relaunch smoke open. — f5c4286
- 2026-11-21 18:14 — ledger updated (added 22, 23)
- 2026-11-21 18:14 — 22 — start — launched by /relay-lite:run — 7f6ce88
- 2026-11-21 18:29 — 22 — deliver — blocked: the permission system refused relay deliver merge (needs the owner's approval for a merge to main); reviews APPROVED twice, full suite passed, branch synced and kept — 7f6ce88
- 2026-11-21 18:33 — 22 — deliver — Merged after the owner approved the merge the permission system had refused; reviews APPROVED twice, full suite passed, zones passed 3 of 3 with a display below the main one — d7010c8
- 2026-11-21 18:33 — 23 — start — launched by /relay-lite:run — 0057859
- 2026-11-21 18:49 — 23 — deliver — Merged: docs/spec records the multi-display hand checks of 2026-11-21. Reviews: round 1 CHANGES_REQUESTED, fix round, round 2 APPROVED. Full suite passed. — 019eda7
