# Ledger: cli-evolution

This file is the source of truth for the progress of the [cli-evolution](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run cli-evolution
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
| 01 | [koko ping answers over a per-user socket](issues/01-koko-ping-answers-over-a-per-user-socket.md) | none | done | issue/01-koko-ping-answers-over-a-per-user-socket (bd372d0) | 2026-11-23 |
| 02 | [The Engine answers a request after the state is written, with a revision](issues/02-the-engine-answers-a-request-after-the-state-is-written-with-a-revision.md) | none | done | issue/02-the-engine-answers-a-request-after-the-state-is-written-with-a-revision (d7a15f7) | 2026-11-23 |
| 03 | [koko state reads the live desk with a revision](issues/03-koko-state-reads-the-live-desk-with-a-revision.md) | 01, 02 | done | issue/03-koko-state-reads-the-live-desk-with-a-revision (1250e33) | 2026-11-23 |
| 04 | [koko switch switches a display, with --dry-run and --if-rev](issues/04-koko-switch-switches-a-display-with-dry-run-and-if-rev.md) | 03 | done | issue/04-koko-switch-switches-a-display-with-dry-run-and-if-rev (52699c5) | 2026-11-23 |
| 05 | [koko send and koko zone move the front window](issues/05-koko-send-and-koko-zone-move-the-front-window.md) | 04 | done | issue/05-koko-send-and-koko-zone-move-the-front-window (17b4915) | 2026-11-23 |
| 06 | [koko rename, koko delete and koko show-all](issues/06-koko-rename-delete-and-show-all.md) | 04 | done | issue/06-koko-rename-delete-and-show-all (5e1466e) | 2026-11-23 |
| 07 | [koko new creates a named workspace without the prompt](issues/07-koko-new-creates-a-named-workspace-without-the-prompt.md) | 04 | done | issue/07-koko-new-creates-a-named-workspace-without-the-prompt (3352c69) | 2026-11-23 |
| 08 | [koko template, koko variant and koko save work without build mode](issues/08-koko-template-variant-and-save-without-build-mode.md) | 04 | done | issue/08-koko-template-variant-and-save-without-build-mode (a5abd86) | 2026-11-23 |
| 09 | [koko send and koko zone move a window by its key](issues/09-koko-send-and-koko-zone-move-a-window-by-its-key.md) | 05 | done | issue/09-koko-send-and-koko-zone-move-a-window-by-its-key (ff724db) | 2026-11-23 |
| 10 | [A Claude Code skill teaches agents the koko loop](issues/10-a-claude-code-skill-teaches-agents-the-koko-loop.md) | 05, 06, 07, 08, 09 | done | issue/10-a-claude-code-skill-teaches-agents-the-koko-loop (151cdef) | 2026-11-23 |
| 11 | [koko rules, rule-set, rule-remove and prefer read and write app rules and preferred displays](issues/11-koko-rules-rule-set-rule-remove-and-prefer.md) | 08, 10 | done | issue/11-koko-rules-rule-set-rule-remove-and-prefer (f1b2302) | 2026-11-23 |
| 12 | [koko variant-add, variant-rename and variant-delete work without build mode](issues/12-koko-variant-add-rename-and-delete-without-build-mode.md) | 08, 10 | done | issue/12-koko-variant-add-rename-and-delete-without-build-mode (bafc72f) | 2026-11-23 |
| 13 | [koko seat and koko unseat seat an app in a zone without a window](issues/13-koko-seat-and-unseat-without-a-window.md) | 03, 08, 10 | done | issue/13-koko-seat-and-unseat-without-a-window (69650c9) | 2026-11-24 |
| 14 | [koko focus brings a window forward by its key](issues/14-koko-focus-brings-a-window-forward-by-its-key.md) | 09, 10 | done | issue/14-koko-focus-brings-a-window-forward-by-its-key (cb0b42a) | 2026-11-24 |
| 15 | [koko move-workspace puts a workspace on a display](issues/15-koko-move-workspace-puts-a-workspace-on-a-display.md) | 04, 10 | done | issue/15-koko-move-workspace-puts-a-workspace-on-a-display (b1a4f72) | 2026-11-24 |

## Log

- 2026-11-23 17:02 — ledger created (15 Issues)
- 2026-11-23 17:02 — 01 — start — launched by /relay-lite:run — a49c0ed
- 2026-11-23 17:04 — 01 — start — launched by /relay-lite:run — a49c0ed
- 2026-11-23 17:48 — 01 — deliver — merged after 2 review rounds (claude: CHANGES_REQUESTED, then APPROVED); full suite 940 tests passed — bd372d0
- 2026-11-23 17:48 — 02 — start — launched by /relay-lite:run — b73a2dd
- 2026-11-23 19:24 — 02 — deliver — merged after 2 review rounds (claude: APPROVED with 2 nits, then APPROVED); full suite 941 tests passed before rebase — d7a15f7
- 2026-11-23 19:24 — 03 — start — launched by /relay-lite:run — 027c98d
- 2026-11-23 19:46 — 03 — deliver — merged after 2 review rounds (claude: APPROVED, then APPROVED with 1 pre-existing doc nit); full suite 956 tests passed — 1250e33
- 2026-11-23 19:46 — 04 — start — launched by /relay-lite:run — 1250e33
- 2026-11-23 20:22 — 04 — deliver — merged after 2 review rounds (claude: APPROVED, then APPROVED); fix round tightened plainNumber and added tests; full suite 977 tests passed — 52699c5
- 2026-11-23 20:23 — 05 — start — launched by /relay-lite:run — 52699c5
- 2026-11-23 20:40 — 05 — deliver — merged after 2 review rounds (claude: APPROVED with 4 findings, 3 fixed 1 rejected; then APPROVED with 1 optional nit); full suite 990 tests passed — 17b4915
- 2026-11-23 20:41 — 06 — start — launched by /relay-lite:run — 17b4915
- 2026-11-23 21:03 — 06 — deliver — merged after 2 review rounds (claude: APPROVED with findings, -- ends options fixed; then APPROVED with 1 optional doc nit); full suite 1003 tests passed before rebase — 5e1466e
- 2026-11-23 21:03 — 07 — start — launched by /relay-lite:run — 5e1466e
- 2026-11-23 21:25 — 07 — deliver — merged after 2 review rounds (claude: APPROVED, 3 small fixes; then APPROVED, no findings); full suite 1016 tests passed — 3352c69
- 2026-11-23 21:25 — 08 — start — launched by /relay-lite:run — 3352c69
- 2026-11-23 21:52 — 08 — deliver — merged after 2 review rounds (claude: APPROVED, 3 fixes 1 rejected; then APPROVED, no findings); full suite 1037 tests passed — a5abd86
- 2026-11-23 21:52 — 09 — start — launched by /relay-lite:run — a5abd86
- 2026-11-23 22:23 — 09 — deliver — merged after 2 review rounds (claude: APPROVED with 2 nits, both fixed; then APPROVED, no findings); full suite 1054 tests passed — ff724db
- 2026-11-23 22:23 — 10 — start — launched by /relay-lite:run — ff724db
- 2026-11-23 22:45 — 10 — deliver — merged after 3 review rounds (claude: CHANGES_REQUESTED, then APPROVED twice); koko-state.md follow-up left open; full suite 1054 tests passed; smoke cli and install.sh not run (owner only) — 151cdef
- 2026-11-23 22:45 — 11 — start — launched by /relay-lite:run — 57bc3be
- 2026-11-23 23:13 — 11 — deliver — merged after 2 review rounds (claude: APPROVED, blank bundle id fix; then APPROVED with 1 doc nit); full suite 1070 tests passed — f1b2302
- 2026-11-23 23:13 — 12 — start — launched by /relay-lite:run — 7470dd6
- 2026-11-23 23:50 — 12 — deliver — merged after 2 review rounds (claude: APPROVED with findings, 2 fixed; then APPROVED, no findings); full suite 1089 tests passed; AppKit re-check stays a hand check (release gate 8) — bafc72f
- 2026-11-23 23:50 — 13 — start — launched by /relay-lite:run — bafc72f
- 2026-11-24 00:24 — 13 — deliver — merged after 1 review round (claude: APPROVED, 1 minor + 2 nits); random-run order dependence noted in follow-ups.md; full suite 1108 tests passed — 69650c9
- 2026-11-24 00:24 — 14 — start — launched by /relay-lite:run — 69650c9
- 2026-11-24 00:43 — 14 — deliver — merged after 2 review rounds (claude: APPROVED, 1 minor + 4 nits fixed; then APPROVED, no findings); full suite 1119 tests passed; release gate 8 hand check pending (owner) — cb0b42a
- 2026-11-24 00:43 — 15 — start — launched by /relay-lite:run — cb0b42a
- 2026-11-24 01:10 — 15 — deliver — merged after 2 review rounds (claude: APPROVED, 3 findings fixed; then APPROVED, no findings); full suite 1129 tests passed — b1a4f72
