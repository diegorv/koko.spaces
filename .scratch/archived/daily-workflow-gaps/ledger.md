# Ledger: daily-workflow-gaps

This file is the source of truth for the progress of the [daily-workflow-gaps](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run daily-workflow-gaps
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
| 01 | [A template change and back keeps each window on its side](issues/01-a-template-round-trip-keeps-each-window-on-its-side.md) | 06 | done | issue/01-a-template-round-trip-keeps-each-window-on-its-side (9f09d76) | 2026-11-22 |
| 02 | [Move the shown workspace to the other display](issues/02-move-the-shown-workspace-to-the-other-display.md) | 03 | done | issue/02-move-the-shown-workspace-to-the-other-display (597514e) | 2026-11-22 |
| 03 | [An app's new window opens in its own workspace](issues/03-an-apps-new-window-opens-in-its-workspace.md) | 04 | done | issue/03-an-apps-new-window-opens-in-its-workspace (ed791ab) | 2026-11-22 |
| 04 | [A preset seats each app in its zone](issues/04-a-preset-seats-each-app-in-its-zone.md) | 01, 05, 06 | done | issue/04-a-preset-seats-each-app-in-its-zone (3950e36) | 2026-11-22 |
| 05 | [An accordion zone](issues/05-an-accordion-zone.md) | 01, 06 | done | issue/05-an-accordion-zone (24d1e6b) | 2026-11-22 |
| 06 | [A hotkey puts the focused window in a zone](issues/06-a-hotkey-puts-the-focused-window-in-a-zone.md) | none | done | issue/06-a-hotkey-puts-the-focused-window-in-a-zone (06dc848) | 2026-11-22 |
| 07 | [A drop after a display change seen mid-drag breaks seatsInTheLayout](issues/07-a-drop-after-a-display-change-mid-drag-breaks-seats-in-the-layout.md) | none | done | issue/07-a-drop-after-a-display-change-mid-drag-breaks-seats-in-the-layout (3755a23) | 2026-11-22 |
| 08 | [A launch panel takes the seat meant for the document window](issues/08-a-launch-panel-takes-the-seat-meant-for-the-document-window.md) | none | done | issue/08-a-launch-panel-takes-the-seat-meant-for-the-document-window (b45b5e1) | 2026-11-22 |
| 09 | [The focus border sits on the right display](issues/09-the-focus-border-sits-on-the-right-display.md) | none | done | issue/09-the-focus-border-sits-on-the-right-display (44b99c7) | 2026-11-22 |
| 10 | [A closed Chrome window leaves its workspace](issues/10-a-closed-chrome-window-leaves-its-workspace.md) | none | done | issue/10-a-closed-chrome-window-leaves-its-workspace (18e6d6c) | 2026-11-22 |
| 11 | [A layout change on a tie picks the first zone](issues/11-a-layout-change-on-a-tie-picks-the-first-zone.md) | none | done | issue/11-a-layout-change-on-a-tie-picks-the-first-zone (feccd02) | 2026-11-22 |
| 12 | [Restore defaults keeps the bar top inset and the border colour](issues/12-restore-defaults-keeps-the-bar-top-inset.md) | none | done | issue/12-restore-defaults-keeps-the-bar-top-inset (8c1b397) | 2026-11-23 |
| 13 | [A wide free window keeps its width through a round trip](issues/13-a-wide-free-window-keeps-its-width-through-a-round-trip.md) | none | done | issue/13-a-wide-free-window-keeps-its-width-through-a-round-trip (aef178a) | 2026-11-23 |
| 14 | [A free window keeps the frame another app gives it](issues/14-a-free-window-keeps-the-frame-another-app-gives-it.md) | none | done | issue/14-a-free-window-keeps-the-frame-another-app-gives-it (0edbf93) | 2026-11-23 |
| 15 | [A window restored onto another display keeps its width](issues/15-a-window-restored-onto-another-display-keeps-its-width.md) | none | done | issue/15-a-window-restored-onto-another-display-keeps-its-width (bf62bf2) | 2026-11-23 |
| 16 | [koko keeps the frame an app settles on after a restore](issues/16-koko-keeps-the-frame-an-app-settles-on-after-a-restore.md) | 15 | done | issue/16-koko-keeps-the-frame-an-app-settles-on-after-a-restore (52117b6) | 2026-11-23 |
| 17 | [An app that refuses its zone size is reported](issues/17-an-app-that-refuses-its-zone-size-is-reported.md) | 16 | done | issue/17-an-app-that-refuses-its-zone-size-is-reported (cef145e) | 2026-11-23 |
| 18 | [A seated app that opens elsewhere goes to its seat](issues/18-a-seated-app-that-opens-elsewhere-goes-to-its-seat.md) | none | done | issue/18-a-seated-app-that-opens-elsewhere-goes-to-its-seat (3cd67d9) | 2026-11-23 |
| 19 | [A variant without seats spreads windows over its zones](issues/19-a-variant-without-seats-spreads-windows-over-its-zones.md) | none | done | issue/19-a-variant-without-seats-spreads-windows-over-its-zones (41216c2) | 2026-11-23 |
| 20 | [The open hand checks of daily-workflow-gaps](issues/20-the-open-hand-checks-of-daily-workflow-gaps.md) | 22, 23 | wontfix | | |
| 21 | [The open hand checks of MVP 02 and MVP 03](issues/21-the-open-hand-checks-of-mvp-02-and-mvp-03.md) | 20 | wontfix | | |
| 22 | [A switch right after a display change is not lost](issues/22-a-switch-right-after-a-display-change-is-not-lost.md) | none | done | issue/22-a-switch-right-after-a-display-change-is-not-lost (0d7d7a8) | 2026-11-23 |
| 23 | [koko logs what happens to a switch](issues/23-koko-logs-what-happens-to-a-switch.md) | none | done | issue/23-koko-logs-what-happens-to-a-switch (ac9dbec) | 2026-11-23 |

## Log

- 2026-11-22 16:35 — ledger created (6 Issues)
- 2026-11-22 16:35 — 06 — start — launched by /relay-lite:run — 4f5c1ae
- 2026-11-22 17:02 — 06 — deliver — merged as 06dc848; review APPROVED in 2 rounds (claude); full swift test passed; manual check on the owner's Mac not done (does F1-F9 need fn) — 06dc848
- 2026-11-22 17:03 — 01 — start — launched by /relay-lite:run — 644ab54
- 2026-11-22 17:53 — 01 — deliver — merged as 9f09d76; review APPROVED in 2 rounds (claude); full swift test passed; open: docs nit persistence-and-recovery.md:169, pre-existing float tie in ZoneLayout.swift:20 (Full to Thirds lands in last third); manual Mac check not done — 9f09d76
- 2026-11-22 17:53 — 05 — start — launched by /relay-lite:run — 96f7732
- 2026-11-22 18:38 — 05 — deliver — merged as 24d1e6b; review CHANGES_REQUESTED then APPROVED (claude; random-walk accordion counter made strict); full swift test 772 passed; manual Mac and multi-display check not done — 24d1e6b
- 2026-11-22 18:38 — 04 — start — launched by /relay-lite:run — a68b9ec
- 2026-11-22 19:14 — 04 — deliver — merged as 3950e36; review APPROVED in 2 rounds (claude); full swift test 804 passed; manual Mac check and smoke.sh not run — 3950e36
- 2026-11-22 19:14 — 03 — start — launched by /relay-lite:run — 3aca4d7
- 2026-11-22 19:46 — 03 — deliver — merged as ed791ab; review APPROVED in 2 rounds (claude); full swift test 833 passed; open for manual check: Picker row tap SettingsWindowView.swift:168, spec status lines to hand-checked — ed791ab
- 2026-11-22 19:46 — 02 — start — launched by /relay-lite:run — 8a3f644
- 2026-11-22 20:17 — 02 — deliver — merged as 597514e; review APPROVED in 2 rounds (claude); full swift test 847 passed; opened Issue 07 (needs-triage) for a mid-drag display-change bug; smoke.sh displays and manual Mac check not run — 597514e
- 2026-11-22 21:42 — ledger updated (added 07, 08)
- 2026-11-22 21:42 — 08 — start — launched by /relay-lite:run — cfef59a
- 2026-11-22 21:57 — 08 — deliver — merged as b45b5e1; review APPROVED in 2 rounds (claude); full swift test 851 passed; manual TextEdit check on the Mac not done — b45b5e1
- 2026-11-22 21:57 — 07 — start — launched by /relay-lite:run — 388d7f8
- 2026-11-22 22:14 — 07 — deliver — merged as 3755a23; review APPROVED in 2 rounds (claude); full swift test 852 passed; a snap joins the workspace whose zone it drops on — 3755a23
- 2026-11-22 22:37 — ledger updated (added 09, 10, 11)
- 2026-11-22 22:37 — 09 — start — launched by /relay-lite:run — 56e1193
- 2026-11-22 22:48 — 09 — deliver — merged as 44b99c7; review APPROVED in 2 rounds (claude); full swift test 852 passed; manual check in A and B not done — 44b99c7
- 2026-11-22 22:48 — 10 — start — launched by /relay-lite:run — ef851f4
- 2026-11-22 23:19 — 10 — deliver — merged as 18e6d6c; review CHANGES_REQUESTED then APPROVED (claude); a still-listed window closes after its destroyed notification; full swift test 856 passed; manual Chrome check not done — 18e6d6c
- 2026-11-22 23:19 — 11 — start — launched by /relay-lite:run — ea7def6
- 2026-11-22 23:28 — 11 — deliver — merged as feccd02; review APPROVED in 2 rounds (claude); overlap ties within a tolerance; full swift test 862 passed; manual check not done — feccd02
- 2026-11-23 05:05 — ledger updated (added 12)
- 2026-11-23 05:05 — 12 — start — launched by /relay-lite:run — 0121aab
- 2026-11-23 05:07 — 12 — stopped — stopped by the main session: scope grew to the border colour (owner); rebuilt from scratch — f285f19
- 2026-11-23 05:07 — ledger updated (title of 12)
- 2026-11-23 05:07 — 12 — start — launched by /relay-lite:run — 8568a98
- 2026-11-23 05:17 — 12 — deliver — merged as 8c1b397; review APPROVED in 2 rounds (claude); restore keeps barTopInset and focusBorderColor; full swift test 862 passed; manual check not done — 8c1b397
- 2026-11-23 07:11 — ledger updated (added 13)
- 2026-11-23 07:11 — 13 — start — launched by /relay-lite:run — 3467015
- 2026-11-23 07:33 — 13 — deliver — merged as aef178a; review CHANGES_REQUESTED then APPROVED twice (claude); a restore clears barMovedFrom; full swift test 865 passed; manual check not done — aef178a
- 2026-11-23 08:26 — ledger updated (added 14)
- 2026-11-23 08:27 — 14 — start — launched by /relay-lite:run — d033eb1
- 2026-11-23 08:57 — 14 — deliver — merged as 0edbf93; review CHANGES_REQUESTED then APPROVED twice (claude); a free placement follows observed moves except koko's own; full swift test 875 passed; manual check not done — 0edbf93
- 2026-11-23 09:58 — ledger updated (added 15, 16)
- 2026-11-23 09:59 — 15 — start — launched by /relay-lite:run — 7038b3c
- 2026-11-23 10:32 — 15 — deliver — merged as bf62bf2; review APPROVED in 2 rounds (claude); restore positions first when a window changes display; full swift test 875 passed; first deliver blocked on unpushed main commits, merged after the owner pushed; manual check not done — bf62bf2
- 2026-11-23 10:32 — 16 — start — launched by /relay-lite:run — f751788
- 2026-11-23 10:49 — 16 — deliver — merged as 52117b6; review APPROVED in 2 rounds (claude); koko keeps the frame an app settles on after a mapped restore; park-point case left as a known limitation; full swift test 882 passed; manual check not done — 52117b6
- 2026-11-23 11:08 — ledger updated (added 17, 18, 19)
- 2026-11-23 11:09 — 17 — start — launched by /relay-lite:run — bfe5ea8
- 2026-11-23 11:28 — 17 — deliver — merged as cef145e; review APPROVED in 2 rounds (claude); a zoned window that answers larger than asked is reported on the HUD; full swift test 902 passed; manual check not done — cef145e
- 2026-11-23 11:28 — 18 — start — launched by /relay-lite:run — 18eb838
- 2026-11-23 12:13 — 18 — deliver — merged as 3cd67d9; review APPROVED in 2 rounds (claude); a seated app's new window goes to its seat on the other display; full swift test 913 passed; first deliver blocked on uncommitted main changes, merged after the owner pushed; manual check not done — 3cd67d9
- 2026-11-23 12:13 — 19 — start — launched by /relay-lite:run — 20ff907
- 2026-11-23 12:33 — 19 — deliver — merged as 41216c2; review APPROVED in 2 rounds (claude); a variant change spreads unplaced zoned windows over empty zones; full swift test 920 passed; manual check not done — 41216c2
- 2026-11-23 13:49 — ledger updated (added 20, 21, 22)
- 2026-11-23 13:54 — 22 — start — launched by /relay-lite:run — 09be976
- 2026-11-23 14:37 — 22 — deliver — merged as 0d7d7a8; review CHANGES_REQUESTED then APPROVED twice (claude); a display change's re-assert parks are not capped as re-parks and a pending activation keeps its first time; full swift test 921 passed; manual check not done — 0d7d7a8
- 2026-11-23 14:48 — ledger updated (added 23; blocked by of 20)
- 2026-11-23 15:02 — 23 — start — launched by /relay-lite:run — c21477f
- 2026-11-23 15:16 — 23 — deliver — merged as ac9dbec; review CHANGES_REQUESTED then APPROVED (claude); events log lines for URL, hotkey, each processed event, HUD and dropped parks; full swift test 921 passed; manual check not done — ac9dbec
- 2026-11-28 19:51 — ledger updated (wontfix 20, 21)
