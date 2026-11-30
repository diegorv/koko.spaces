# Ledger: explicit-cli

This file is the source of truth for the progress of the [explicit-cli](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run explicit-cli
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
| 01 | [--display is required on every display-scoped command](issues/01-display-is-required.md) | none | done | issue/01-display-is-required (0182e89) | 2026-11-24 |
| 02 | [--window is required on send and zone](issues/02-window-is-required.md) | 01 | done | issue/02-window-is-required (a7f0236) | 2026-11-24 |
| 03 | [koko switch refuses a workspace shown elsewhere; koko focus-display](issues/03-switch-refuses-a-workspace-shown-elsewhere.md) | 02 | done | issue/03-switch-refuses-a-workspace-shown-elsewhere (36c99f4) | 2026-11-25 |
| 04 | [A switch naming a display that is not connected does nothing](issues/04-a-switch-to-a-display-that-is-gone-does-nothing.md) | 03 | done | issue/04-a-switch-to-a-display-that-is-gone-does-nothing (ec56835) | 2026-11-25 |
| 05 | [Names of digits only are refused](issues/05-digit-only-names-are-refused.md) | 04 | done | issue/05-digit-only-names-are-refused (3fe6747) | 2026-11-25 |
| 06 | [Every reply names what it acted on](issues/06-replies-name-what-they-acted-on.md) | 05 | done | issue/06-replies-name-what-they-acted-on (97d7dcc) | 2026-11-25 |
| 07 | [Workspace-scoped commands name the workspace](issues/07-workspace-scoped-commands-name-the-workspace.md) | 06 | done | issue/07-workspace-scoped-commands-name-the-workspace (cf205d30) | 2026-11-25 |
| 08 | [A send to another display says so in the HUD](issues/08-send-to-another-display-says-so-in-the-hud.md) | 07 | done | issue/08-send-to-another-display-says-so-in-the-hud (6b1b548b) | 2026-11-25 |

## Log

- 2026-11-24 23:09 — ledger created (6 Issues)
- 2026-11-24 23:09 — 01 — start — launched by /relay-lite:run — 8d7362d
- 2026-11-24 23:27 — 01 — deliver — Issue 01 is merged onto main as 0182e89, with the subject "feat: require --display on every display-scoped command (Issue 01)". Review rounds: - Round 1: APPROVED (.scratch/explicit-cli/work/01/review.md). - Round 2: APPROVED with no findings (.scratch/explicit-cli/work/01/review-2.md). It came aft… — 0182e89
- 2026-11-24 23:27 — 02 — start — launched by /relay-lite:run — 11a8696
- 2026-11-24 23:39 — 02 — deliver — Review round 1 (review.md): APPROVED, with two nits. A fix round fixed both: the EngineRequestTests send/zone tests were renamed to use `--window front` and the evidence lists in docs/spec/cli.md were updated to match, and the KokoCommandTests help assertion now checks phrases that each sit on one … — a7f0236
- 2026-11-24 23:39 — 03 — start — launched by /relay-lite:run — 35fff88
- 2026-11-25 00:19 — 03 — deliver — Issue 03 is merged onto main as 36c99f4, subject "feat: switch refuses a workspace shown elsewhere (Issue 03)". deliver merge pushed it and removed the worktree and branch. Review rounds (a fix round ran): - Round 1 (review.md): CHANGES_REQUESTED. - Round 2 (review-2.md): APPROVED. - Round 3 (revie… — 36c99f4
- 2026-11-25 00:19 — 04 — start — launched by /relay-lite:run — c2260ac
- 2026-11-25 00:45 — 04 — deliver — Issue 04 is merged onto main at ec568350eb6e41f6395b74ef38321ff876fbb3ce and pushed. The worktree and branch were removed. Review rounds: - Round 1 (review.md): APPROVED. - Round 2 (review-2.md): APPROVED, no open findings. A fix round ran between the two reviews. Its fixes, as review-2.md lists th… — ec56835
- 2026-11-25 00:45 — 05 — start — launched by /relay-lite:run — 2323c1b
- 2026-11-25 00:57 — 05 — deliver — Issue 05 is merged onto main as 3fe6747 with the subject "feat: names of digits only are refused (Issue 05)", and pushed. Review rounds: - Round 1 (review.md, by claude): APPROVED with two findings. A fix round ran and both were fixed in cb4c44f: - `docs/spec/cli.md` "Names of digits only" now says… — 3fe6747
- 2026-11-25 00:57 — 06 — start — launched by /relay-lite:run — 6e87f6e
- 2026-11-25 01:23 — 06 — deliver — Issue 06 is merged onto main as 97d7dcce5686a28c20ac12763b10627727078bfd. Subject: "feat: every reply names what it acted on (Issue 06)". The worktree and branch were removed. Review rounds: - Round 1: APPROVED (.scratch/explicit-cli/work/06/review.md). A fix round ran after it. - Round 2: APPROVED… — 97d7dcc
- 2026-11-25 05:12 — ledger updated (added 07, 08)
- 2026-11-25 08:06 — 07 — start — launched by /relay-lite:run — 3e6f5240
- 2026-11-25 08:45 — 07 — deliver — shipped without a re-review: docs/spec/cli.md. Review round 1: APPROVED (claude), with two nits and one owner-only minor finding. Fixes: - Nit 2: the koko skill summary in docs/spec/cli.md now names the rule that the workspace-scoped commands take `--workspace` (and that it may name a hidden worksp… — cf205d30
- 2026-11-25 08:45 — 08 — start — launched by /relay-lite:run — b7834269
- 2026-11-25 09:02 — 08 — deliver — shipped without a re-review: docs/spec/cli.md. Review round 1: APPROVED (claude). Fixes: finding 1 (minor) is fixed in the Issue's ## Comments entry. It says the Issue 06 EngineRequestTests test changed because the text now comes from the core: "window <key> (com.apple.Terminal) moved to AW2724HF" … — 6b1b548b
