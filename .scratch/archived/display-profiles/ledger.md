# Ledger: display-profiles

This file is the source of truth for the progress of the [display-profiles](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run display-profiles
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
| 01 | [Profiles and slot rules: identity by slot](issues/01-profiles-and-slot-rules.md) | none | done | issue/01-profiles-and-slot-rules (b35556c4) | 2026-11-27 |
| 02 | [Automatic profile choice, keeping the last profile when ambiguous](issues/02-automatic-profile-choice.md) | 01 | done | issue/02-automatic-profile-choice (a563a575) | 2026-11-28 |
| 03 | [Saved arrangements per profile and monitor combination](issues/03-saved-arrangements.md) | 01 | done | issue/03-saved-arrangements (495d4328) | 2026-11-28 |
| 04 | [Monitor preferences per profile, by slot](issues/04-monitor-preferences-by-slot.md) | 01 | done | issue/04-monitor-preferences-by-slot (09167048) | 2026-11-28 |

## Log

- 2026-11-27 16:51 — ledger created (4 Issues)
- 2026-11-27 23:00 — 01 — start — launched by /relay-lite:run — d77de660
- 2026-11-27 23:36 — 01 — deliver — Review round 1 (claude, .scratch/display-profiles/work/01/review.md): APPROVED, with 4 minor findings. All 4 are fixed in commit 72702ea5: 1. Fixed (Engine+Launch.swift:38 had no test): added the EngineProfilesTests case "the active profile of the settings gives the displays their slots right after… — b35556c4
- 2026-11-27 23:36 — 02 — start — launched by /relay-lite:run — 2fdf308d
- 2026-11-28 00:01 — 02 — deliver — no findings to fix Reviews: round 1: CHANGES_REQUESTED (.scratch/display-profiles/work/02/review.md, by claude); round 2: APPROVED (.scratch/display-profiles/work/02/review-2.md, by claude) ticked 8 of 8 criteria sync clean, merge merged subject: feat: automatic profile choice, keeping the last pro… — a563a575
- 2026-11-28 00:01 — 03 — start — launched by /relay-lite:run — 036ed0e5
- 2026-11-28 00:38 — 03 — deliver — Review rounds: round 1 CHANGES_REQUESTED (.scratch/display-profiles/work/03/review.md), then a fix round ran; round 2 APPROVED (.scratch/display-profiles/work/03/review-2.md) with one minor finding, fixed here. Fixed (round 2, finding 1, minor): the restore code matched the saved variant by index a… — 495d4328
- 2026-11-28 00:38 — 04 — start — launched by /relay-lite:run — cba518f1
- 2026-11-28 01:18 — 04 — deliver — The Claude Code auto mode classifier denied the `relay deliver ship` command (category: Destructive or Unwanted Actions), so it did not run. The command would commit, sync with origin/main and merge and push to main. Nothing was delivered, and no workaround was attempted. To proceed, a person must … — 5fdff654
- 2026-11-28 10:39 — 04 — deliver — delivered by hand: relay deliver ship run by the main session after the person approved it (the workflow's run was denied by the auto mode classifier); 8 of 8 criteria ticked — 09167048
