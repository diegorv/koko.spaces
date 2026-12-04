# Ledger: change-cost-refactor

This file is the source of truth for the progress of the [change-cost-refactor](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run change-cost-refactor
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
| 01 | [A request codes its dry-run and if-revision flags through one helper, and the wire stays byte for byte the same](issues/01-a-request-codes-its-dry-run-and-revision-flags-through-one-helper.md) | none | todo | | |
| 02 | [A command opens through one parser helper, and every usage line, error and help scope stays the same](issues/02-a-command-opens-through-one-parser-helper.md) | none | todo | | |
| 03 | [A table test pins what each Event answers to the four lists that Issue 04 replaces](issues/03-a-table-test-pins-what-each-event-answers.md) | none | todo | | |
| 04 | [An Event declares its traits once, beside the enum, and four lists read them](issues/04-an-event-declares-its-traits-once-beside-the-enum.md) | 03 | todo | | |
| 05 | [The Engine names its two Event policies, and the compiler asks about every new Event](issues/05-the-engine-names-its-two-event-policies.md) | none | todo | | |
| 06 | [The random run checks that each step's restores and parks agree with the stored visibility](issues/06-the-random-run-checks-that-effects-and-visibility-agree.md) | none | todo | | |
| 07 | [The invariants are one function per group](issues/07-the-invariants-are-one-function-per-group.md) | none | todo | | |
| 08 | [A window's last shown frame has one definition](issues/08-a-window-s-last-shown-frame-has-one-definition.md) | none | todo | | |
| 09 | [A test pins the order of settings saves, state writes and dispatch in the Engine's step](issues/09-a-test-pins-the-order-of-settings-writes-state-writes-and-dispatch.md) | none | done | issue/09-a-test-pins-the-order-of-settings-writes-state-writes-and-dispatch (f4c1c79c) | 2026-12-03 |
| 10 | [One pure decision says how the settings follow an Event](issues/10-one-pure-decision-says-how-the-settings-follow-an-event.md) | 05, 09 | wontfix | | |
| 11 | [The Engine's step ends in one of three named endings](issues/11-the-engine-s-step-ends-in-one-of-three-named-endings.md) | 05, 09 | todo | | |
| 12 | [The reducer's `apply` is one call per Event, each naming its rule](issues/12-apply-is-one-line-per-event.md) | 04, 08 | todo | | |

## Log

- 2026-12-03 23:07 — ledger created (12 Issues)
- 2026-12-03 23:07 — 09 — start — launched by /relay-lite:run — fb719637
- 2026-12-03 23:20 — 09 — deliver — Review rounds: round 1 APPROVED (claude, .scratch/change-cost-refactor/work/09/review.md), with two nits and no blocker, major or minor findings. Both nits only change comments, but in a Swift file, which relay after-review counts as code. So they stay unfixed, and each is listed under "## Resoluti… — f4c1c79c
