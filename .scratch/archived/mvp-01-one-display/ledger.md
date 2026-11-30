# Ledger: mvp-01-one-display

This file is the source of truth for the progress of the [mvp-01-one-display](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run mvp-01-one-display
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
| 01 | [Package scaffold, ported zone geometry, checks and signed install](issues/01-package-scaffold-and-checks.md) | none | done | issue/01-package-scaffold-and-checks (292a458) | 2026-11-17 |
| 02 | [The menu bar shows Workspace 1](issues/02-menu-bar-shows-workspace-1.md) | 01 | done | issue/02-menu-bar-shows-workspace-1 (4d5b4ef) | 2026-11-17 |
| 03 | [Accessibility onboarding with no restart](issues/03-accessibility-onboarding.md) | 02 | done | issue/03-accessibility-onboarding (b1e18da) | 2026-11-17 |
| 04 | [Which windows koko manages, and first launch with windows, on the fake window system](issues/04-eligibility-and-first-launch-on-fakes.md) | 03 | done | issue/04-eligibility-and-first-launch-on-fakes (007b4b2) | 2026-11-17 |
| 05 | [Open windows join Workspace 1, through the live scan](issues/05-open-windows-join-workspace-1.md) | 04 | done | issue/05-open-windows-join-workspace-1 (dc51d2d) | 2026-11-18 |
| 06 | [Debug submenu with platform probes](issues/06-debug-submenu-with-platform-probes.md) | 05 | done | issue/06-debug-submenu-with-platform-probes (9a1028d) | 2026-11-18 |
| 07 | [Platform check on this Mac](issues/07-platform-check-on-this-mac.md) | 06 | done | | 2026-11-18 |
| 08 | [Membership follows windows as they open, close and move](issues/08-membership-follows-windows.md) | 05 | done | issue/08-membership-follows-windows (93852f2) | 2026-11-18 |
| 09 | [The runtime state survives a relaunch](issues/09-runtime-state-survives-relaunch.md) | 07, 08 | done | issue/09-runtime-state-survives-relaunch (7daa59b) | 2026-11-18 |
| 10 | [New workspace and switching in the core, with parking geometry](issues/10-switching-in-the-core-with-parking.md) | 09 | done | issue/10-switching-in-the-core-with-parking (161c5f1) | 2026-11-18 |
| 11 | [Switching moves real windows, from the menu](issues/11-switching-moves-real-windows.md) | 07, 10 | done | issue/11-switching-moves-real-windows (9965164) | 2026-11-18 |
| 12 | [Switching survives rapid presses, crashes, quits, logouts and stubborn apps](issues/12-switching-survives-crashes-quits-and-stubborn-apps.md) | 11 | done | issue/12-switching-survives-crashes-quits-and-stubborn-apps (d49acac) | 2026-11-18 |
| 13 | [Hotkeys to switch, send and create workspaces](issues/13-hotkeys-switch-and-send.md) | 07, 11 | done | issue/13-hotkeys-switch-and-send (6087ffb) | 2026-11-18 |
| 14 | [Drag tracking and drop rules in the core](issues/14-drag-tracking-and-drop-rules.md) | 10 | done | issue/14-drag-tracking-and-drop-rules (1f0e8fc) | 2026-11-18 |
| 15 | [Zones on every drag, on the real desktop](issues/15-zones-on-every-drag.md) | 07, 11, 14 | done | issue/15-zones-on-every-drag (875f40f) | 2026-11-18 |
| 16 | [Build mode with templates](issues/16-build-mode-with-templates.md) | 07, 13, 15 | done | issue/16-build-mode-with-templates (518f62c) | 2026-11-18 |
| 17 | [New workspace flow: name prompt into build mode](issues/17-new-workspace-name-prompt.md) | 16 | done | issue/17-new-workspace-name-prompt (b233be0) | 2026-11-18 |
| 18 | [⌘Tab and the Dock follow the window](issues/18-cmd-tab-and-dock-follow-the-window.md) | 11 | done | issue/18-cmd-tab-and-dock-follow-the-window (a5d876a) | 2026-11-18 |
| 19 | [Launch at login](issues/19-launch-at-login.md) | 03 | done | issue/19-launch-at-login (b32f38c) | 2026-11-18 |
| 20 | [Show all, rename and delete, and the complete menu](issues/20-show-all-rename-delete.md) | 17, 19 | done | issue/20-show-all-rename-delete (4bc969f) | 2026-11-18 |
| 21 | [Display changes keep the desk](issues/21-display-changes-keep-the-desk.md) | 08, 11 | done | issue/21-display-changes-keep-the-desk (672e2ad) | 2026-11-18 |
| 22 | [Random sequences for the Engine](issues/22-engine-random-sequences.md) | 12, 18, 20, 21 | done | issue/22-engine-random-sequences (27bcd33) | 2026-11-18 |
| 23 | [Boot session from the boot session uuid](issues/23-boot-session-from-the-boot-session-uuid.md) | none | done | issue/23-boot-session-from-the-boot-session-uuid (5362f74) | 2026-11-18 |
| 24 | [A switch always focuses a shown member](issues/24-switch-focuses-a-shown-member.md) | none | done | issue/24-switch-focuses-a-shown-member (f9967a0) | 2026-11-18 |
| 25 | [Quit cancels a pending title write](issues/25-quit-cancels-a-pending-title-write.md) | none | done | issue/25-quit-cancels-a-pending-title-write (f092b7c) | 2026-11-18 |
| 26 | [A cancelled scheduled call never runs](issues/26-a-cancelled-scheduled-call-never-runs.md) | none | done | issue/26-a-cancelled-scheduled-call-never-runs (1853e43) | 2026-11-18 |
| 27 | [Esc cancels Rename… in build mode](issues/27-esc-cancels-rename-in-build-mode.md) | none | done | issue/27-esc-cancels-rename-in-build-mode (7450f4e) | 2026-11-18 |
| 28 | [No announcement before the first launch](issues/28-no-announcement-before-the-first-launch.md) | none | done | issue/28-no-announcement-before-the-first-launch (c240736) | 2026-11-18 |
| 29 | [Menu rows added on open are not cut off](issues/29-menu-rows-added-on-open-are-not-cut-off.md) | none | wontfix | | |

## Log

- 2026-11-17 21:16 — ledger created (21 Issues)
- 2026-11-17 21:18 — 01 — start — launched by /relay-lite:run — 729fc42
- 2026-11-17 21:35 — 01 — deliver — merged: scaffold, zone geometry, checks, signed install; review APPROVED, round-1 nits fixed, re-review APPROVED; suite 33 tests passed — 292a458
- 2026-11-17 22:27 — 02 — start — launched by /relay-lite:run — eb21796
- 2026-11-17 22:50 — 02 — deliver — merged: menu bar shows Workspace 1; review APPROVED, 4 minor/nit fixed, re-review APPROVED; suite 69 tests passed; menu bar look not hand-checked — 4d5b4ef
- 2026-11-17 22:50 — 03 — start — launched by /relay-lite:run — 4392ce5
- 2026-11-17 23:18 — 03 — deliver — merged: accessibility onboarding with no restart; review CHANGES_REQUESTED, fixed, re-review APPROVED; suite passed; .deliverImmediately on LSUIElement left for manual check — b1e18da
- 2026-11-17 23:19 — 04 — start — launched by /relay-lite:run — e0844dd
- 2026-11-17 23:40 — 04 — deliver — merged: window eligibility and first launch on fakes; review APPROVED, test-only fixes, re-review APPROVED; suite 111 tests passed — 007b4b2
- 2026-11-17 23:40 — 05 — start — launched by /relay-lite:run — 2167d25
- 2026-11-18 00:15 — 05 — deliver — merged: open windows join Workspace 1 via live scan; review APPROVED, fixes, re-review APPROVED (1 nit: EngineTests hang test margin); suite 120 tests passed; live scan not run on a real Mac — dc51d2d
- 2026-11-18 00:15 — 06 — start — launched by /relay-lite:run — 57579c5
- 2026-11-18 00:35 — 06 — deliver — merged: debug submenu with platform probes; review CHANGES_REQUESTED, fixed, re-review APPROVED; suite 140 tests passed; app not run by hand — 9a1028d
- 2026-11-18 00:36 — 08 — start — launched by /relay-lite:run — ed2f41d
- 2026-11-18 01:13 — 08 — deliver — merged: membership follows windows; review CHANGES_REQUESTED (6 findings fixed), re-review APPROVED (2 nits deferred); suite 173 tests passed; live triggers not run on a real Mac — 93852f2
- 2026-11-18 01:13 — 19 — start — launched by /relay-lite:run — 96074ba
- 2026-11-18 01:26 — 19 — deliver — merged: launch at login; review APPROVED (4 findings: 2 fixed, 1 rejected, 1 accepted), re-review APPROVED; suite 182 tests passed; real login item on a Mac not checked — b32f38c
- 2026-11-18 09:34 — 07 — start — platform check run by the human — 1d09d63
- 2026-11-18 09:34 — 07 — deliver — platform check by the human: facts 1-7 pass; 8 tiling keys confirmed but the menu row is not re-read on open (decision before 15) — 17578f6
- 2026-11-18 10:42 — 09 — start — launched by /relay-lite:run — b02e140
- 2026-11-18 11:12 — 09 — deliver — merged: runtime state survives a relaunch; review APPROVED, fixes, re-review APPROVED; suite 218 tests passed; boot-session source (kern.boottime vs bootsessionuuid) left for the user; live single-instance handover for the release gate — 7daa59b
- 2026-11-18 11:12 — 10 — start — launched by /relay-lite:run — 0dea3a5
- 2026-11-18 11:39 — 10 — deliver — merged: switching and new workspace in the core, with parking; review APPROVED, 5 fixes, re-review APPROVED; suite 235 tests passed — 161c5f1
- 2026-11-18 11:40 — 11 — start — launched by /relay-lite:run (parallel with 14) — 65cea32
- 2026-11-18 11:40 — 14 — start — launched by /relay-lite:run (parallel with 11) — 65cea32
- 2026-11-18 11:57 — 11 — deliver — merged: switching moves real windows from the menu; review APPROVED, 3 fixes, re-review APPROVED; suite 245 tests passed — 9965164
- 2026-11-18 12:06 — 14 — deliver — merged: drag tracking and drop rules in the core; review CHANGES_REQUESTED, fixed, re-review APPROVED; rebased onto 11, full suite on main after both: 272 tests passed — 1f0e8fc
- 2026-11-18 12:07 — 12 — start — launched by /relay-lite:run — 99de9af
- 2026-11-18 12:45 — ledger updated (added 22)
- 2026-11-18 12:52 — 12 — deliver — merged: switching survives rapid presses, crashes, quits and stubborn apps; review CHANGES_REQUESTED (1 blocker), fixed, re-reviews APPROVED; suite 291 tests passed — d49acac
- 2026-11-18 12:52 — 13 — start — launched by /relay-lite:run — 6a8c8ee
- 2026-11-18 13:17 — 13 — deliver — merged: hotkeys to switch, send and create workspaces; review APPROVED, fixes, re-review APPROVED; suite 306 tests passed; real key presses not hand-checked — 6087ffb
- 2026-11-18 13:18 — 15 — start — launched by /relay-lite:run — 02a3e80
- 2026-11-18 13:38 — 15 — deliver — merged: zones on every drag on the real desktop, tiling row re-read on menu open; review APPROVED, fixes, re-review APPROVED; suite 319 tests passed; known limit: zones can stay up with no drag; real tap, panels and fades not hand-checked — 875f40f
- 2026-11-18 13:38 — 16 — start — launched by /relay-lite:run — 6329af8
- 2026-11-18 14:02 — 16 — deliver — merged: build mode with templates; review APPROVED, fixes, re-review APPROVED (1 nit open: stale doc comment BuildModePanelView.swift:7); suite 344 tests passed — 518f62c
- 2026-11-18 14:02 — 17 — start — launched by /relay-lite:run — 00cdd2e
- 2026-11-18 14:35 — 17 — deliver — merged: new workspace flow, name prompt into build mode; review APPROVED, fixes, re-review APPROVED; suite 357 tests passed; prompt re-open guard checked only by the release gate — b233be0
- 2026-11-18 14:35 — 18 — start — launched by /relay-lite:run — d3272c3
- 2026-11-18 15:03 — 18 — deliver — merged: cmd-Tab and the Dock follow the window; review APPROVED, fixes, re-review APPROVED; suite 369 tests passed; known limit: a stale post-scan activation — a5d876a
- 2026-11-18 15:04 — 20 — start — launched by /relay-lite:run — c3b6568
- 2026-11-18 15:30 — 20 — deliver — merged: show all, rename and delete, complete menu; review APPROVED, fixes, re-review APPROVED (1 nit open); suite 395 tests passed after a LaunchAtLogin test fix; decision left to the human: per-workspace Delete submenu vs delete after switching — 4bc969f
- 2026-11-18 15:30 — 21 — start — launched by /relay-lite:run — 7d069b2
- 2026-11-18 16:04 — 21 — deliver — merged: display changes keep the desk; review CHANGES_REQUESTED, fixed, re-review APPROVED; suite 403 tests passed; not run with real displays plugged in — 672e2ad
- 2026-11-18 16:04 — 22 — start — launched by /relay-lite:run — f1beb02
- 2026-11-18 16:55 — 22 — deliver — merged: random sequences for the Engine; found and fixed 4 window-system reads after a revocation; review APPROVED, fixes, re-review APPROVED; suite 410 tests passed — 27bcd33
- 2026-11-18 21:15 — ledger updated (added 23, 24)
- 2026-11-18 21:15 — 23 — start — launched by /relay-lite:run — 7188957
- 2026-11-18 21:23 — 23 — deliver — merged; review rounds 1 and 2 APPROVED (claude); full suite 135 + 281 passed, 0 failures — 5362f74
- 2026-11-18 21:23 — 24 — start — launched by /relay-lite:run — 54e0aa3
- 2026-11-18 21:36 — 24 — deliver — merged; review rounds 1 and 2 APPROVED (claude); full suite 135 + 284 passed, 0 failures — f9967a0
- 2026-11-18 22:47 — ledger updated (added 25, 26, 27, 28, 29)
- 2026-11-18 22:51 — 25 — start — launched by /relay-lite:run — 20cc279
- 2026-11-18 22:59 — 25 — deliver — merged; review rounds 1 and 2 APPROVED (claude); full suite 136 + 284 passed, 0 failures — f092b7c
- 2026-11-18 22:59 — 26 — start — launched by /relay-lite:run — 2009ade
- 2026-11-18 23:08 — 26 — deliver — merged; review rounds 1 and 2 APPROVED (claude); full suite 137 + 284 passed, 0 failures — 1853e43
- 2026-11-18 23:09 — 27 — start — launched by /relay-lite:run — 67a0963
- 2026-11-18 23:34 — 27 — deliver — merged; review round 1 CHANGES_REQUESTED, round 2 APPROVED (claude); full suite 139 + 284 passed, 0 failures; hand check in the app not done — 7450f4e
- 2026-11-18 23:34 — 28 — start — launched by /relay-lite:run — f026022
- 2026-11-18 23:40 — 28 — deliver — merged; review round 1 APPROVED (claude), one nit left; full suite 139 + 285 passed, 0 failures — c240736
- 2026-11-19 21:56 — ledger updated (wontfix 29)
- 2026-11-19 22:32 — release gate passed: the owner worked through the release-gate list
