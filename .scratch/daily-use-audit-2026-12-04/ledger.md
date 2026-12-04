# Ledger: daily-use-audit-2026-12-04

This file is the source of truth for the progress of the [daily-use-audit-2026-12-04](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run daily-use-audit-2026-12-04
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
| 01 | [Closing a window keeps the desk where it is](issues/01-closing-a-window-keeps-the-desk.md) | none | done | issue/01-closing-a-window-keeps-the-desk (d096bfe9) | 2026-12-04 |
| 02 | [Which activations of a parked window switch the desk](issues/02-parked-window-activations.md) | 01 | todo | | |
| 03 | [Scan requests coalesce instead of cancelling the scan in flight](issues/03-scan-requests-coalesce-hung-apps.md) | none | todo | | |
| 04 | [state.json: no rewrite for a focus change, and safe reads of hand-edited values](issues/04-state-json-focus-writes-bad-values.md) | none | todo | | |
| 05 | [Build mode and name prompt corner cases](issues/05-build-mode-name-prompt.md) | none | todo | | |
| 06 | [A slip in a hand edit of settings.json costs only that entry](issues/06-settings-json-keeps-hand-edits.md) | none | todo | | |
| 07 | [Parked windows leave no strip on screen, and stuck ones come back](issues/07-parked-windows-leave-no-strip.md) | none | todo | | |
| 08 | [Saved arrangements at a launch on other displays, and a waiting place's saved placement](issues/08-launch-on-other-displays-saved-arrangement.md) | none | todo | | |
| 09 | [Twin monitors, a dead rule UUID, comma slot names and a stale border](issues/09-display-ids-rules-names-border.md) | none | todo | | |
| 10 | [Watching heals after a failed macOS answer](issues/10-watching-heals-after-failed-answer.md) | none | todo | | |
| 11 | [CLI and command socket corner cases](issues/11-cli-and-command-socket.md) | none | todo | | |
| 12 | [Settings window changes act on the desk as it is now](issues/12-settings-window-stale-state.md) | none | todo | | |
| 13 | [A quick relaunch after Quit, the tccutil exit, a missed mouse-up and a fading HUD](issues/13-quick-relaunch-mouse-up-hud.md) | none | todo | | |
| 14 | [Log lines that say what happened, and a move probe that puts the window back](issues/14-log-lines-and-move-probe.md) | none | todo | | |
| 15 | [A window minimized while it settles, and a zone that overlaps nothing](issues/15-minimized-settling-and-zone-holes.md) | none | todo | | |
| 16 | [Smoke checks put the desk back and touch only their own windows](issues/16-smoke-cleanup-and-ownership.md) | none | todo | | |
| 17 | [CI checks that pass on errors, a leaked signing key, and an install that can leave no app](issues/17-ci-checks-and-install-script.md) | none | todo | | |
| 18 | [kh helper corner cases in drags, typing, the desktop click and release](issues/18-kh-helper-corner-cases.md) | none | todo | | |
| 19 | [The e2e guard and registry fail closed](issues/19-e2e-guard-registry-fail-closed.md) | none | todo | | |
| 20 | [Probe run failure paths leave windows, build mode or prompts open and misreport answers](issues/20-probe-failure-paths-cleanup.md) | none | todo | | |
| 21 | [E2E harness corner cases in safety, restore and reports](issues/21-e2e-harness-safety-and-restore.md) | none | todo | | |

## Log

- 2026-12-04 12:32 — ledger created (21 Issues)
- 2026-12-04 12:33 — 01 — start — launched by /relay-lite:run — 8d8ffc02
- 2026-12-04 12:54 — 01 — deliver — Review round 1 (claude): APPROVED, with 1 minor and 1 nit. A fix round ran after it. Fixed: - Finding 1 (minor): after a close, the handoff now focuses the shown workspace's most recently focused window, not the one with the lowest key. The close branch of `activate` (Sources/KokoCore/Workspace/Wor… — d096bfe9
