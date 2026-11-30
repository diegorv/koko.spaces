# Ledger: bar-bridge

This file is the source of truth for the progress of the [bar-bridge](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run bar-bridge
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
| 01 | [A top inset keeps windows below the bar](issues/01-top-inset-keeps-windows-below-the-bar.md) | none | done | issue/01-top-inset-keeps-windows-below-the-bar (23848e4) | 2026-11-19 |
| 02 | [The bar snapshot is a projection of the state](issues/02-desk-snapshot-projection.md) | none | done | issue/02-desk-snapshot-projection (9dd8323) | 2026-11-19 |
| 03 | [The Engine writes the snapshot and announces it](issues/03-snapshot-written-and-announced.md) | 02 | done | issue/03-snapshot-written-and-announced (ffe2c49) | 2026-11-19 |
| 04 | [A koko URL switches workspaces](issues/04-switch-url.md) | none | done | issue/04-switch-url (91b03b8) | 2026-11-19 |
| 05 | [The bar works with koko on this Mac](issues/05-bar-works-end-to-end.md) | 01, 02, 03, 04 | done | | 2026-11-19 |
| 06 | [The focus border takes the active workspace's colour](issues/06-border-color-per-workspace.md) | 03 | wontfix | | |

## Log

- 2026-11-19 15:35 — ledger created (5 Issues)
- 2026-11-19 15:35 — 01 — start — launched by /relay-lite:run — c7fd772
- 2026-11-19 15:46 — 01 — deliver — squash-merged as 23848e4; review 1 CHANGES_REQUESTED (string barTopInset from defaults, fixed in 4a53f08), review 2 APPROVED (bool nit rejected); swift test full suite 0 failures — 23848e4
- 2026-11-19 15:47 — 02 — start — launched by /relay-lite:run — 22604ee
- 2026-11-19 15:55 — 02 — deliver — squash-merged as 9dd8323; review 1 APPROVED (minor: pre-ready snapshot test added in 105be5a; window-filter test rejected, waits for MVP 02), review 2 APPROVED; full suite 0 failures — 9dd8323
- 2026-11-19 15:55 — 03 — start — launched by /relay-lite:run — e86abed
- 2026-11-19 16:22 — 03 — deliver — squash-merged as ffe2c49; review 1 APPROVED (3 fixes: snapshot built after state write, inFlight assert, bar-snapshot log category), review 2 APPROVED (nit accepted, unchanged); full suite 0 failures before rebase — ffe2c49
- 2026-11-19 16:22 — 04 — start — launched by /relay-lite:run — 54249ac
- 2026-11-19 16:31 — 04 — deliver — squash-merged as 91b03b8; review 1 APPROVED (dropped URLs logged at notice in e823443, Issue 05 note added, nit rejected), review 2 APPROVED; full suite 0 failures — 91b03b8
- 2026-11-19 19:41 — 05 — start — closed by the owner's check, no workflow — c7d9112
- 2026-11-19 19:41 — 05 — deliver — owner's check (c7d9112): checks 2-7 pass; check 1 fails in part (free windows stay under the bar), accepted as a known limit; closed without a workflow — c7d9112
- 2026-11-19 21:53 — ledger updated (added 06)
