# Ledger: mvp-01-hardening

This file is the source of truth for the progress of the [mvp-01-hardening](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run mvp-01-hardening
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
| 01 | [A shown window seen at its park point stays in its workspace](issues/01-a-shown-window-at-its-park-point-stays-in-its-workspace.md) | none | done | issue/01-a-shown-window-at-its-park-point-stays-in-its-workspace (a260e02) | 2026-11-19 |
| 02 | [Observations ignore the position of windows koko is still moving](issues/02-observations-ignore-the-position-of-windows-koko-is-moving.md) | 01 | done | issue/02-observations-ignore-the-position-of-windows-koko-is-moving (20855ce) | 2026-11-19 |
| 03 | [A window left at its park point is reported](issues/03-a-window-left-at-its-park-point-is-reported.md) | 01, 02 | done | issue/03-a-window-left-at-its-park-point-is-reported (8be65f3) | 2026-11-19 |
| 04 | [The observed rule decides, then applies](issues/04-observe-decides-then-applies.md) | 01, 02, 03 | done | issue/04-observe-decides-then-applies (e430515) | 2026-11-19 |
| 05 | [Parked positions on this Mac](issues/05-parked-positions-on-this-mac.md) | 01, 02, 03 | wontfix | | |
| 06 | [How real apps open in the background](issues/06-how-real-apps-open-in-the-background.md) | none | done | | |
| 07 | [A window's park point is where macOS put it](issues/07-park-point-is-where-macos-put-the-window.md) | none | done | issue/07-park-point-is-where-macos-put-the-window (3b77266) | 2026-11-19 |
| 08 | [End-to-end tests park windows the way macOS does](issues/08-e2e-tests-park-windows-the-way-macos-does.md) | 07 | done | issue/08-e2e-tests-park-windows-the-way-macos-does (394ca8a) | 2026-11-19 |

## Log

- 2026-11-19 10:01 — ledger created (6 Issues)
- 2026-11-19 10:01 — 01 — start — launched by /relay-lite:run — f2e5714
- 2026-11-19 10:15 — 01 — deliver — deliver merge failed: main checkout .git/index.lock existed (git checkout fatal); review APPROVED x2, suite green, branch and worktree intact — 2bde366
- 2026-11-19 12:47 — 01 — start — launched by /relay-lite:run — 6f6ed08
- 2026-11-19 12:53 — 01 — deliver — merged to main as a260e02; review APPROVED x2 (claude), fix round 4dd35b2 added y-tolerance test row and fixed observe doc comment; full suite green — a260e02
- 2026-11-19 12:55 — 02 — start — launched by /relay-lite:run — e606417
- 2026-11-19 13:05 — 02 — deliver — merged to main as 20855ce; review APPROVED x2 (claude), fix round 0a18a85 added test that a scan keeps the frame of a window whose restore is still queued; full suite green — 20855ce
- 2026-11-19 13:05 — 03 — start — launched by /relay-lite:run — dad5d71
- 2026-11-19 13:18 — 03 — deliver — merged to main as 8be65f3; review APPROVED x2 (claude), fix round 7b90c93 added test that a parked window a comeback's switch restores is not reported; full suite green — 8be65f3
- 2026-11-19 13:18 — 04 — start — launched by /relay-lite:run — 87e22a7
- 2026-11-19 13:26 — 04 — deliver — merged to main as e430515; review APPROVED x2 (claude), fix round clarified Decision.escaped doc comment (tab swap escape found by apply); full suite green — e430515
- 2026-11-19 13:26 — 05 — start — launched by /relay-lite:run — 95cf92e
- 2026-11-19 13:27 — 05 — deliver — ready-for-human: nothing to build, every criterion is a hand check on real windows and displays; agent changed nothing — 4681ab7
- 2026-11-19 13:33 — ledger updated (added 07)
- 2026-11-19 13:34 — 07 — start — launched by /relay-lite:run — c7db089
- 2026-11-19 13:50 — 07 — deliver — deliver merge failed: main checkout .git/index.lock existed (git checkout fatal); review APPROVED x2, suite green, branch and worktree intact — 92d62ff
- 2026-11-19 13:50 — 07 — start — launched by /relay-lite:run — 77bfb99
- 2026-11-19 13:57 — 07 — deliver — merged to main as 3b77266; review APPROVED (claude), fix round cc01517 added parkedTopLeft to the spec's TrackedWindow sketch; full suite green; follow-up Issue 08 filed — 3b77266
- 2026-11-19 13:57 — ledger updated (added 08)
- 2026-11-19 13:58 — 08 — start — launched by /relay-lite:run — 5d58ead
- 2026-11-19 14:21 — 08 — deliver — merged to main as 394ca8a; review round 1 CHANGES_REQUESTED, fixed in 59cbdb7 and b44d746, round 2 APPROVED (claude); full suite green — 394ca8a
- 2026-11-19 15:45 — 06 — deliver — human Issue, measured on the owner's Mac by an agent at the owner's request; owner chose E17 option C — d8a4966
- 2026-11-28 19:51 — ledger updated (wontfix 05)
