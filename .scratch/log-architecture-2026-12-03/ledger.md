# Ledger: log-architecture-2026-12-03

This file is the source of truth for the progress of the log-architecture-2026-12-03 Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run log-architecture-2026-12-03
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
| 01 | [A quit's two saved-arrangement lines have a test](issues/01-a-quit-s-two-saved-arrangement-lines-have-a-test.md) | none | done | issue/01-a-quit-s-two-saved-arrangement-lines-have-a-test (d5d20692) | 2026-12-04 |
| 02 | [A drop line says which branch the core's drop rule took, as the core reports it](issues/02-a-drop-line-says-what-the-core-drop-rule-did.md) | none | done | issue/02-a-drop-line-says-what-the-core-drop-rule-did (134d1f0e) | 2026-12-04 |
| 03 | [An ignored or deferred observation names the reason the core's own gate decided](issues/03-an-observation-names-why-the-core-ignored-or-deferred-it.md) | none | done | issue/03-an-observation-names-why-the-core-ignored-or-deferred-it (d9f0476d) | 2026-12-04 |
| 04 | [The Engine's step writes its log lines through one `StepLog`, at named points, and every line keeps its text, order, level and category](issues/04-the-step-log-lines-leave-engine-process.md) | 01, 02, 03, 05, 08, 09, 10 | todo | | |
| 05 | [The rule for where a log line's reason comes from is written in `docs/swift.md`](issues/05-the-rule-for-where-a-log-lines-reason-comes-from-is-written-in-docs-swift-md.md) | none | done | issue/05-the-rule-for-where-a-log-lines-reason-comes-from-is-written-in-docs-swift-md (0eb5076a) | 2026-12-04 |
| 06 | [The e2e fixtures hold only the lines the oracle reads](issues/06-the-e2e-fixtures-hold-only-the-lines-the-oracle-reads.md) | none | done | issue/06-the-e2e-fixtures-hold-only-the-lines-the-oracle-reads (f7805df3) | 2026-12-04 |
| 07 | [Log tests record lines in memory](issues/07-log-tests-record-lines-in-memory.md) | 04 | todo | | |
| 08 | [A switch line names the branch the core's switch took](issues/08-a-switch-line-names-the-branch-the-core-s-switch-took.md) | none | todo | | |
| 09 | [The display change lines follow the core's own test of a display change](issues/09-the-display-change-lines-follow-the-core-s-own-test-of-a-display-change.md) | 03 | done | issue/09-the-display-change-lines-follow-the-core-s-own-test-of-a-display-change (b68fe91f) | 2026-12-04 |
| 10 | [The processed line drops its ` not connected` marker](issues/10-the-processed-line-drops-its-not-connected-marker.md) | none | done | issue/10-the-processed-line-drops-its-not-connected-marker (8640db22) | 2026-12-04 |

## Log

- 2026-12-04 06:10 — ledger created (10 Issues)
- 2026-12-04 06:11 — 06 — start — launched by /relay-lite:run — f4c1c79c
- 2026-12-04 06:20 — 06 — deliver — Review round 1 (claude): APPROVED, with one minor finding, and a fix round ran for it. Fixed the minor at e2e/src/oracles/events.test.ts:119: the test "a line that starts with a number and a space parses as other, whatever follows" now has a fourth literal, `12 switch queued 0 effects 0`. This lite… — f7805df3
- 2026-12-04 06:20 — 05 — start — launched by /relay-lite:run — f7805df3
- 2026-12-04 06:26 — 05 — deliver — no findings to fix Review round 1: APPROVED (.scratch/log-architecture-2026-12-03/work/05/review.md, by claude), no findings, so nothing was fixed or rejected and there are no nits. Full suite failure: `bun run typecheck` in e2e failed with `error TS2688: Cannot find type definition file for 'bun'`… — 0eb5076a
- 2026-12-04 06:26 — 02 — start — launched by /relay-lite:run — 0eb5076a
- 2026-12-04 06:50 — 02 — deliver — shipped without a re-review: docs/spec/eligibility-and-first-launch.md, docs/spec/menu-bar-and-login.md, docs/spec/send-and-hotkeys.md. Review rounds: round 1 was APPROVED by claude (.scratch/log-architecture-2026-12-03/work/02/review.md) with one docs-only nit. Fixed: - Nit 1, stale `WorkspaceStat… — 134d1f0e
- 2026-12-04 06:50 — 03 — start — launched by /relay-lite:run — 134d1f0e
- 2026-12-04 07:10 — 03 — deliver — Review round 1 (claude): APPROVED, with 1 minor finding and 1 nit. Fixed finding 1 (minor): when the button is down, the core also skips frame follows and size reports. The button-down list in docs/spec/persistence-and-recovery.md:251 left them out, and so did the waitsForButtonUp doc comment in So… — d9f0476d
- 2026-12-04 07:10 — 10 — start — launched by /relay-lite:run — d9f0476d
- 2026-12-04 07:19 — 10 — deliver — shipped without a re-review: docs/spec/persistence-and-recovery.md. Review round 1 (claude): APPROVED, with 1 nit. Fixed nit 1 (docs only): line 269 of docs/spec/persistence-and-recovery.md said "no marker", but the spec never defines "marker". It now says "no `not connected` on its `processed` lin… — 8640db22
- 2026-12-04 07:19 — 09 — start — launched by /relay-lite:run — 8640db22
- 2026-12-04 07:35 — 09 — deliver — shipped without a re-review: docs/spec/persistence-and-recovery.md. Review round 1 (claude): APPROVED, with one nit. Fixed nit 1 (docs only): docs/spec/persistence-and-recovery.md:246 now says an observation with no displays says `displays changed` only "once koko has displays". Before that (a stat… — b68fe91f
- 2026-12-04 07:35 — 01 — start — launched by /relay-lite:run — b68fe91f
- 2026-12-04 07:43 — 01 — deliver — Review round 1: APPROVED, by claude (.scratch/log-architecture-2026-12-03/work/01/review.md). Fixes in commit 255c300c: - Finding 2 (minor) is fixed. Line 129 of Tests/KokoPlatformTests/EngineQuitSavesArrangementTests.swift now reads `try EventLogFile.read(folder: folder) ?? Data()`, so if reading … — d5d20692
