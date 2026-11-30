# Ledger: workspace-move-swap

This file is the source of truth for the progress of the [workspace-move-swap](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run workspace-move-swap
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
| 01 | [Move hides instead of swapping, koko swap is the explicit swap, ⌃⌥⌘⇧→/⌃⌥⌘⇧← move](issues/01-move-hides-swap-is-explicit.md) | none | done | issue/01-move-hides-swap-is-explicit (32e208f) | 2026-11-24 |
| 02 | [⌃⌥⌘⇧→ and ⌃⌥⌘⇧← move the focused workspace to the next/previous display](issues/02-a-hotkey-moves-the-workspace-to-the-next-display.md) | none | done | | |
| 03 | [⌃⌥⌘→ and ⌃⌥⌘← reorder workspaces](issues/03-arrows-reorder-workspaces.md) | 01 | done | issue/03-arrows-reorder-workspaces (2ddb65d2) | 2026-11-25 |
| 04 | [koko renumber names the workspace and its new number](issues/04-koko-renumber.md) | 03 | done | issue/04-koko-renumber (bbe14443) | 2026-11-25 |

## Log

- 2026-11-24 22:33 — ledger created (3 Issues)
- 2026-11-24 22:33 — 01 — start — launched by /relay-lite:run — c1b6b7e
- 2026-11-24 23:09 — 01 — deliver — Review round 1 (review.md): APPROVED with one minor finding and three nits, so a fix round ran. Fixes from that review's Resolution: the `EventLogLine.kind` doc comment now says "both display keys for a move or a swap", and `swap` was added to the SKILL.md `--display` list (commit a595cc4). Finding… — 32e208f
- 2026-11-25 05:12 — ledger updated (added 04)
- 2026-11-25 05:13 — 03 — start — launched by /relay-lite:run — 370776b
- 2026-11-25 05:44 — 03 — deliver — shipped without a re-review: docs/decisions/future-candidates/classify-p.md. There were two review rounds. Round 1 (review.md, claude) requested changes: rules and preferred displays were renumbered from the core's copy instead of the settings, and an earlier fix round changed this in the Engine. R… — 2ddb65d2
- 2026-11-25 05:45 — 04 — start — launched by /relay-lite:run — c769c391
- 2026-11-25 06:12 — 04 — deliver — Review round 1 (claude): APPROVED with 2 minor findings and 1 nit. A fix round then ran. All three findings are fixed and none was rejected. The fixes changed code, so they need a re-review before delivery. I ran no deliver sync and no deliver merge. Fixes: 1. (minor) WorkspaceState+Reorder.swift: … — bbe14443
