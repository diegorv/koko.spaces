# Ledger: apps-come-back

This file is the source of truth for the progress of the [apps-come-back](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run apps-come-back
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
| 01 | [An app that quits, a window closed just before its quit, and a window lost across a reboot leave a waiting place](issues/01-a-quit-leaves-a-waiting-place.md) | none | done | issue/01-a-quit-leaves-a-waiting-place (96b039ce) | 2026-12-01 |
| 02 | [A window closed just before its app quits, and a window lost across a reboot, leave a place](issues/02-places-survive-a-close-before-quit-and-a-reboot.md) | 01 | wontfix | | |
| 03 | [Apps opened before koko come back at koko's launch](issues/03-apps-opened-before-koko-come-back-at-launch.md) | 01, 08 | done | issue/03-apps-opened-before-koko-come-back-at-launch (675c9e21) | 2026-12-01 |
| 04 | [Windows that reopen while koko runs fill their places](issues/04-windows-that-reopen-while-koko-runs-fill-their-places.md) | 03, 08 | done | issue/04-windows-that-reopen-while-koko-runs-fill-their-places (249c97b8) | 2026-12-01 |
| 05 | [A window that comes back off-screen fills its place, and a torn-off tab never fills](issues/05-strays-and-torn-off-tabs.md) | 04, 06 | done | issue/05-strays-and-torn-off-tabs (6a910b31) | 2026-12-01 |
| 06 | [A window that fills a place and vanishes during its app's start gives the place back](issues/06-a-filled-window-that-vanishes-during-startup-gives-its-place-back.md) | 04 | done | issue/06-a-filled-window-that-vanishes-during-startup-gives-its-place-back (3099b4c2) | 2026-12-01 |
| 07 | [A workspace with waiting places stays reserved through display changes, saves and rules](issues/07-a-workspace-with-waiting-places-is-kept.md) | 04 | done | issue/07-a-workspace-with-waiting-places-is-kept (0ddbad48) | 2026-12-01 |
| 08 | [`koko state` and the Settings window show waiting places](issues/08-koko-state-and-settings-show-waiting-places.md) | 01 | done | issue/08-koko-state-and-settings-show-waiting-places (cfcae549) | 2026-12-01 |
| 09 | [The dead skeleton goes: a member always has a window](issues/09-the-dead-skeleton-goes.md) | 05, 06, 07, 08 | done | issue/09-the-dead-skeleton-goes (211e2482) | 2026-12-01 |
| 10 | [An activation right after koko parks a new window does not bring the desk to it](issues/10-an-activation-right-after-an-arrival-park-is-ignored.md) | 06 | wontfix | | |

## Log

- 2026-11-30 23:01 — ledger created (9 Issues)
- 2026-11-30 23:08 — ledger updated (blocked by of 04, 07, 09)
- 2026-12-01 11:21 — 01 — start — launched by /relay-lite:run — 616dae27
- 2026-12-01 11:28 — ledger updated (added 10; title of 01; blocked by of 03, 05, 07, 09; wontfix 02)
- 2026-12-01 12:03 — 01 — deliver — Review round 1: APPROVED (.scratch/apps-come-back/work/01/review.md, by claude), with 1 minor finding and 2 nits. This fix round dealt with them as follows. - Fixed minor 1: added WaitingPlaceTests `with a 0 s validity a place outlives the observation of its quit and is deleted at the next`. With w… — 96b039ce
- 2026-12-01 12:03 — 08 — start — launched by /relay-lite:run — 96b039ce
- 2026-12-01 12:20 — 08 — deliver — Review round 1: APPROVED (.scratch/apps-come-back/work/08/review.md, by claude), no blocker, major or minor findings. Nothing was fixed. I tried a comment-only fix for nit 3 (the e2e/src/safety/fake-desk.ts header). relay after-review counted it as code, so I undid it rather than trigger a re-revie… — cfcae549
- 2026-12-01 12:20 — 03 — start — launched by /relay-lite:run — cfcae549
- 2026-12-01 12:58 — 03 — deliver — Review round 1 (claude, .scratch/apps-come-back/work/03/review.md): APPROVED with 2 minor findings. This fix round fixed one finding and rejected the other. - Finding 2 (fixed): the two reboot tests in Tests/KokoCoreTests/RelaunchTests.swift only checked a prefix of the effects, their count and the… — 675c9e21
- 2026-12-01 12:58 — 04 — start — launched by /relay-lite:run — 675c9e21
- 2026-12-01 13:44 — 04 — deliver — Review round 1 (claude, .scratch/apps-come-back/work/04/review.md): APPROVED with one minor finding and one nit. Both are fixed. 1. minor, fixed: FillWhileRunningTests now has "a window filled into an accordion zone takes the last edge, restored once". In it, Chrome and Notes share vertical zone 1 … — 249c97b8
- 2026-12-01 13:44 — 06 — start — launched by /relay-lite:run — 249c97b8
- 2026-12-01 14:37 — 06 — deliver — Review round 1 (claude): APPROVED with 4 minor findings. I fixed all four. There were no nits. 1. Fixed. moveIntoReturnedPlaces now skips a returned place whose placeClock.validUntil is at or before the observation's time, as fillPlaces does. The new test `a window does not move into a returned pla… — 3099b4c2
- 2026-12-01 17:38 — ledger updated (blocked by of 05, 07, 09; wontfix 10)
- 2026-12-01 18:02 — 07 — start — launched by hand at the owner's request: relay next refused while focus-border-crossing/00, with no Files line, was running — 425e6930
- 2026-12-01 18:02 — 07 — deliver — Review round 1 (claude): APPROVED, with one minor finding. Fixed finding 1 (minor, WaitingPlacesElsewhereTests.swift): the quit case of `a save and koko's quit carry each place's zone and free placement` now asserts `state.savedArrangement?.savedAt == later` after the quit or save. With the save in… — 0ddbad48
- 2026-12-01 18:32 — 05 — start — launched by /relay-lite:run — 157191ef
- 2026-12-01 19:03 — 05 — deliver — no findings to fix Reviews: round 1: CHANGES_REQUESTED (.scratch/apps-come-back/work/05/review.md, by claude); round 2: APPROVED (.scratch/apps-come-back/work/05/review-2.md, by claude) ticked 10 of 10 criteria sync rebased, merge merged — 6a910b31
- 2026-12-01 19:03 — 09 — start — launched by /relay-lite:run — 6a910b31
- 2026-12-01 19:28 — 09 — deliver — Sources/KokoCore/Workspace/WorkspaceState+Activated.swift: a conflict rebasing issue/09-the-dead-skeleton-goes onto origin/main; a person must rebase the branch, and the result needs a new review — 3a292563
- 2026-12-01 19:39 — 09 — deliver — delivered by hand: rebased over main's 3a292563 (kept main's deletion of refocus(after:)), build, lint and full suite passed, a fresh Opus review of the resolution approved, then deliver merge — 211e2482
