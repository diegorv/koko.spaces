# Ledger: mvp-02-apps-come-back

This file is the source of truth for the progress of the [mvp-02-apps-come-back](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run mvp-02-apps-come-back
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
| 01 | [Closed apps stay in the workspace as missing apps](issues/01-closed-apps-stay-as-missing-members.md) | none | todo | | |
| 02 | [A new window fills its waiting zone](issues/02-new-window-fills-its-waiting-zone.md) | 01 | todo | | |
| 03 | [Relaunch re-matches instead of forgetting](issues/03-relaunch-re-matches-instead-of-forgetting.md) | 01, 09 | todo | | |
| 04 | [Entering a workspace offers or launches its missing apps](issues/04-entering-a-workspace-offers-or-launches-its-missing-apps.md) | 02 | todo | | |
| 05 | [Place a tracked window in a zone](issues/05-place-a-tracked-window-in-a-zone.md) | none | todo | | |
| 06 | [A window moved to another display stays as a missing member](issues/06-a-window-moved-to-another-display-stays-missing.md) | 01, 02 | todo | | |
| 07 | [The bar snapshot lists missing apps](issues/07-the-bar-snapshot-lists-missing-apps.md) | 01 | todo | | |
| 08 | [The fingerprint grows](issues/08-the-fingerprint-grows.md) | 01 | todo | | |
| 09 | [The scored one-to-one assignment](issues/09-the-scored-one-to-one-assignment.md) | 02, 08 | todo | | |
| 10 | [A claimed app's new window fills its member and is placed](issues/10-a-claimed-apps-new-window-fills-its-member-and-is-placed.md) | 04 | todo | | |
| 11 | [The Engine launches apps in the background and times their windows](issues/11-the-engine-launches-apps-in-the-background-and-times-their-windows.md) | 10 | todo | | |
| 12 | [The missing-apps HUD has an Open button](issues/12-the-missing-apps-hud-has-an-open-button.md) | 04 | todo | | |
| 13 | ["+" with running windows, and ✕, in build mode](issues/13-plus-with-running-windows-and-remove-in-build-mode.md) | 01, 05 | todo | | |
| 14 | ["+" with an app launches it into the zone](issues/14-plus-with-an-app-launches-it-into-the-zone.md) | 11, 13 | todo | | |
| 15 | [A member left for another display is not offered or launched while its app runs](issues/15-a-member-left-for-another-display-is-not-offered-while-its-app-runs.md) | 04, 06 | todo | | |

## Log

- 2026-11-17 21:16 — ledger created (5 Issues)
- 2026-11-19 22:37 — ledger updated (added 06, 07, 08, 09, 10, 11, 12, 13, 14, 15; title of 03, 04, 05; link of 03, 04, 05; blocked by of 03, 05)
