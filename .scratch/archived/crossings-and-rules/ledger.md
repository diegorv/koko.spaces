# Ledger: crossings-and-rules

This file is the source of truth for the progress of the [crossings-and-rules](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run crossings-and-rules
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
| 01 | [A window another app moves across displays is put back](issues/01-an-outside-move-across-displays-is-put-back.md) | none | done | issue/01-an-outside-move-across-displays-is-put-back (eed64c65) | 2026-11-25 |
| 02 | [A crossing keeps the window's other placements](issues/02-a-crossing-keeps-the-other-placements.md) | 01 | done | issue/02-a-crossing-keeps-the-other-placements (3cddc5f6) | 2026-11-25 |
| 03 | [Deleting a workspace removes its rules and preferred display](issues/03-delete-removes-the-workspace-rules.md) | 02 | done | issue/03-delete-removes-the-workspace-rules (bc5e2fc0) | 2026-11-25 |
| 04 | [A ruled app's new window joins without switching](issues/04-a-ruled-new-window-joins-without-switching.md) | 03 | done | issue/04-a-ruled-new-window-joins-without-switching (a05f2b3b) | 2026-11-25 |
| 05 | [koko delete names where the windows go](issues/05-delete-names-where-the-windows-go.md) | 04 | done | issue/05-delete-names-where-the-windows-go (3ee7083f) | 2026-11-25 |
| 06 | [A replug takes back only a hidden workspace](issues/06-a-replug-takes-back-only-a-hidden-workspace.md) | 05 | done | issue/06-a-replug-takes-back-only-a-hidden-workspace (8f9de672) | 2026-11-25 |

## Log

- 2026-11-25 05:12 — ledger created (6 Issues)
- 2026-11-25 12:30 — 01 — start — launched by /relay-lite:run — 99c8ba67
- 2026-11-25 13:11 — 01 — deliver — Review round 1: APPROVED (by claude), with 1 minor finding and 1 nit. I fixed both, and the code changes need a re-review before delivery. Fixes (commit 7992e6ea, "fix: a window that answers its put-back on the other display joins there"): 1. minor, no cap on put-backs: fixed. `putBack` now stores … — eed64c65
- 2026-11-25 13:11 — 02 — start — launched by /relay-lite:run — eed64c65
- 2026-11-25 13:41 — 02 — deliver — Review round 1 (claude): APPROVED, with 2 minor findings. A fix round ran and fixed both. The fixes change code, so a re-review is needed before delivery. Nothing was synced or merged: no deliver sync, no deliver merge. Fixes, in commit 6cef6a3f "fix: a zone edit, a delete and a cancel keep what a … — 3cddc5f6
- 2026-11-25 13:41 — 03 — start — launched by /relay-lite:run — 3cddc5f6
- 2026-11-25 13:59 — 03 — deliver — Review round 1 (claude): APPROVED with 3 minor findings. I fixed all three in commit 0004d68c: 1. docs/spec/workspaces.md: the reorder paragraph used to say a delete leaves rules or a preferred display on a free number. It now says only the Settings window can leave them there. 2. A new EngineReque… — bc5e2fc0
- 2026-11-25 13:59 — 04 — start — launched by /relay-lite:run — bc5e2fc0
- 2026-11-25 14:34 — 04 — deliver — Review rounds: round 1 CHANGES_REQUESTED (.scratch/crossings-and-rules/work/04/review.md), and the earlier fix round resolved it. Round 2 APPROVED (.scratch/crossings-and-rules/work/04/review-2.md) with one minor finding. This deliver step fixed that finding. Fix: finding 1 (minor, docs/spec/window… — a05f2b3b
- 2026-11-25 14:34 — 05 — start — launched by /relay-lite:run — a05f2b3b
- 2026-11-25 14:59 — 05 — deliver — Review rounds: round 1 APPROVED (claude), with 1 minor finding and 3 nits. I fixed the minor and one docs nit in commit 30faf588. The new test is code, so this needs a re-review before delivery. Nothing was delivered yet: no deliver sync or deliver merge ran. Fixes: - Finding 1 (minor), Tests/KokoC… — 3ee7083f
- 2026-11-25 14:59 — 06 — start — launched by /relay-lite:run — 3ee7083f
- 2026-11-25 15:02 — 06 — deliver — Issue 06's rule ("take a workspace back only when it is hidden; one another display shows stays there") also covers a workspace that a survivor took at unplug, not only one the owner switched or moved there. Built as written, it reverses ADR-0010 bullet 7 and the owner's 2026-11-21 answer that the … — 3ee7083f
- 2026-11-25 15:49 — 06 — start — launched by /relay-lite:run — 9a38d50a
- 2026-11-25 16:28 — 06 — deliver — Review rounds: round 1: APPROVED (.scratch/crossings-and-rules/work/06/review.md, by claude); round 2: APPROVED (.scratch/crossings-and-rules/work/06/review-2.md, by claude). Ticked 4 of 4 criteria. Sync rebased, merge merged. Left open (minor findings, not fixed): - Sources/KokoCore/Workspace/Work… — 8f9de672
