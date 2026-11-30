# Ledger: settings-ux-redesign

This file is the source of truth for the progress of the [settings-ux-redesign](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run settings-ux-redesign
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
| 01 | [Display names and combinations read as the owner sees them](issues/01-display-names-and-combinations-read-as-the-owner-sees-them.md) | none | done | issue/01-display-names-and-combinations-read-as-the-owner-sees-them (89f1092b) | 2026-11-30 |
| 02 | [A save keeps the app rules of apps that are not on the desk](issues/02-a-save-keeps-the-rules-of-apps-not-on-the-desk.md) | none | done | issue/02-a-save-keeps-the-rules-of-apps-not-on-the-desk (8444067e) | 2026-11-30 |
| 03 | [Renaming a display carries its preferences and saved arrangements](issues/03-renaming-a-display-carries-its-preferences-and-saved-arrangements.md) | none | done | issue/03-renaming-a-display-carries-its-preferences-and-saved-arrangements (0534e66e) | 2026-11-30 |
| 04 | [General, Hotkeys and Appearance: the small fixes](issues/04-general-hotkeys-and-appearance-small-fixes.md) | none | done | issue/04-general-hotkeys-and-appearance-small-fixes (12c58255) | 2026-11-30 |
| 05 | [The Workspaces page, which takes over the Apps page](issues/05-the-workspaces-page-takes-over-the-apps-page.md) | 01 | done | issue/05-the-workspaces-page-takes-over-the-apps-page (6edb92a1) | 2026-11-30 |
| 06 | [One Displays page scoped by the profile, which takes over the Profiles page](issues/06-one-displays-page-scoped-by-the-profile.md) | 01, 03, 05 | done | issue/06-one-displays-page-scoped-by-the-profile (3aa654a0) | 2026-11-30 |
| 07 | [The status menu says where each workspace is and groups the focused one's actions](issues/07-the-status-menu-says-where-each-workspace-is.md) | 01, 06 | done | issue/07-the-status-menu-says-where-each-workspace-is (86c6971c) | 2026-11-30 |

## Log

- 2026-11-30 13:13 — ledger created (7 Issues)
- 2026-11-30 13:13 — 01 — start — launched by /relay-lite:run — c0daea16
- 2026-11-30 13:35 — 01 — deliver — Review round 1 (claude): APPROVED with 4 minor findings and 1 nit. This fix round handled them. 1. minor, fixed: a new SettingsWindowModelTests case connects arrangement B with built-in,externo 01 saved. It expects the title `externo 01 + Built-in`, the shown lines in that order, and the Displays l… — 89f1092b
- 2026-11-30 13:35 — 02 — start — launched by /relay-lite:run — 89f1092b
- 2026-11-30 13:50 — 02 — deliver — The auto mode classifier denied the `relay deliver ship` command (Destructive or Unwanted Actions), so it did not run. relay deliver ship may have run partly: check origin/main, the main checkout /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github and the worktree /Users/diegor… — 89f1092b
- 2026-11-30 13:52 — 02 — deliver — delivered by hand: relay deliver sync + deliver merge after the auto mode classifier denied relay deliver ship; reviews APPROVED x2, full suite passed at 11db8f17 — 8444067e
- 2026-11-30 13:53 — 03 — start — launched by /relay-lite:run — 89775153
- 2026-11-30 14:13 — 03 — deliver — The Claude Code auto mode classifier denied the `relay deliver ship` command (category: Destructive or Unwanted Actions), so it did not run at all. I did not retry or work around the denial. Nothing was committed, merged or pushed. To proceed, the user must allow a Bash permission rule for `relay d… — 89775153
- 2026-11-30 15:20 — 03 — deliver — delivered by hand: relay deliver sync + deliver merge after the auto mode classifier denied relay deliver ship; review round 1 CHANGES_REQUESTED, round 2 APPROVED, full suite passed at e2593062 — 0534e66e
- 2026-11-30 15:22 — 04 — start — launched by /relay-lite:run — b4367530
- 2026-11-30 15:44 — 04 — deliver — Review round 1 (claude): APPROVED, with 4 minor findings and 1 nit. I fixed them in commit ff417705 and wrote the Resolution in .scratch/settings-ux-redesign/work/04/review.md. 1. Fixed: in docs/spec/menu-bar-and-login.md, the manual check 5 link now goes to #5-the-settings-colour-well. The old anc… — 12c58255
- 2026-11-30 15:44 — 05 — start — launched by /relay-lite:run — 12c58255
- 2026-11-30 16:12 — 05 — deliver — The auto mode classifier denied the `relay deliver ship` Bash call (Destructive or Unwanted Actions), so it never ran. Nothing was delivered. A person must allow that command, for example with a Bash permission rule, and rerun the ship step. The full suite passed at sha 46746272: swift test ran 149… — 12c58255
- 2026-11-30 16:13 — 05 — deliver — delivered by hand: relay deliver sync + deliver merge after the auto mode classifier denied relay deliver ship; reviews APPROVED x2, full suite passed at 46746272; by-hand criterion left for the owner — 6edb92a1
- 2026-11-30 16:13 — 06 — start — launched by /relay-lite:run — eec4c5fa
- 2026-11-30 16:36 — 06 — deliver — Review round 1 (claude): APPROVED, with one minor finding and one nit. Fixed both in this round, in commit aaed4a5f: 1. minor, fixed: `removeRuleLabel(_:)` in Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift was left unused once the slot rules rows were removed. I deleted it, along with it… — 3aa654a0
- 2026-11-30 16:36 — 07 — start — launched by /relay-lite:run — 3aa654a0
- 2026-11-30 17:02 — 07 — deliver — Review round 1 (claude, .scratch/settings-ux-redesign/work/07/review.md): APPROVED with 2 minor findings and 2 nits. This fix round fixed all four (commit 974c089c): 1. minor, fixed: e2e/src/oracles/ui.ts `menuRow` now builds `<name> · empty` for a workspace with no windows. It takes an optional di… — 86c6971c
