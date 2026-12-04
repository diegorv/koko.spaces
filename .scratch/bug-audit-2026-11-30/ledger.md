# Ledger: bug-audit-2026-11-30

This file is the source of truth for the progress of the [bug-audit-2026-11-30](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run bug-audit-2026-11-30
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
| 01 | [Remove a saved arrangement only while its confirmed profile is active](issues/01-arrangement-removal-profile.md) | none | todo | | |
| 02 | [Preserve the active display profile during startup](issues/02-startup-active-profile.md) | none | done | issue/02-startup-active-profile (a1281ea8) | 2026-11-30 |
| 03 | [03. Preserve the desk when CoreGraphics cannot enumerate windows](issues/03-unavailable-window-inventory.md) | none | done | issue/03-unavailable-window-inventory (b12d4a44) | 2026-12-01 |
| 04 | [04. Recover from duplicate workspace numbers in state.json](issues/04-duplicate-workspace-recovery.md) | none | todo | | |
| 05 | [05 Two different monitor combinations can overwrite the same saved arrangement](issues/05-display-combination-collision.md) | none | todo | | |
| 06 | [Keep the current workspace when a saved variant is missing](issues/06-missing-variant-apply.md) | none | done | issue/06-missing-variant-apply (53b1d367) | 2026-11-30 |
| 07 | [07. Give windows admitted together their final accordion frames](issues/07-accordion-batched-newcomers.md) | none | done | issue/07-accordion-batched-newcomers (f3d80e09) | 2026-12-01 |
| 08 | [08. Escape cancels a variant name prompt while the workspace stays in build mode](issues/08-variant-prompt-escape.md) | none | done | issue/08-variant-prompt-escape (4a54ca73) | 2026-11-30 |
| 09 | [09. Cancel a provisional workspace when a new monitor has taken its return workspace](issues/09-cancel-workspace-hotplug.md) | none | todo | | |
| 10 | [10. Include the four desk checks in the production scenario report](issues/10-unwired-desk-oracles.md) | none | done | issue/10-unwired-desk-oracles (c4da727e) | 2026-11-30 |
| 11 | [Refuse a harness backup that cannot restore a canonical Koko file](issues/11-backup-settings-symlink.md) | none | todo | | |
| 12 | [12. Refuse standalone recovery when the harness PID cannot be identified](issues/12-ambiguous-process-liveness.md) | none | todo | | |
| 13 | [A window that joined elsewhere instead of filling its waiting place, and a returned place that took none, say why](issues/13-a-window-that-did-not-fill-its-waiting-place-says-why.md) | none | todo | | |

## Log

- 2026-11-30 23:00 — ledger created (12 Issues)
- 2026-11-30 23:00 — 02 — start — launched by /relay-lite:run — be51b1d8
- 2026-11-30 23:08 — 02 — deliver — no findings to fix Reviews: round 1: APPROVED (.scratch/bug-audit-2026-11-30/work/02/review.md, by claude) review-ticks: no **Status:** line in .scratch/bug-audit-2026-11-30/issues/02-startup-active-profile.md sync clean, merge merged — a1281ea8
- 2026-11-30 23:10 — 08 — start — launched by /relay-lite:run — b906a40c
- 2026-11-30 23:21 — 08 — deliver — shipped without a re-review: docs/spec/build-mode-and-templates.md, docs/spec/menu-bar-and-login.md, docs/spec/send-and-hotkeys.md, docs/spec/workspaces.md. Review round 1 (claude): APPROVED, with 1 minor finding and 1 nit. Both are fixed in d4ccac08, which changes docs only. - Finding 1 (minor), f… — 4a54ca73
- 2026-11-30 23:21 — 06 — start — launched by /relay-lite:run — 4a54ca73
- 2026-11-30 23:36 — 06 — deliver — Review round 1: APPROVED (claude), with 1 minor finding and 2 nits. This fix round fixed all three. - Finding 1 (minor, missing test for the deleted-workspace protection): fixed. Added the test `a valid slot does not take its workspace from a slot whose saved workspace was deleted` in Tests/KokoCor… — 53b1d367
- 2026-11-30 23:36 — 10 — start — launched by /relay-lite:run — 53b1d367
- 2026-11-30 23:53 — 10 — deliver — Review round 1 (claude): APPROVED with one minor finding and one nit. A fix round ran and fixed both. - Minor (e2e/src/safety/session.ts:281), fixed: afterEachStep now returns [] right after `fresh = false` when guard.abortReason or owner.aborting is set. Before, a stop that landed while the author… — c4da727e
- 2026-11-30 23:53 — 03 — start — launched by /relay-lite:run — c4da727e
- 2026-12-01 00:20 — 03 — deliver — Review round 1: APPROVED (by claude, .scratch/bug-audit-2026-11-30/work/03/review.md) with 4 minor findings. A fix round then fixed all 4: 1. Fixed: the nil-windowIDs guard in Engine+Observing.swift had no test. FakeWindowSystem now has an `unavailableWindowIDReads` counter. A new EngineObservingTe… — b12d4a44
- 2026-12-01 00:20 — 07 — start — launched by /relay-lite:run — b12d4a44
- 2026-12-01 00:33 — 07 — deliver — no findings to fix Reviews: round 1: APPROVED (.scratch/bug-audit-2026-11-30/work/07/review.md, by claude) ticked 4 of 5 criteria, not ticked: The future owner sign-off covers the everyday accordion flow. The deterministic reducer test verifies the single-observation regression. sync clean, merge m… — f3d80e09
- 2026-12-04 12:15 — ledger updated (added 13)
