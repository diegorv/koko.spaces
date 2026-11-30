# Ledger: arrangement-details-ui

This file is the source of truth for the progress of the [arrangement-details-ui](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run arrangement-details-ui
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
| 01 | [Saved arrangements say which workspace each display shows](issues/01-saved-arrangement-shows-workspaces.md) | none | done | issue/01-saved-arrangement-shows-workspaces (6908111a) | 2026-11-28 |
| 02 | [A saved arrangement says when it was saved and what layouts it holds](issues/02-saved-arrangement-time-and-layouts.md) | none | done | issue/02-saved-arrangement-time-and-layouts (fe8a07e7) | 2026-11-28 |

## Log

- 2026-11-28 19:57 — ledger created (1 Issues)
- 2026-11-28 19:59 — 01 — start — launched by /relay-lite:run — 5f63e823
- 2026-11-28 20:13 — 01 — deliver — shipped without a re-review: docs/manual-checks.md, docs/spec/menu-bar-and-login.md. There was one review round: round 1, APPROVED by claude (.scratch/arrangement-details-ui/work/01/review.md), with two nits. Both only touched documentation, so I fixed both in place. Nit 1 (docs/spec/menu-bar-and-l… — 6908111a
- 2026-11-28 21:11 — ledger updated (added 02)
- 2026-11-28 21:11 — 02 — start — launched by /relay-lite:run — 7f7f8084
- 2026-11-28 21:37 — 02 — deliver — Review round 1 (claude): APPROVED, with 3 minor findings and 1 nit. A fix round then ran in deliver. - Finding 1 (minor), fixed: `arrangement show` now stops its option scan at `--` and treats what follows as operands, the same way `MutationFlags.read` does (Sources/KokoCore/Command/CommandParser.s… — fe8a07e7
