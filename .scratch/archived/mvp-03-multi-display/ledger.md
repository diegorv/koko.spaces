# Ledger: mvp-03-multi-display

This file is the source of truth for the progress of the [mvp-03-multi-display](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run mvp-03-multi-display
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
| 01 | [ADR-0010 records a workspace per display](issues/01-adr-0010-a-workspace-per-display.md) | none | done | issue/01-adr-0010-a-workspace-per-display (b5d94d3) | 2026-11-22 |
| 02 | [The desk is kept per display, with one display today](issues/02-the-desk-is-kept-per-display.md) | 01 | done | issue/02-the-desk-is-kept-per-display (96b3d7e) | 2026-11-22 |
| 03 | [Every connected display shows a workspace](issues/03-every-display-shows-a-workspace.md) | 02 | done | issue/03-every-display-shows-a-workspace (e13477b) | 2026-11-22 |
| 04 | [Windows on every display are members with free placements](issues/04-windows-on-every-display-are-members.md) | 03 | done | issue/04-windows-on-every-display-are-members (ce8be58) | 2026-11-22 |
| 05 | [Hidden windows park at their own display's corner](issues/05-hidden-windows-park-at-their-own-display.md) | 04 | done | issue/05-hidden-windows-park-at-their-own-display (8a9c40d) | 2026-11-22 |
| 06 | [Moving a window to another display moves its workspace](issues/06-moving-a-window-to-another-display-moves-its-workspace.md) | 05 | done | issue/06-moving-a-window-to-another-display-moves-its-workspace (875e57a) | 2026-11-22 |
| 07 | [Display changes keep each display's workspace](issues/07-display-changes-keep-each-displays-workspace.md) | 06 | done | issue/07-display-changes-keep-each-displays-workspace (64ed95c) | 2026-11-22 |
| 08 | [The core names a display for every workspace read](issues/08-the-core-names-a-display-for-every-workspace-read.md) | 07 | done | issue/08-the-core-names-a-display-for-every-workspace-read (3f05369) | 2026-11-22 |
| 09 | [Switching, back and ⌘Tab act on the focused display](issues/09-switching-acts-on-the-focused-display.md) | 08 | done | issue/09-switching-acts-on-the-focused-display (613f31a) | 2026-11-22 |
| 10 | [Send, delete and cycle act per display](issues/10-send-delete-and-cycle-per-display.md) | 09 | done | issue/10-send-delete-and-cycle-per-display (c8e4ed1) | 2026-11-22 |
| 11 | [Status menu, bar snapshot and koko state show every display](issues/11-menu-bar-and-koko-state-per-display.md) | 09 | done | issue/11-menu-bar-and-koko-state-per-display (a6adcee) | 2026-11-22 |
| 12 | [A zone layout follows its workspace to any display](issues/12-a-zone-layout-follows-its-workspace.md) | 10, 11 | done | issue/12-a-zone-layout-follows-its-workspace (a9cd124) | 2026-11-22 |
| 13 | [Snap, zone overlay and focus border work on every display](issues/13-snap-overlay-and-border-on-every-display.md) | 12 | done | issue/13-snap-overlay-and-border-on-every-display (f4311ce) | 2026-11-22 |
| 14 | [Build mode, new workspace and templates act on the focused display](issues/14-build-mode-on-the-focused-display.md) | 13 | done | issue/14-build-mode-on-the-focused-display (05c40b6) | 2026-11-22 |
| 15 | [The build panel and the name prompt open on their display](issues/15-the-build-panel-and-name-prompt-open-on-their-display.md) | 14 | done | issue/15-the-build-panel-and-name-prompt-open-on-their-display (7ac873d) | 2026-11-22 |
| 16 | [Moving a zone divider works on any display](issues/16-divider-resize-on-any-display.md) | 13 | done | issue/16-divider-resize-on-any-display (da29fc9) | 2026-11-22 |
| 17 | [The spec records the two-display hand checks of MVP 03](issues/17-two-display-hand-check-and-spec.md) | 15, 16, 18, 19, 20, 21, 22, 23, 24, 25 | wontfix | | |
| 18 | [⌘Tab to a parked window works with the other display focused](issues/18-cmd-tab-to-a-parked-window-with-the-other-display-focused.md) | none | done | issue/18-cmd-tab-to-a-parked-window-with-the-other-display-focused (aa752dc) | 2026-11-22 |
| 19 | [The focused window keeps the hotkeys when it crosses displays](issues/19-the-focused-window-keeps-the-hotkeys-across-displays.md) | none | done | issue/19-the-focused-window-keeps-the-hotkeys-across-displays (3718b55) | 2026-11-22 |
| 20 | [The smoke checks use the owner's real apps](issues/20-smoke-checks-use-real-apps.md) | none | done | issue/20-smoke-checks-use-real-apps (f8c69bd) | 2026-11-22 |
| 21 | [A focused window that crosses displays keeps the hotkeys on the real Mac](issues/21-issue-19-holds-on-the-real-mac.md) | none | done | issue/21-issue-19-holds-on-the-real-mac (fa62bd1) | 2026-11-22 |
| 22 | [A click on a display's bare desktop makes it the focused display](issues/22-a-desktop-click-focuses-its-display.md) | none | done | issue/22-a-desktop-click-focuses-its-display (8cd19d8) | 2026-11-22 |
| 23 | [The smoke's Terminal setup leaves one window, its own](issues/23-smoke-setup-owns-one-terminal-window.md) | none | done | issue/23-smoke-setup-owns-one-terminal-window (24ac712) | 2026-11-22 |
| 24 | [No window sits over the bar](issues/24-no-window-sits-over-the-bar.md) | none | done | issue/24-no-window-sits-over-the-bar (c070064) | 2026-11-22 |
| 25 | [The smoke suite runs the owner's day](issues/25-smoke-checks-the-owners-day.md) | none | wontfix | | |

## Log

- 2026-11-21 23:15 — ledger created (17 Issues)
- 2026-11-22 00:37 — 01 — start — launched by /relay-lite:run — ab1e6c0
- 2026-11-22 00:45 — 01 — deliver — ADR-0010, ADR-0003/0007 status, UX and future-candidates marks, glossary; round 1 APPROVED (3 nits fixed), round 2 APPROVED; 454 tests pass — b5d94d3
- 2026-11-22 00:45 — 02 — start — launched by /relay-lite:run — 16280a4
- 2026-11-22 01:11 — 02 — deliver — desk keyed per display, schema 2 refuses v1 (set aside to state.json.bad); round 1 APPROVED (fixes), round 2 APPROVED; 464 tests pass; manual install check open — 96b3d7e
- 2026-11-22 01:11 — 03 — start — launched by /relay-lite:run — d915bbd
- 2026-11-22 01:42 — 03 — deliver — every connected display shows a workspace; round 1 APPROVED (fix round), round 2 APPROVED; 483 tests pass; manual check open — e13477b
- 2026-11-22 01:42 — 04 — start — launched by /relay-lite:run — 00b4e67
- 2026-11-22 02:22 — 04 — deliver — windows on every display are members with free placements; round 1 APPROVED (6 findings fixed), round 2 APPROVED (drag status line in displays.md left); 506 tests pass; manual check open — ce8be58
- 2026-11-22 02:22 — 05 — start — launched by /relay-lite:run — c2bf276
- 2026-11-22 02:49 — 05 — deliver — hidden windows park at their own display's corner; round 1 APPROVED (fix round), round 2 APPROVED; 513 tests pass; spec wording fixed in fd4b5fb; manual check open — 8a9c40d
- 2026-11-22 02:49 — 06 — start — launched by /relay-lite:run — aba0901
- 2026-11-22 03:19 — 06 — deliver — a window moved to another display moves its workspace; round 1 APPROVED (fix round), round 2 APPROVED (1 nit left); 524 tests pass; manual check open — 875e57a
- 2026-11-22 03:19 — 07 — start — launched by /relay-lite:run — 2b72f32
- 2026-11-22 04:00 — 07 — deliver — display changes keep each display's workspace; round 1 APPROVED (fix round), round 2 APPROVED (1 nit); 543 tests pass; manual unplug/lid check open — 64ed95c
- 2026-11-22 04:00 — 08 — start — launched by /relay-lite:run — 2ccf506
- 2026-11-22 04:14 — 08 — deliver — blocked: focusedDisplay set by every pointer .down breaks DragTrackerTests/DropTests state == before, and the Issue forbids changing assertions — 9ab3051
- 2026-11-22 07:46 — 08 — start — launched by /relay-lite:run — 992c4be
- 2026-11-22 07:58 — 08 — deliver — every workspace read and switch names its display, focusedDisplay kept unread; round 1 APPROVED (fix round), round 2 APPROVED; 549 tests pass; smoke on arrangement A open — 3f05369
- 2026-11-22 07:59 — 09 — start — launched by /relay-lite:run — f4eebd5
- 2026-11-22 08:42 — 09 — deliver — switch, back and Cmd-Tab act on the focused display; round 1 APPROVED (fix round), round 2 APPROVED; 565 tests pass; manual check open — 613f31a
- 2026-11-22 08:42 — 10 — start — launched by /relay-lite:run — 37aca5f
- 2026-11-22 08:52 — ledger updated (added 18)
- 2026-11-22 08:52 — ledger updated (blocked by of 17)
- 2026-11-22 09:13 — 10 — deliver — send, delete and cycle act per display; round 1 CHANGES_REQUESTED, fix round, round 2 APPROVED (1 nit rejected); 579 tests pass; manual check open — c8e4ed1
- 2026-11-22 09:13 — 11 — start — launched by /relay-lite:run — dbdcdd8
- 2026-11-22 09:28 — ledger updated (added 19; blocked by of 17)
- 2026-11-22 09:42 — 11 — deliver — status menu, bar snapshot and koko state show every display; round 1 APPROVED (fix round), round 2 APPROVED; 586 tests pass; manual check open — a6adcee
- 2026-11-22 09:42 — 12 — start — launched by /relay-lite:run — fe4df11
- 2026-11-22 10:05 — 12 — deliver — one zone layout per workspace follows it to any display, schema 3 refuses v2; round 1 APPROVED (2 nits), round 2 APPROVED; 595 tests pass; manual check open — a9cd124
- 2026-11-22 10:05 — 13 — start — launched by /relay-lite:run — f69b773
- 2026-11-22 10:34 — 13 — deliver — snap, zone overlay and focus border on the display under the cursor; round 1 CHANGES_REQUESTED, fixes, rounds 2 and 3 APPROVED; 606 tests pass; manual check open — f4311ce
- 2026-11-22 10:34 — 14 — start — launched by /relay-lite:run — 2721b1c
- 2026-11-22 11:11 — 14 — deliver — build mode, new workspace and templates act on the focused display; round 1 APPROVED (fix round), round 2 APPROVED; 637 tests pass; manual check open — 05c40b6
- 2026-11-22 11:11 — 15 — start — launched by /relay-lite:run — 292b553
- 2026-11-22 11:30 — 15 — deliver — blocked: re-review CHANGES_REQUESTED, an open Rename prompt moves and takes the keyboard when the focused display changes (NamePromptController.swift:71) — 051901b
- 2026-11-22 11:31 — 16 — start — launched by /relay-lite:run — be862cd
- 2026-11-22 11:49 — 16 — deliver — moving a zone divider works on any display; round 1 APPROVED (fix round), round 2 APPROVED (1 nit left for 17); 640 tests pass; manual check open — da29fc9
- 2026-11-22 11:49 — 15 — start — launched by /relay-lite:run — 82b40d0
- 2026-11-22 11:59 — 15 — deliver — build panel and name prompt open on their display; retry after the prompt-placement fix (602d68c); round 1 APPROVED (fix round), round 2 APPROVED (1 nit); 640 tests pass; manual check open — 7ac873d
- 2026-11-22 11:59 — 18 — start — launched by /relay-lite:run — 0000cd7
- 2026-11-22 12:22 — ledger updated (added 20; blocked by of 17)
- 2026-11-22 12:24 — 18 — deliver — the post-scan activation names the app frontmost at the scan, so Cmd-Tab to a parked window works with the AW focused; rounds 1 and 2 APPROVED; 640 tests pass; manual check open — aa752dc
- 2026-11-22 12:24 — 19 — start — launched by /relay-lite:run — fa64c71
- 2026-11-22 12:42 — 19 — deliver — a focused window that crosses displays becomes lastFocused there and moves the focused display; round 1 APPROVED (3 findings fixed), round 2 APPROVED; 644 tests pass; manual check open — 3718b55
- 2026-11-22 12:42 — 20 — start — launched by /relay-lite:run — cbd778c
- 2026-11-22 12:44 — ledger updated (added 21; blocked by of 17)
- 2026-11-22 13:16 — 20 — deliver — smoke checks drive the owner's real apps and teardown closes only what they opened; round 1 CHANGES_REQUESTED, fixes, rounds 2 and 3 APPROVED; 644 tests pass; manual run open — f8c69bd
- 2026-11-22 13:16 — 21 — start — launched by /relay-lite:run — 39d316f
- 2026-11-22 13:56 — 21 — deliver — a focused window that crosses displays keeps the hotkeys with the real event order; round 1 CHANGES_REQUESTED, fix round, round 2 APPROVED; 647 tests pass; manual check open — fa62bd1
- 2026-11-22 14:22 — ledger updated (added 22, 23; blocked by of 17)
- 2026-11-22 14:24 — 22 — start — launched by /relay-lite:run — fb4906d
- 2026-11-22 14:56 — 22 — deliver — a click on a display's bare desktop focuses it even when another app had the keyboard; round 1 CHANGES_REQUESTED, fix round, round 2 APPROVED; 651 tests pass; manual check open — 8cd19d8
- 2026-11-22 14:56 — 23 — start — launched by /relay-lite:run — c9f6907
- 2026-11-22 15:21 — 23 — deliver — the smoke owns its Terminal window, fails on an extra one and times out AppleScript at 10 s; round 1 CHANGES_REQUESTED, fixes, rounds 2 and 3 APPROVED; 651 tests pass; manual run open — 24ac712
- 2026-11-22 15:47 — ledger updated (added 24; blocked by of 17)
- 2026-11-22 15:47 — 24 — start — launched by /relay-lite:run — 1d53ee4
- 2026-11-22 15:49 — ledger updated (added 25; blocked by of 17)
- 2026-11-22 16:27 — 24 — deliver — free windows over the bar band move below it, shortened to fit; rounds 1 and 2 APPROVED; 662 tests pass; manual check open — c070064
- 2026-11-28 19:41 — ledger updated (wontfix 17, 25)
