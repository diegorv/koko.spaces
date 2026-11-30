# Ledger: explicit-seats

This file is the source of truth for the progress of the [explicit-seats](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run explicit-seats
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
| 01 | [Seats change only when asked](issues/01-seats-change-only-when-asked.md) | none | done | issue/01-seats-change-only-when-asked (72b101b7) | 2026-11-25 |
| 02 | [Gather is explicit](issues/02-gather-is-explicit.md) | 01 | done | issue/02-gather-is-explicit (0770e0f5) | 2026-11-25 |
| 03 | [A seated app's new window on the other display leaves the keyboard alone](issues/03-a-seated-new-window-on-the-other-display-leaves-the-keyboard.md) | 02 | done | issue/03-a-seated-new-window-on-the-other-display-leaves-the-keyboard (034a9069) | 2026-11-25 |
| 04 | [A send into a seat says so](issues/04-a-send-into-a-seat-says-so.md) | 03 | done | issue/04-a-send-into-a-seat-says-so (798af5ac) | 2026-11-25 |

## Log

- 2026-11-25 05:12 — ledger created (4 Issues)
- 2026-11-25 06:12 — 01 — start — launched by /relay-lite:run — 08d3e25f
- 2026-11-25 07:02 — 01 — deliver — Fix round after review round 1 (APPROVED, .scratch/explicit-seats/work/01/review.md, by claude, 3 minor findings). I fixed all three in commit 54c64e35 and wrote them under "## Resolution" in review.md. 1) In build mode on the build display, a plain `koko zone` reply now names the variant it seats:… — 72b101b7
- 2026-11-25 07:02 — 02 — start — launched by /relay-lite:run — be2cf6c5
- 2026-11-25 07:29 — 02 — deliver — Review rounds: round 1 APPROVED (claude, .scratch/explicit-seats/work/02/review.md). I fixed all three findings in commit 96ecea89, and the resolution is recorded under "## Resolution" in the review file. 1. minor, fixed: in Tests/KokoCoreTests/Support/RandomEvents.swift, gatherAfter now draws from… — 0770e0f5
- 2026-11-25 07:30 — 03 — start — launched by /relay-lite:run — 489a7fe3
- 2026-11-25 07:50 — 03 — deliver — shipped without a re-review: docs/spec/build-mode-and-templates.md. Issue 03 is merged onto main and pushed as 034a9069. Review rounds: round 1 asked for changes (.scratch/explicit-seats/work/03/review.md). A fix round followed, and round 2 approved it (.scratch/explicit-seats/work/03/review-2.md).… — 034a9069
- 2026-11-25 07:50 — 04 — start — launched by /relay-lite:run — 898b02ef
- 2026-11-25 08:06 — 04 — deliver — Review round 1 (claude): APPROVED, with 1 minor finding and 1 nit. I fixed both in commit b7ef89b9 ("test: a seated send during show all announces the seat line"): 1. minor, fixed: the SendTests test "sendWindow during show all parks nothing and still restores on another display" now runs for each … — 798af5ac
