# Ledger: preferred-display-switch

This file is the source of truth for the progress of the preferred-display-switch Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run preferred-display-switch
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
| 01 | [A pill or ⌃⌥⌘N shows a hidden workspace on its own display, and the pointer follows](issues/01-a-hidden-workspace-opens-on-its-preferred-display.md) | none | done | issue/01-a-hidden-workspace-opens-on-its-preferred-display (2d1f8079) | 2026-12-01 |
| 02 | [`koko switch` without `--display` shows the workspace on its own display, and never moves the pointer](issues/02-koko-switch-without-a-display-follows-the-rule.md) | 01 | done | issue/02-koko-switch-without-a-display-follows-the-rule (0354a050) | 2026-12-01 |

## Log

- 2026-12-01 22:41 — ledger created (2 Issues)
- 2026-12-01 22:41 — 01 — start — launched by /relay-lite:run — b06c2ce9
- 2026-12-01 23:15 — 01 — deliver — There were two review rounds. Round 1 requested changes (work/01/review.md) and a fix round ran. Round 2 approved with one minor finding (work/01/review-2.md), which this step fixed. Fixed: - Round 2, finding 1 (minor): in e2e/scenarios/zones/zones-01-fiddling-with-the-split.scenario.ts, two string… — 2d1f8079
- 2026-12-01 23:15 — 02 — start — launched by /relay-lite:run — 2d1f8079
- 2026-12-01 23:50 — 02 — deliver — Review round 1 (claude): APPROVED, with 2 minor findings and 1 nit. A fix round then fixed all three (commit e902217c). 1. minor, fixed: the help said the focused display is never read, and so did cli.md. In fact, when another display shows the workspace, the switch acts on the focused display and … — 0354a050
