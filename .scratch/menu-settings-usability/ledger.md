# Ledger: menu-settings-usability

This file is the source of truth for the progress of the [menu-settings-usability](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run menu-settings-usability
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
| 01 | [Removing an app rule or a slot rule asks first](issues/01-removing-an-app-rule-or-a-slot-rule-asks-first.md) | none | done | issue/01-removing-an-app-rule-or-a-slot-rule-asks-first (03caa7b2) | 2026-11-29 |
| 02 | [The Apps page says an arrangement save replaces its rules, and its rows keep one layout](issues/02-the-apps-page-says-a-save-replaces-its-rules.md) | none | done | issue/02-the-apps-page-says-a-save-replaces-its-rules (34d5fba1) | 2026-11-29 |
| 03 | [The Debug submenu shows only while ⌥ is held](issues/03-the-debug-submenu-shows-only-with-option.md) | none | done | issue/03-the-debug-submenu-shows-only-with-option (f228132c) | 2026-11-29 |
| 04 | [Rename… names the workspace it renames](issues/04-rename-names-the-workspace-it-renames.md) | none | done | issue/04-rename-names-the-workspace-it-renames (64878f60) | 2026-11-29 |
| 05 | [The Profiles page lists the connected combination's saved arrangement once](issues/05-the-connected-arrangement-is-listed-once.md) | none | done | issue/05-the-connected-arrangement-is-listed-once (e6e2ab4c) | 2026-11-29 |
| 06 | [The Settings window's texts name no CLI command](issues/06-settings-texts-name-no-cli-command.md) | none | done | issue/06-settings-texts-name-no-cli-command (5627e14b) | 2026-11-29 |
| 07 | [The Displays page lists only the workspace numbers a preference applies to](issues/07-displays-page-lists-only-numbers-that-apply.md) | 09 | done | issue/07-displays-page-lists-only-numbers-that-apply (bfa4d692) | 2026-11-29 |
| 08 | [The Hotkeys page groups its rows](issues/08-the-hotkeys-page-groups-its-rows.md) | none | done | issue/08-the-hotkeys-page-groups-its-rows (f59bc96a) | 2026-11-29 |
| 09 | [The Displays page says when a saved arrangement decides instead of the preferred displays](issues/09-displays-page-names-the-saved-arrangement.md) | none | done | issue/09-displays-page-names-the-saved-arrangement (37366272) | 2026-11-29 |

## Log

- 2026-11-29 22:18 — ledger created (9 Issues)
- 2026-11-29 22:18 — 01 — start — launched by /relay-lite:run — 8e3df9f7
- 2026-11-29 22:27 — 01 — deliver — shipped without a re-review: docs/manual-checks.md. Review round 1: APPROVED (.scratch/menu-settings-usability/work/01/review.md, by claude). Fixed finding 2 (nit, docs): manual check 18 has a new step 5 for the Apps page. Click remove on the Spotify row, read the alert, press Cancel, then click re… — 03caa7b2
- 2026-11-29 22:27 — 02 — start — launched by /relay-lite:run — b819b83b
- 2026-11-29 22:37 — 02 — deliver — Review round 1: APPROVED (.scratch/menu-settings-usability/work/02/review.md, by claude), with 2 minor findings and 1 nit. A fix round ran afterwards. - Finding 1 (minor, SettingsWindowView.swift:252) fixed: `fixedSize()` on the workspace picker is now `.frame(maxWidth: 160)` with `.layoutPriority(… — 34d5fba1
- 2026-11-29 22:37 — 03 — start — launched by /relay-lite:run — a0be61e5
- 2026-11-29 22:50 — 03 — deliver — shipped without a re-review: docs/manual-checks.md, docs/spec/menu-bar-and-login.md. Review round 1 (claude): APPROVED, with 1 minor finding and 1 nit, both fixed in docs. - Finding 1 (minor, OptionKeyAtMenuOpen.swift:33-36, wasHeld resets on didEndTracking before AppKit sends the chosen probe's ac… — f228132c
- 2026-11-29 22:50 — 04 — start — launched by /relay-lite:run — 7b8b08e6
- 2026-11-29 23:02 — 04 — deliver — Review round 1 (claude): APPROVED with 2 minor findings. Both are fixed in commit 0dbc5cb7. - Finding 1 (minor, StatusMenuModel.swift:259 with StatusMenu.swift:78, title computed at draw time): fixed in docs. The Multiple displays section of docs/spec/menu-bar-and-login.md now records an open point… — 64878f60
- 2026-11-29 23:02 — 05 — start — launched by /relay-lite:run — 9ca00d83
- 2026-11-29 23:12 — 05 — deliver — Review round 1 (claude): APPROVED, with 1 minor finding. Rejected for this step: finding 1, minor (owner-only), docs/manual-checks.md:537, the hand check that the running Profiles page shows one row and one remove control for the connected combination. It needs the owner's desk, real windows that m… — e6e2ab4c
- 2026-11-29 23:12 — 06 — start — launched by /relay-lite:run — 2ed98dc5
- 2026-11-29 23:21 — 06 — deliver — Review round 1: APPROVED (claude), with two nits. No fix round was needed. Finding 1 (nit) fixed, as this Issue comment records it: three texts contain `koko ` but name the app, not a command. They are at Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:270 ("Opens koko when you log in."),… — 5627e14b
- 2026-11-29 23:21 — 08 — start — launched by /relay-lite:run — bfbfec98
- 2026-11-29 23:31 — 08 — deliver — no findings to fix Reviews: round 1: CHANGES_REQUESTED (.scratch/menu-settings-usability/work/08/review.md, by claude); round 2: APPROVED (.scratch/menu-settings-usability/work/08/review-2.md, by claude) ticked 4 of 5 criteria, not ticked: By hand: the page shows four sections; recording a hotkey i… — f59bc96a
- 2026-11-29 23:31 — 09 — start — launched by /relay-lite:run — 9446365c
- 2026-11-29 23:42 — 09 — deliver — shipped without a re-review: docs/manual-checks.md, docs/spec/menu-bar-and-login.md. Review round 1: APPROVED (.scratch/menu-settings-usability/work/09/review.md, by claude). Fixed in the deliver step: finding 1 (minor). docs/spec/menu-bar-and-login.md now gives the multi-display status of the Disp… — 37366272
- 2026-11-29 23:42 — 07 — start — launched by /relay-lite:run — fac5967b
- 2026-11-29 23:55 — 07 — deliver — Review round 1: APPROVED (.scratch/menu-settings-usability/work/07/review.md, by claude), with 2 minor findings and 1 nit. A fix round followed. - Finding 1 (minor), fixed: the Displays footer in Sources/KokoSpaces/SettingsWindowView.swift used to read `rows.first?.disabledReason`, so it showed no … — bfa4d692
