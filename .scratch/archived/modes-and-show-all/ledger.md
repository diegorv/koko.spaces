# Ledger: modes-and-show-all

This file is the source of truth for the progress of the [modes-and-show-all](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run modes-and-show-all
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
| 01 | [Show all has an explicit off](issues/01-show-all-has-an-explicit-off.md) | none | done | issue/01-show-all-has-an-explicit-off (99f031df) | 2026-11-25 |
| 02 | [Build mode ends only when asked](issues/02-build-mode-ends-only-when-asked.md) | 01 | done | issue/02-build-mode-ends-only-when-asked (0b4a481a) | 2026-11-25 |
| 03 | [A window brought in while building is announced](issues/03-a-window-brought-in-while-building-is-announced.md) | 02 | done | issue/03-a-window-brought-in-while-building-is-announced (93044ff5) | 2026-11-25 |
| 04 | [Replies say which modes ended](issues/04-replies-say-which-modes-ended.md) | 03 | done | issue/04-replies-say-which-modes-ended (63611efe) | 2026-11-25 |
| 05 | [Send during show all sends the window with the keyboard](issues/05-send-during-show-all-sends-the-window-with-the-keyboard.md) | 04 | done | issue/05-send-during-show-all-sends-the-window-with-the-keyboard (99c8ba67) | 2026-11-25 |

## Log

- 2026-11-25 05:12 — ledger created (5 Issues)
- 2026-11-25 09:02 — 01 — start — launched by /relay-lite:run — 5afa90bf
- 2026-11-25 09:35 — 01 — deliver — Review rounds: round 1 APPROVED (claude, .scratch/modes-and-show-all/work/01/review.md) with 4 minor findings. I fixed all 4 in commit 74e45761 and wrote them under "## Resolution" in review.md: 1. The menu's Show All Windows row now ends show all when chosen during show all. I kept it as a toggle … — 99f031df
- 2026-11-25 09:36 — 02 — start — launched by /relay-lite:run — 99f031df
- 2026-11-25 09:39 — 02 — start — launched by /relay-lite:run — 99f031df
- 2026-11-25 10:13 — 02 — deliver — The fix changed code, so Issue 02 needs one more re-review before delivery. I fixed the one finding, ran the full suite (it passed) and kept the worktree. Nothing was delivered. No deliver sync or deliver merge ran. Review rounds: - Round 1: CHANGES_REQUESTED (work/02/review.md). - Round 2: APPROVE… — 0b4a481a
- 2026-11-25 10:13 — 03 — start — launched by /relay-lite:run — 0b4a481a
- 2026-11-25 10:25 — 03 — deliver — shipped without a re-review: docs/spec/build-mode-and-templates.md. Review round 1: APPROVED (claude). It had two minor doc findings, and both are fixed in docs/spec/build-mode-and-templates.md. (1) The bring-in section's multi-display line now says the window comes from any hidden workspace, which… — 93044ff5
- 2026-11-25 10:25 — 04 — start — launched by /relay-lite:run — 93044ff5
- 2026-11-25 10:47 — 04 — deliver — Review round 1 (claude, .scratch/modes-and-show-all/work/04/review.md): APPROVED, with 1 minor finding. That finding is now fixed. Finding 1: no committed test failed if `|| !ended.isEmpty` was dropped from `changed` in Sources/KokoPlatform/Engine/Engine+Command.swift. I added the test EngineReques… — 63611efe
- 2026-11-25 10:48 — 05 — start — launched by /relay-lite:run — 63611efe
- 2026-11-25 11:07 — 05 — deliver — Review rounds: round 1 APPROVED (.scratch/modes-and-show-all/work/05/review.md, by claude). I fixed its two minor findings in commit 37b45f18. (1) A new parameterized test in Tests/KokoCoreTests/ShowAllTests.swift, "during show all a send of a left-alone window, to a digit with no workspace or to i… — 99c8ba67
