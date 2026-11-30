# Ledger: settings-profiles-ui

This file is the source of truth for the progress of the [settings-profiles-ui](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run settings-profiles-ui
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
| 01 | [Connected displays on the Displays page](issues/01-connected-displays.md) | none | done | issue/01-connected-displays (e1436d5d) | 2026-11-28 |
| 02 | [Profiles page: list, add, remove and choose the active profile](issues/02-profiles-page.md) | none | done | issue/02-profiles-page (1c92c82f) | 2026-11-28 |
| 03 | [Slot rules editing, with "Name this display" from a connected display](issues/03-slot-rules-editing.md) | 01, 02 | done | issue/03-slot-rules-editing (4371fb85) | 2026-11-28 |
| 04 | [A preferred-slot picker for each workspace](issues/04-preferred-slot-picker.md) | none | done | issue/04-preferred-slot-picker (5ea2f1c9) | 2026-11-28 |
| 05 | [Saved arrangements on the Profiles page: save, apply, remove](issues/05-saved-arrangements.md) | 02 | done | issue/05-saved-arrangements (a6e1215d) | 2026-11-28 |
| 06 | [The active profile and "Save arrangement" in the status menu](issues/06-status-menu.md) | 05 | done | issue/06-status-menu (b9ce8226) | 2026-11-28 |

## Log

- 2026-11-28 11:16 — ledger created (6 Issues)
- 2026-11-28 11:16 — 01 — start — launched by /relay-lite:run — dd888b34
- 2026-11-28 11:32 — 01 — deliver — shipped without a re-review: docs/spec/menu-bar-and-login.md. Review rounds: round 1 by claude, APPROVED with three nits. Deliver fixed the two doc nits and left the third. Fixed: - Nit 2 (docs/spec/menu-bar-and-login.md:102): the spec now says Hotkeys and Apps show their note as the header of thei… — e1436d5d
- 2026-11-28 11:32 — 02 — start — launched by /relay-lite:run — e1436d5d
- 2026-11-28 11:58 — 02 — deliver — Review round 1 (claude, .scratch/settings-profiles-ui/work/02/review.md): APPROVED, with 2 minor findings and 3 nits. This deliver step fixed the 2 minors and 2 docs nits (commit 2820431a). Because code changed, it needs a re-review. Fixed: 1. (minor) The remove alert's `removeProfileDetail` now re… — 1c92c82f
- 2026-11-28 11:58 — 03 — start — launched by /relay-lite:run — 1c92c82f
- 2026-11-28 12:16 — 03 — deliver — The Claude Code auto mode classifier denied the `relay deliver ship` Bash command as a destructive or unwanted action, so the command did not run. Nothing was committed, merged or pushed. A person must allow that command, for example with a Bash permission rule, or run it by hand. After that, check… — acee845b
- 2026-11-28 15:42 — 03 — deliver — delivered by hand: relay deliver ship was denied by the permission classifier; reviews APPROVED (rounds 1 and 2, claude), full suite passed at 236f0cca; main session ran deliver sync, the owner ran deliver merge — 4371fb85
- 2026-11-28 15:42 — 04 — start — launched by /relay-lite:run — 4371fb85
- 2026-11-28 15:58 — 04 — deliver — Review round 1 (claude, .scratch/settings-profiles-ui/work/04/review.md): APPROVED with 2 minor findings and 1 nit. This deliver step fixed all three in commit 308fc995. 1. Fixed (minor): the workspace section's footer in Sources/KokoSpaces/SettingsWindowView.swift now renders only when the disable… — 5ea2f1c9
- 2026-11-28 15:58 — 05 — start — launched by /relay-lite:run — 5ea2f1c9
- 2026-11-28 16:22 — 05 — deliver — Review round 1 (claude, .scratch/settings-profiles-ui/work/05/review.md): APPROVED with 3 minor findings. This fix round fixed all three in commit 811b8ca0. 1. Fixed (minor, KokoCommandHelp.swift): the `koko help profile` page now says "Removing a profile deletes its saved arrangements (koko arrang… — a6e1215d
- 2026-11-28 16:22 — 06 — start — launched by /relay-lite:run — a6e1215d
- 2026-11-28 16:41 — 06 — deliver — shipped without a re-review: docs/spec/menu-bar-and-login.md, docs/spec/permissions-and-setup.md. Review round 1 by claude: APPROVED, with two doc nits and one owner-only note. Both nits are fixed in commit c567ba92. Finding 1 (nit) is fixed: docs/spec/permissions-and-setup.md:79 now says Rename…, … — b9ce8226
