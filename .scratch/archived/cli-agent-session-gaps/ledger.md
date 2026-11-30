# Ledger: cli-agent-session-gaps

This file is the source of truth for the progress of the [cli-agent-session-gaps](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run cli-agent-session-gaps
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
| 01 | [The koko skill and help pages cover what the session tripped on](issues/01-the-koko-skill-and-help-pages-cover-what-the-session-tripped-on.md) | none | done | issue/01-the-koko-skill-and-help-pages-cover-what-the-session-tripped-on (05455b5) | 2026-11-27 |
| 02 | [Useful event lines persist and noise stays in debug](issues/02-useful-event-lines-persist-and-noise-stays-in-debug.md) | none | done | issue/02-useful-event-lines-persist-and-noise-stays-in-debug (64ad455) | 2026-11-27 |
| 03 | [Every CLI request leaves one log line with its outcome](issues/03-every-cli-request-leaves-one-log-line-with-its-outcome.md) | 02 | done | issue/03-every-cli-request-leaves-one-log-line-with-its-outcome (4a94740) | 2026-11-27 |
| 04 | [koko keeps its own event log file and `koko log` reads it](issues/04-koko-keeps-its-own-event-log-file-and-koko-log-reads-it.md) | 02, 03 | done | issue/04-koko-keeps-its-own-event-log-file-and-koko-log-reads-it (f1e76bb) | 2026-11-27 |
| 05 | [`koko state` gives workspace and zone numbers, whether a window is parked, and each workspace's preferred display](issues/05-koko-state-gives-workspace-and-zone-numbers-and-whether-a-window-is-parked.md) | none | done | issue/05-koko-state-gives-workspace-and-zone-numbers-and-whether-a-window-is-parked (06e60f1) | 2026-11-27 |
| 06 | [`koko state` shows each workspace's preferred display](issues/06-koko-state-shows-each-workspaces-preferred-display.md) | none | wontfix | | |
| 07 | [`koko state` shows pending moves and the windows koko does not track](issues/07-koko-state-shows-pending-moves-and-the-windows-koko-does-not-track.md) | 05 | wontfix | | |
| 08 | [An if-revision that saw the same desk is accepted](issues/08-an-if-revision-that-saw-the-same-desk-is-accepted.md) | none | done | issue/08-an-if-revision-that-saw-the-same-desk-is-accepted (5c038ed) | 2026-11-27 |
| 09 | [`koko accordion` marks a zone accordion](issues/09-koko-accordion-marks-a-zone-accordion.md) | none | wontfix | | |
| 10 | [A workspace move fills the other display without minting a workspace](issues/10-a-workspace-move-fills-the-other-display-without-minting-a-workspace.md) | none | wontfix | | |
| 11 | [A switch opens a hidden workspace on its preferred display](issues/11-a-switch-opens-a-hidden-workspace-on-its-preferred-display.md) | 05 | wontfix | | |
| 12 | [`koko renumber --order` sets every number in one command](issues/12-koko-renumber-order-sets-every-number-in-one-command.md) | none | wontfix | | |
| 13 | [`koko send --zone` places the window on arrival](issues/13-koko-send-zone-places-the-window-on-arrival.md) | none | wontfix | | |
| 14 | [A preferred display survives a change of monitor](issues/14-a-preferred-display-survives-a-change-of-monitor.md) | none | wontfix | | |

## Log

- 2026-11-27 10:22 — ledger created (14 Issues)
- 2026-11-27 10:22 — 01 — start — launched by /relay-lite:run — b07bd0a
- 2026-11-27 10:28 — ledger updated (wontfix 12, 13)
- 2026-11-27 10:28 — 02 — start — launched by /relay-lite:run — d6298e7
- 2026-11-27 10:44 — 01 — deliver — the full suite failed again after deliver-suite's fixes (log /Users/diego.rossini/dev/rossini/macbook/diegorv-koko.spaces.worktrees/test-logs/cli-agent-session-gaps/01-deliver-2.log); its last lines: Swift: 1303 tests in 86 suites passed. bun test: 596 pass, 1 skip, 0 fail. `bun run typecheck` ($ t… — 0728787
- 2026-11-27 10:52 — 02 — deliver — the full suite failed again after deliver-suite's fixes (log /Users/diego.rossini/dev/rossini/macbook/diegorv-koko.spaces.worktrees/test-logs/cli-agent-session-gaps/02-deliver-2.log); its last lines: Test run with 1303 tests in 86 suites passed after 36.038 seconds. bun test v1.3.14: 596 pass, 1 sk… — e5eb393
- 2026-11-27 11:23 — 01 — deliver — delivered by hand: suite passed on the worktree, merged as 05455b5 — 05455b5
- 2026-11-27 14:04 — 02 — deliver — delivered by hand: suite passed on the worktree, merged as 64ad455 — 64ad455
- 2026-11-27 14:06 — 03 — start — launched by /relay-lite:run — 843bdf2
- 2026-11-27 14:16 — ledger updated (title of 05; blocked by of 06, 11; wontfix 06)
- 2026-11-27 14:33 — 03 — deliver — Review rounds: round 1: APPROVED (.scratch/cli-agent-session-gaps/work/03/review.md, by claude). One fix round ran after it; its fixes are commit 4896e43. Fixed: - Finding 4 (setAccordion prints a counter-minted ZoneID, not the zone number): the line now reads `setAccordion zone id <n> <direction>`… — 4a94740
- 2026-11-27 14:33 — 04 — start — launched by /relay-lite:run — 117e30e
- 2026-11-27 14:35 — 04 — start — launched by /relay-lite:run — 99af49c
- 2026-11-27 14:38 — 04 — start — launched by /relay-lite:run — 686cf97
- 2026-11-27 14:59 — 04 — deliver — Review round 1 by claude: APPROVED with 2 minor findings. This deliver step fixed both. 1. Fixed (minor, Sources/KokoCore/ReadModel/KokoCommand.swift): when the event log is missing or cannot be read, `koko log --json` now also prints the client error object `{"error":{"choices":[],"code":…,"messag… — f1e76bb
- 2026-11-27 15:16 — 05 — start — launched by /relay-lite:run — 173e0f0
- 2026-11-27 15:44 — 05 — deliver — no findings to fix Reviews: round 1: CHANGES_REQUESTED (.scratch/cli-agent-session-gaps/work/05/review.md, by claude); round 2: APPROVED (.scratch/cli-agent-session-gaps/work/05/review-2.md, by claude) ticked 12 of 12 criteria sync clean, merge merged subject: feat: `koko state` gives workspace and… — 06e60f1
- 2026-11-27 16:08 — 08 — start — launched by /relay-lite:run — 440e329
- 2026-11-27 16:30 — 08 — deliver — Review round 1 (claude): APPROVED with one minor finding, and a fix round ran for it. Fixed finding 1 (minor) in Sources/KokoCore/ReadModel/KokoCommandHelp.swift. The `conflict.changed` text in `koko help protocol` now includes "ready" in its label list, and its null case now covers a malformed tok… — 5c038ed
- 2026-11-27 16:30 — 10 — start — launched by /relay-lite:run — 9283d99
- 2026-11-27 16:52 — ledger updated (wontfix 14)
- 2026-11-27 16:54 — ledger updated (blocked by of 11)
- 2026-11-28 19:51 — ledger updated (wontfix 07, 09, 10, 11)
