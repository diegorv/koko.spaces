# Ledger: logging-audit-2026-12-02

This file is the source of truth for the progress of the logging-audit-2026-12-02 Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run logging-audit-2026-12-02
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
| 01 | [Every day-file record has a sequence number and a millisecond time, and `koko log` reports what it could not read](issues/01-record-identity-and-an-honest-reader.md) | 22 | done | issue/01-record-identity-and-an-honest-reader (fedc8d98) | 2026-12-02 |
| 02 | [A quit waits, for at most 1 s, until the day-file writer has written what it holds](issues/02-day-file-durability.md) | 01, 22 | done | issue/02-day-file-durability (a33949ee) | 2026-12-03 |
| 03 | [A live run judges the events of koko's own process only](issues/03-keep-tests-out-of-kokos-unified-log.md) | none | done | issue/03-keep-tests-out-of-kokos-unified-log (9349edf0) | 2026-12-03 |
| 04 | [No path, slot name, profile name or error text is logged public, and every error line shows type, domain and code](issues/04-privacy-fixes-and-one-failure-helper.md) | none | wontfix | | |
| 05 | [Every log call goes through EventLog, so effect failures and the lifecycle, trust, settings and socket lines reach the day file](issues/05-route-every-logger-through-eventlog.md) | 01, 04 | wontfix | | |
| 06 | [The `.info` and `.debug` lines of every category reach an always-on debug tier that `koko log --debug` merges with the events tier](issues/06-debug-tier.md) | 01, 02 | wontfix | | |
| 07 | [An event whose effects the stopped dispatcher dropped says so in the day file](issues/07-effects-line-dispatcher-outcomes-level-rule.md) | none | done | issue/07-effects-line-dispatcher-outcomes-level-rule (6824f0fd) | 2026-12-03 |
| 08 | [The Engine writes what an event changed in membership, profiles, rules, displays and focus, by comparing the state before and after](issues/08-engine-state-diffs.md) | 03 | wontfix | | |
| 09 | [A broken state invariant is written once as a fault, naming the event that broke it](issues/09-invariant-check-in-production.md) | none | done | issue/09-invariant-check-in-production (b5214e59) | 2026-12-03 |
| 10 | [A refused or no-op command, and a refused switch or focus inside the core, says why in the log](issues/10-decision-notes-and-command-refusal-reasons.md) | 03 | wontfix | | |
| 11 | [A switch says what it did, and a send or zone hotkey that did nothing says why](issues/11-core-refusal-notes-for-user-actions.md) | none | done | issue/11-core-refusal-notes-for-user-actions (f069ca3b) | 2026-12-03 |
| 12 | [A launch says whether it resumed the saved state, and what became of each saved window](issues/12-launch-relaunch-quit-and-trust-decisions.md) | 28 | done | issue/12-launch-relaunch-quit-and-trust-decisions (7581987e) | 2026-12-03 |
| 13 | [A window koko does not manage says why, and a window whose CoreGraphics id changed says so](issues/13-observation-fill-and-display-change-decisions.md) | none | done | issue/13-observation-fill-and-display-change-decisions (41c9dbec) | 2026-12-03 |
| 14 | [Loading, saving and dropping settings, state.json and variant-mirror data leaves a line in the day file](issues/14-settings-state-json-and-the-variant-mirror.md) | 04, 05, 10 | wontfix | | |
| 15 | [A failed window move or focus names where it broke, and a failed Accessibility registration is written](issues/15-accessibility-and-window-system-failure-lines.md) | none | done | issue/15-accessibility-and-window-system-failure-lines (e02d61f0) | 2026-12-03 |
| 16 | [Every failure of the command socket and every `koko` CLI outcome is written to the day file](issues/16-socket-server-and-cli-lines.md) | 01, 05 | wontfix | | |
| 17 | [Every alert, prompt and panel path in the app shell writes a line saying what it did, and events say where they came from](issues/17-app-shell-lines.md) | 05 | wontfix | | |
| 18 | [The mouse tap's re-enable, hotkey recording, a refused combination and the zone a drop highlighted are written](issues/18-hotkeys-mouse-tap-pointer-and-drag-outcomes.md) | none | done | issue/18-hotkeys-mouse-tap-pointer-and-drag-outcomes (b1b32487) | 2026-12-03 |
| 19 | [The overlay, focus border, HUD, bar snapshot, debug probes and every service write why they hid, failed, started or stopped](issues/19-overlay-hud-snapshot-probes-and-service-lifecycle.md) | 05, 06 | wontfix | | |
| 20 | [The docs read koko's own process, name SW-28's two public exceptions and state the log's multi-display status](issues/20-docs-and-specs.md) | none | done | issue/20-docs-and-specs (bed2862e) | 2026-12-03 |
| 21 | [The day files keep a line's private part in its own field, and only `koko log --private` prints it](issues/21-the-day-files-keep-the-private-part.md) | 01 | wontfix | | |
| 22 | [The day file keeps koko's error and lifecycle lines, the private part of every line, and which build ran](issues/22-the-day-file-keeps-error-lines-private-parts-and-the-build.md) | none | done | issue/22-the-day-file-keeps-error-lines-private-parts-and-the-build (79f713de) | 2026-12-02 |
| 23 | [The day file names what koko asked for on each event, and which window each activation named](issues/23-the-day-file-names-the-effects-of-each-event-and-each-activation.md) | none | done | issue/23-the-day-file-names-the-effects-of-each-event-and-each-activation (e09eeed2) | 2026-12-02 |
| 24 | [The Engine writes what each event changed: windows joining, going and moving, zone placements, workspace numbers, places, the focused display, display changes, restore bursts and apps that stop answering](issues/24-the-engine-writes-what-each-event-changed.md) | none | done | issue/24-the-engine-writes-what-each-event-changed (80bcd501) | 2026-12-02 |
| 25 | [The Engine writes what each drag did: move or resize, and where the drop ended](issues/25-the-engine-writes-what-each-drag-did.md) | none | done | issue/25-the-engine-writes-what-each-drag-did (e8817eb8) | 2026-12-02 |
| 26 | [The Engine writes the front-to-back order of the windows on each display when it changes](issues/26-the-engine-writes-the-window-stacking-order.md) | none | done | issue/26-the-engine-writes-the-window-stacking-order (d619a392) | 2026-12-02 |
| 27 | [The day file records changes to variants, saved arrangements, profiles and the desk view, and what state.json and settings.json load and write](issues/27-the-day-file-keeps-variants-arrangements-profiles-and-what-the-json-files-hold.md) | none | done | issue/27-the-day-file-keeps-variants-arrangements-profiles-and-what-the-json-files-hold (4d1f67b2) | 2026-12-03 |
| 28 | [A gone window whose place was filled in the same event says so, and a place that ended says why](issues/28-a-gone-window-whose-place-was-filled-and-why-a-place-ended.md) | none | done | issue/28-a-gone-window-whose-place-was-filled-and-why-a-place-ended (7406ae25) | 2026-12-03 |
| 29 | [Small log fixes: the variant mirror's problem line, the day file's own error, the burst settings and native tiling](issues/29-small-log-fixes-mirror-problem-log-file-error-burst-settings-native-tiling.md) | none | done | issue/29-small-log-fixes-mirror-problem-log-file-error-burst-settings-native-tiling (80cca3ff) | 2026-12-03 |
| 30 | [A window that joined elsewhere instead of filling its waiting place, and a returned place that took none, say why](issues/30-a-window-that-did-not-fill-its-waiting-place-says-why.md) | none | wontfix | | |

## Log

- 2026-12-02 21:55 — ledger created (26 Issues)
- 2026-12-02 21:55 — 22 — start — launched by /relay-lite:run — 9dddfbae
- 2026-12-02 22:19 — ledger updated (title of 01, 02; blocked by of 01, 02)
- 2026-12-02 22:24 — 22 — deliver — Review round 1 (claude): APPROVED with 3 minor findings and 1 nit. A fix round ran (commit 62a9ecb0). - Fixed, finding 1 (Engine.swift:513-514): the park-point mark is no longer reset by a scan that does not see the window. The new `WorkspaceState.windowsSeen(in:)` lists the windows an answered app… — 79f713de
- 2026-12-02 22:24 — 23 — start — launched by /relay-lite:run — 79f713de
- 2026-12-02 22:38 — 23 — deliver — Review round 1 (claude): APPROVED, with 2 minor findings and 1 nit. I fixed both minor findings. - Finding 1 (minor) fixed: `Engine.process` now takes the activation line's private part (the bundle id) from the named tracked window. If that window is not tracked, it takes it from any window in `bef… — e09eeed2
- 2026-12-02 22:38 — 24 — start — launched by /relay-lite:run — e09eeed2
- 2026-12-02 23:01 — 24 — deliver — Review round 1 (review.md, claude): CHANGES_REQUESTED, then a fix round ran. Review round 2 (review-2.md, claude): APPROVED with one minor finding, fixed here. Fixed: minor finding 1 (Issue 13 tracking gap for P2-68). Issue 13 now has a dated comment (.scratch/logging-audit-2026-12-02/issues/13-obs… — 80bcd501
- 2026-12-02 23:01 — 25 — start — launched by /relay-lite:run — 80bcd501
- 2026-12-02 23:18 — 25 — deliver — no findings to fix Reviews: round 1: CHANGES_REQUESTED (.scratch/logging-audit-2026-12-02/work/25/review.md, by claude); round 2: APPROVED (.scratch/logging-audit-2026-12-02/work/25/review-2.md, by claude) ticked 6 of 6 criteria sync clean, merge merged subject: feat: the engine writes what each dr… — e8817eb8
- 2026-12-02 23:18 — 26 — start — launched by /relay-lite:run — e8817eb8
- 2026-12-02 23:34 — 26 — deliver — shipped without a re-review: docs/spec/persistence-and-recovery.md. Review round 1 (claude): APPROVED with one minor finding. Fixed minor 1 (Engine.swift:550 / persistence-and-recovery.md:251): the spec's stacking bullet now says the list is read in the same step as the observation that changed the… — d619a392
- 2026-12-02 23:34 — 01 — start — launched by /relay-lite:run — d619a392
- 2026-12-02 23:49 — 01 — deliver — Review round 1 (claude): APPROVED, with one minor finding. Fixed, minor: after this change, `EventLogFile.read(folder:)` (Sources/KokoPlatform/EventLogFile/EventLogFile.swift) and `EventLogRecord.records(in:)` (Sources/KokoCore/EventLog/EventLogRecord.swift) are called only by tests. I used the rev… — fedc8d98
- 2026-12-02 23:49 — 02 — start — launched by /relay-lite:run — fedc8d98
- 2026-12-03 00:06 — 02 — deliver — Review round 1 (claude): APPROVED, with 3 minor findings and 1 nit. A fix round followed (commits 870c03d1 and the resolution commit). Fixed: - Finding 1 (minor), EngineDispatchTests.swift:1467. Once the flush is done the day file is closed. The test then reads the file again and asserts that the r… — a33949ee
- 2026-12-03 08:48 — ledger updated (title of 03, 07, 09; blocked by of 07, 09)
- 2026-12-03 08:49 — 03 — start — launched by /relay-lite:run — 62afe04b
- 2026-12-03 08:55 — 03 — deliver — Review round 1 (claude): APPROVED. It had no blocker, major or minor findings, so nothing needed fixing. Both nits were left as they are and recorded under "## Resolution" in .scratch/logging-audit-2026-12-02/work/03/review.md: - not fixed (nit): `skills/koko/SKILL.md:127`: the added sentence "The … — 9349edf0
- 2026-12-03 08:55 — 07 — start — launched by /relay-lite:run — 9349edf0
- 2026-12-03 09:05 — 07 — deliver — shipped without a re-review: docs/spec/persistence-and-recovery.md. Review round 1 (claude): APPROVED, with 1 nit. Fixed the nit: at docs/spec/persistence-and-recovery.md:248 the bullet said "an observation's re-parks". It now says "an observation's effects (its re-parks among them)", because an ob… — 6824f0fd
- 2026-12-03 09:05 — 09 — start — launched by /relay-lite:run — 6824f0fd
- 2026-12-03 09:13 — ledger updated (added 27)
- 2026-12-03 09:23 — 09 — deliver — Review round 1 (claude): APPROVED with 3 minor findings. This fix round fixed two of them and rejected one (commit a31f87c4). - Finding 1 (fixed): the invariant details showed ids in Swift's default form, like `WindowKey(rawValue: 306) is in 0 workspaces`. Every id in Sources/KokoCore/Workspace/Wor… — b5214e59
- 2026-12-03 09:33 — 27 — start — launched by /relay-lite:run — b5214e59
- 2026-12-03 09:56 — 27 — deliver — Review round 1 (claude): APPROVED, with 1 minor finding and 1 nit. I fixed both. - Minor 1, fixed: added the test `an unsettled mirror writes its skip once, and again after a write of the file succeeded` in Tests/KokoPlatformTests/VariantMirrorRecoveryTests.swift. A failed variants save leaves the … — 4d1f67b2
- 2026-12-03 10:12 — ledger updated (added 28, 29, 30; title of 11, 12, 13, 15, 18, 20; blocked by of 11, 12, 13, 15, 18, 20; wontfix 04, 05, 06, 08, 10, 14, 16, 17, 19)
- 2026-12-03 15:14 — 28 — start — launched by /relay-lite:run — 4b6669d1
- 2026-12-03 15:24 — 28 — deliver — Review round 1 (claude): APPROVED, with 1 minor finding and 1 nit, and both are fixed. Finding 1 (minor, EventChangeLinesTests.swift:152): the "same workspace" part of the filled-by rule is now pinned. A new case has member 4 held by window 8 in ws 2 after the event and expects `window 7 gone -> fo… — 7406ae25
- 2026-12-03 15:24 — 12 — start — launched by /relay-lite:run — 7406ae25
- 2026-12-03 15:41 — 12 — deliver — Review round 1 (claude): APPROVED with 2 minor findings and 1 nit. All three are fixed in commit 240ad3d5. 1. minor, fixed: a re-matched window on a resumed launch writes `left alone`/`back` when its flag changed while koko was stopped. I kept the reading discovery and the spec take: the window wri… — 7581987e
- 2026-12-03 15:41 — 13 — start — launched by /relay-lite:run — 7581987e
- 2026-12-03 15:56 — 13 — deliver — Review round 1 (claude): APPROVED, with 2 minor findings and 1 nit. Fixed, finding 1 (minor): a resumed launch writes `window <k> cg <old> -> <new>` for each re-matched window whose CoreGraphics id changed. That line is kept, because it reports exactly that re-match. docs/spec/persistence-and-recov… — 41c9dbec
- 2026-12-03 15:57 — 15 — start — launched by /relay-lite:run — 41c9dbec
- 2026-12-03 16:17 — 15 — deliver — Review round 1 (claude): APPROVED, with 1 minor finding and 1 nit. Fixed, finding 1 (minor): the once-per-app report state was kept per worker. An app whose activation policy changed from regular to accessory and back kept its pid but got a new worker, so it could write a second registration-failur… — e02d61f0
- 2026-12-03 16:17 — 29 — start — launched by /relay-lite:run — e02d61f0
- 2026-12-03 16:32 — 29 — deliver — Review round 1 (claude): APPROVED, with 1 minor finding and 2 nits; a fix round ran. - Finding 1 (minor), fixed: Engine+VariantRecovery.swift `reportMirrorProblem` now drops the final period of the HUD sentence before `logError`, so a mirror line reads `...and retry: NSError 513` like the other log… — 80cca3ff
- 2026-12-03 16:43 — 11 — start — launched by /relay-lite:run — 80cca3ff
- 2026-12-03 17:15 — 11 — deliver — no findings to fix Reviews: round 1: CHANGES_REQUESTED (.scratch/logging-audit-2026-12-02/work/11/review.md, by claude); round 2: APPROVED (.scratch/logging-audit-2026-12-02/work/11/review-2.md, by claude) ticked 7 of 7 criteria sync rebased, merge merged subject: feat: a switch says what it did, a… — f069ca3b
- 2026-12-03 17:15 — 18 — start — launched by /relay-lite:run — eb97bf0a
- 2026-12-03 17:31 — 18 — deliver — no findings to fix Reviews: round 1: APPROVED (.scratch/logging-audit-2026-12-02/work/18/review.md, by claude) ticked 6 of 6 criteria sync rebased, merge merged — b1b32487
- 2026-12-03 17:31 — 20 — start — launched by /relay-lite:run — b1b32487
- 2026-12-03 17:42 — 20 — deliver — shipped without a re-review: docs/manual-checks.md, docs/spec/cli.md, docs/spec/persistence-and-recovery.md. Review round 1 (claude): APPROVED with 3 nits. All three were docs-only and are fixed in commit 17980c1c. (1) docs/spec/persistence-and-recovery.md:242: the .debug read list now uses the nam… — bed2862e
- 2026-12-04 12:15 — ledger updated (wontfix 30)
