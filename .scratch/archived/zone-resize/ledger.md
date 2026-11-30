# Ledger: zone-resize

This file is the source of truth for the progress of the [zone-resize](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run zone-resize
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
| 01 | [A zone edge moves its whole divider](issues/01-divider-geometry.md) | none | done | issue/01-divider-geometry (d4eb0b5) | 2026-11-19 |
| 02 | [Resizing a zoned window by a shared edge moves the divider](issues/02-resize-moves-the-divider.md) | 01 | done | issue/02-resize-moves-the-divider (99d5f5f) | 2026-11-19 |
| 03 | [Moving a divider by resizing, on this Mac](issues/03-divider-resize-on-this-mac.md) | 02, 04 | done | | 2026-11-19 |
| 04 | [A resize grabbed just outside the window's edge is that window's](issues/04-grab-the-window-being-resized.md) | 02 | done | issue/04-grab-the-window-being-resized (a84ec9d) | 2026-11-19 |
| 05 | [A window koko does not track is never grabbed](issues/05-overlays-are-not-grabbed.md) | 04 | wontfix | | |

## Log

- 2026-11-19 16:16 — ledger created (3 Issues)
- 2026-11-19 16:34 — 01 — start — launched by /relay-lite:run — 88515bc
- 2026-11-19 16:46 — 01 — deliver — squash-merged as d4eb0b5; review 1 APPROVED (3 fixes: under-minimum divider unchanged, minimumZoneFraction internal, magnetDistance not repeated), review 2 APPROVED; full suite 0 failures — d4eb0b5
- 2026-11-19 16:46 — 02 — start — launched by /relay-lite:run — d4eb0b5
- 2026-11-19 17:01 — 02 — deliver — squash-merged as 99d5f5f; review 1 APPROVED (corner-drag edge order left to Issue 03; tests added for stacked zones and a left-alone window), review 2 APPROVED; full suite 0 failures — 99d5f5f
- 2026-11-19 19:26 — ledger updated (added 04; blocked by of 03)
- 2026-11-19 19:27 — 04 — start — launched by /relay-lite:run — 3ca75c4
- 2026-11-19 19:44 — 04 — deliver — merged a84ec9d: a resize grabbed outside the edge is the resized window's; reviews round 1 APPROVED (fix round: 2 Engine tests, one resizeMargin), round 2 APPROVED; full suite exit 0 (162+315 tests) — a84ec9d
- 2026-11-19 19:49 — ledger updated (added 05; blocked by of 03)
- 2026-11-19 19:49 — 05 — start — launched by /relay-lite:run — 44ca3d9
- 2026-11-19 19:55 — 05 — deliver — blocked: 4 existing EnginePointerTests fail because makeEngine() does not handle launched before the mouse-down, so no window is tracked yet; the Issue says stop and ask before editing them — 0d72f4a
- 2026-11-19 20:01 — ledger updated (blocked by of 03)
- 2026-11-19 20:01 — ledger updated (wontfix 05)
- 2026-11-19 20:02 — 03 — deliver — owner's check on this Mac: checks 1-6 pass; check 7 fails with JankyBorders running (Issue 05 wontfix), grab the edge from inside — 405e8a2
