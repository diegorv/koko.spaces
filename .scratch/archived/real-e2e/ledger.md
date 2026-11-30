# Ledger: real-e2e

This file is the source of truth for the progress of the [real-e2e](spec.md) Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run real-e2e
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
| 01 | [The e2e harness runs an empty scenario and writes its report](issues/01-the-e2e-harness-runs-an-empty-scenario-and-writes-its-report.md) | none | done | issue/01-the-e2e-harness-runs-an-empty-scenario-and-writes-its-report (c9217cb) | 2026-11-24 |
| 02 | [Backup, restore and preflight protect the owner's state](issues/02-backup-restore-and-preflight-protect-the-owners-state.md) | 01 | done | issue/02-backup-restore-and-preflight-protect-the-owners-state (5109de8) | 2026-11-24 |
| 03 | [The koko driver and the independent oracles](issues/03-the-koko-driver-and-the-independent-oracles.md) | 01 | done | issue/03-the-koko-driver-and-the-independent-oracles (6ba8bbc) | 2026-11-24 |
| 04 | [kh, the Swift hands](issues/04-kh-the-swift-hands.md) | 01 | done | issue/04-kh-the-swift-hands (1f5dab2) | 2026-11-24 |
| 05 | [Apps, the throwaway window, the throwaway Chrome profile and agent-desktop](issues/05-apps-the-throwaway-window-the-throwaway-chrome-profile-and-agent-desktop.md) | 03, 04 | done | issue/05-apps-the-throwaway-window-the-throwaway-chrome-profile-and-agent-desktop (7929e29) | 2026-11-24 |
| 06 | [The owner's windows go back where they were after a run](issues/06-the-owners-windows-go-back-where-they-were-after-a-run.md) | 02, 03, 05 | done | issue/06-the-owners-windows-go-back-where-they-were-after-a-run (4809f2e) | 2026-11-24 |
| 07 | [Live run 1: the probe run on the owner's Mac](issues/07-live-run-1-the-probe-run-on-the-owners-mac.md) | 02, 05, 06 | done | main (a79288ab) | 2026-11-25 |
| 08 | [build-01 and day-01: from nothing to the morning desk](issues/08-build-01-and-day-01-from-nothing-to-the-morning-desk.md) | 07, 24, 27, 28, 29 | done | issue/08-build-01-and-day-01-from-nothing-to-the-morning-desk (d9487c18) | 2026-11-25 |
| 09 | [Live run 2: the morning desk, twice](issues/09-live-run-2-the-morning-desk-twice.md) | 08 | done | main (2b9d203b) | 2026-11-26 |
| 10 | [day-02 and zones-01: a focus hour, a second Chrome, and fiddling with the split](issues/10-day-02-and-zones-01-a-focus-hour-a-second-chrome-and-fiddling-with-the-split.md) | 09, 22 | done | issue/10-day-02-and-zones-01-a-focus-hour-a-second-chrome-and-fiddling-with-the-split (3658f8dd) | 2026-11-26 |
| 11 | [day-03 and displays-01: a call, and two screens all day](issues/11-day-03-and-displays-01-a-call-and-two-screens-all-day.md) | 09, 10 | done | issue/11-day-03-and-displays-01-a-call-and-two-screens-all-day (5eb1896d) | 2026-11-26 |
| 12 | [day-04 and zones-02: notes on the laptop, and rearranging by hand](issues/12-day-04-and-zones-02-notes-on-the-laptop-and-rearranging-by-hand.md) | 09, 11, 22 | done | issue/12-day-04-and-zones-02-notes-on-the-laptop-and-rearranging-by-hand (b1514a7a) | 2026-11-26 |
| 13 | [presets-01, presets-02 and presets-04: variants, seats and my own templates](issues/13-presets-01-presets-02-and-presets-04-variants-seats-and-my-own-templates.md) | 09 | done | issue/13-presets-01-presets-02-and-presets-04-variants-seats-and-my-own-templates (34fa8d30) | 2026-11-26 |
| 14 | [presets-03 and apps-01: rules, and apps that quit and come back](issues/14-presets-03-and-apps-01-rules-and-apps-that-quit-and-come-back.md) | 09 | wontfix | | |
| 15 | [day-05, koko-01 and settings-01: the evening, the next morning, a crash, and settings](issues/15-day-05-koko-01-and-settings-01-the-evening-the-next-morning-a-crash-and-settings.md) | 09 | wontfix | | |
| 16 | [displays-02: a display change and the first switch after it](issues/16-displays-02-a-display-change-and-the-first-switch-after-it.md) | 11 | wontfix | | |
| 17 | [Run profiles, `--issue` and the `E2E:` line](issues/17-run-profiles-issue-and-the-e2e-line.md) | 08 | done | issue/17-run-profiles-issue-and-the-e2e-line (33da2f1a) | 2026-11-26 |
| 18 | [Live run 3: the full suite](issues/18-live-run-3-the-full-suite.md) | 10, 11, 12, 13, 14, 15, 16, 17 | wontfix | | |
| 19 | [docs/manual-checks.md holds the checks that need hands](issues/19-docs-manual-checks-md-holds-the-checks-that-need-hands.md) | none | done | issue/19-docs-manual-checks-md-holds-the-checks-that-need-hands (d46d04a) | 2026-11-24 |
| 20 | [Delete the old smoke](issues/20-delete-the-old-smoke.md) | 18, 19 | wontfix | | |
| 21 | [The crash drill expects snapshot.json byte-equal after koko relaunched](issues/21-the-crash-drill-expects-snapshot-json-byte-equal-after-koko-relaunched.md) | none | done | | |
| 22 | [kh mouse drag gives up on a window that follows one step behind](issues/22-kh-mouse-drag-gives-up-on-a-window-that-follows-one-step-behind.md) | none | done | issue/22-kh-mouse-drag-gives-up-on-a-window-that-follows-one-step-behind (72284f36) | 2026-11-25 |
| 23 | [kh reads the system-wide focus, so it cannot see koko's prompt field or the sink](issues/23-kh-reads-the-system-wide-focus-so-it-cannot-see-kokos-prompt-field.md) | none | done | main (f655b20) | 2026-11-25 |
| 24 | [Probe bodies P05, P06 and X3 misread the desk](issues/24-probe-bodies-p05-p06-and-x3-misread-the-desk.md) | none | done | issue/24-probe-bodies-p05-p06-and-x3-misread-the-desk (0f995608) | 2026-11-25 |
| 25 | [The throwaway Chrome profile stays after a run](issues/25-the-throwaway-chrome-profile-stays-after-a-run.md) | none | done | main (49224ab) | 2026-11-25 |
| 26 | [The owner watch reads owner input when nobody touched the Mac](issues/26-the-owner-watch-reads-owner-input-when-nobody-touched-the-mac.md) | none | done | issue/26-the-owner-watch-reads-owner-input-when-nobody-touched-the-mac (38d69da1) | 2026-11-25 |
| 27 | [The owner's own Chrome is a test app](issues/27-the-owners-own-chrome-is-a-test-app.md) | none | done | issue/27-the-owners-own-chrome-is-a-test-app (0a01bcd5) | 2026-11-25 |
| 28 | [Probes P07, P09, P10 and P14 misread the desk after the owner's Chrome joined](issues/28-probes-p07-p09-p10-and-p14-misread-the-desk-after-the-owners-chrome.md) | none | done | issue/28-probes-p07-p09-p10-and-p14-misread-the-desk-after-the-owners-chrome (e51e4c72) | 2026-11-25 |
| 29 | [P07 misses GitHub Desktop and Chrome, and P01 misses a hotkey in both modes](issues/29-p07-misses-github-desktop-and-chrome-and-p01-misses-a-hotkey-in-both-modes.md) | none | done | issue/29-p07-misses-github-desktop-and-chrome-and-p01-misses-a-hotkey-in-both-modes (65ba210b) | 2026-11-25 |
| 30 | [Probe answers change from one run to the next](issues/30-probe-answers-change-from-one-run-to-the-next.md) | none | done | main (46deafa4) | 2026-11-26 |
| 31 | [The first hotkey of a run arms the hotkeys and loses the focused display](issues/31-the-first-hotkey-of-a-run-arms-and-loses-the-focused-display.md) | none | done | issue/31-the-first-hotkey-of-a-run-arms-and-loses-the-focused-display (90dec873) | 2026-11-26 |
| 32 | [A VS Code the suite opened stays after a failed run, and the next run takes it for the owner's](issues/32-a-vs-code-the-suite-opened-stays-after-a-failed-run.md) | none | done | issue/32-a-vs-code-the-suite-opened-stays-after-a-failed-run (9eeb7d72) | 2026-11-26 |
| 33 | [day-01 moves windows across displays by AX, which koko now puts back](issues/33-day-01-moves-windows-across-displays-by-ax-which-koko-now-puts-back.md) | none | done | issue/33-day-01-moves-windows-across-displays-by-ax-which-koko-now-puts-back (580fc85b) | 2026-11-26 |
| 34 | [After `koko send`, focusing VS Code on the AW leaves the MacBook the focused display](issues/34-after-koko-send-focusing-vs-code-on-the-aw-leaves-the-macbook-focused.md) | none | done | issue/34-after-koko-send-focusing-vs-code-on-the-aw-leaves-the-macbook-focused (cbcd2134) | 2026-11-26 |
| 35 | [kh cannot read the focus of an Electron window, so a key to VS Code is refused](issues/35-kh-cannot-read-the-focus-of-an-electron-window-so-a-key-to-vs-code-is-refused.md) | none | done | issue/35-kh-cannot-read-the-focus-of-an-electron-window-so-a-key-to-vs-code-is-refused (7a21f9d4) | 2026-11-26 |
| 36 | [Zone hotkeys with an F key (⌃⌥⌘F1–F9) never reach koko](issues/36-zone-hotkeys-with-an-f-key-never-reach-koko.md) | none | done | issue/36-zone-hotkeys-with-an-f-key-never-reach-koko (19d76b41) | 2026-11-26 |
| 37 | [day-01: no seat after a panel layout or a Chrome drag, and GitHub Desktop brought to the wrong workspace](issues/37-day-01-seats-after-a-panel-layout-and-a-chrome-drag-and-gh-brought-into-the-wrong-workspace.md) | none | done | issue/37-day-01-seats-after-a-panel-layout-and-a-chrome-drag-and-gh-brought-into-the-wrong-workspace (af96ecc3) | 2026-11-26 |
| 38 | [A closed Chrome window stays in the CG list off screen, so the suite thinks it did not close](issues/38-a-closed-chrome-window-stays-in-the-cg-list-off-screen.md) | none | done | issue/38-a-closed-chrome-window-stays-in-the-cg-list-off-screen (66b2d38e) | 2026-11-26 |
| 39 | [A probe run merges into the committed facts instead of replacing them](issues/39-a-probe-run-merges-into-the-committed-facts.md) | none | done | issue/39-a-probe-run-merges-into-the-committed-facts (46deafa4) | 2026-11-26 |
| 40 | [The P07 drags move GitHub Desktop, Chrome and the divider](issues/40-the-p07-drags-move-github-desktop-chrome-and-the-divider.md) | none | wontfix | | |
| 41 | [A context-menu driver so presets02.c5 and c6 rename and overwrite a template](issues/41-a-context-menu-driver-so-presets02-c5-and-c6-rename-and-overwrite-a-template.md) | none | wontfix | | |
| 42 | [Refuse aliased display roles before a live run](issues/42-refuse-aliased-display-roles-before-a-live-run.md) | none | done | issue/42-43-live-preflight-and-seed (e084c3ea) | 2026-11-26 |
| 43 | [Recognize current mirror receipt metadata in the seed check](issues/43-accept-verified-mirror-receipt-in-seed-check.md) | none | done | issue/42-43-live-preflight-and-seed (e084c3ea; live checkpoint validated) | 2026-11-26 |
| 44 | [Run the daily scenarios with the AW as main](issues/44-run-the-daily-scenarios-with-aw-main.md) | 42 | wontfix | | 2026-11-26 |
| 45 | [VS Code focus failure blocks later scenario starts](issues/45-vscode-focus-failure-blocks-scenario-rebuilds.md) | none | wontfix | | 2026-11-27 |

## Log

- 2026-11-24 04:06 — ledger created (20 Issues)
- 2026-11-24 04:06 — 01 — start — launched by /relay-lite:run — e28deef
- 2026-11-24 04:36 — 01 — deliver — merged as c9217cb after 3 review rounds (CHANGES_REQUESTED, APPROVED, APPROVED); 10 findings fixed, find -delete and the login/<asid> domain check left open; swift test and bun test pass — c9217cb
- 2026-11-24 04:50 — 02 — start — launched by /relay-lite:run — c9217cb
- 2026-11-24 05:32 — 02 — deliver — merged as 5109de8 after 2 review rounds (APPROVED, APPROVED); review.md findings fixed, finding 8 deferred to Issue 04; swift test, bun test and typecheck pass — 5109de8
- 2026-11-24 05:32 — 03 — start — launched by /relay-lite:run — b16fd8b
- 2026-11-24 06:14 — 03 — deliver — merged as 6ba8bbc after 2 review rounds (CHANGES_REQUESTED, APPROVED); round 1 findings fixed; swift test, bun test and typecheck pass — 6ba8bbc
- 2026-11-24 06:14 — 04 — start — launched by /relay-lite:run — c078b28
- 2026-11-24 07:00 — 04 — deliver — merged as 1f5dab2 after 2 review rounds (CHANGES_REQUESTED, APPROVED); round 1 findings fixed; swift test, bun test and typecheck pass — 1f5dab2
- 2026-11-24 07:01 — 05 — start — launched by /relay-lite:run — e1ebb17
- 2026-11-24 07:46 — 05 — deliver — merged as 7929e29 after 2 review rounds (APPROVED, APPROVED); guard and app-driver fixes in ed32688; one minor finding (Chrome reopen allowed for any suite pid) left for Issue 06; swift test, bun test and typecheck pass — 7929e29
- 2026-11-24 07:47 — 06 — start — launched by /relay-lite:run — 396af0f
- 2026-11-24 08:37 — 06 — deliver — merged as 4809f2e after 3 review rounds (CHANGES_REQUESTED, APPROVED, APPROVED); 5 findings and 1 nit fixed; no-sleep lint failure fixed at deliver; swift test, bun test and typecheck pass — 4809f2e
- 2026-11-24 08:37 — 19 — start — launched by /relay-lite:run — 4809f2e
- 2026-11-24 09:02 — 19 — deliver — merged as d46d04a after 2 review rounds (CHANGES_REQUESTED, APPROVED); round 1 findings on checks 7, 8, 9 and cp prompts fixed; swift test, bun test and typecheck pass — d46d04a
- 2026-11-25 16:48 — ledger updated (added 21, 22, 23, 24, 25, 26)
- 2026-11-25 17:02 — 26 — start — launched by /relay-lite:run — d8a6ae48
- 2026-11-25 17:23 — 26 — deliver — Review round 1: APPROVED (.scratch/real-e2e/work/26/review.md, by claude), with 2 minor findings and 2 nits. This fix round changed code, so it needs a re-review before delivery. No deliver sync or deliver merge was run. Fixes (commits e9a7bdb6 and e3d85abb): - Finding 1 (minor), fixed. In e2e/src/… — 38d69da1
- 2026-11-25 19:37 — ledger updated (added 27; blocked by of 08, 10, 12)
- 2026-11-25 19:39 — 07 — deliver — delivered by hand: Part A on main, Part B live runs 1 (2026-11-24) and 1c (20261125-192700-e70246b, ran to its end) on the owner's Mac; P02 closed by the owner, P05/P06 carried by 24, P14/X5 by 22 — a79288ab
- 2026-11-25 19:39 — 23 — deliver — delivered by hand: f655b20 on main; P13 verified live in run 20261125-192700-e70246b; the sink half (P02) closed by the owner — f655b202
- 2026-11-25 19:39 — 25 — deliver — delivered by hand: 49224ab on main; verified live in run 20261125-192700-e70246b (temp folder trashed, Leftovers none) — 49224ab6
- 2026-11-25 19:39 — 22 — start — launched by /relay-lite:run — a79288ab
- 2026-11-25 20:00 — 22 — deliver — Delivered with no code changes. Review round 1 (claude, .scratch/real-e2e/work/22/review.md) returned APPROVED, so there was no fix round. after-review returned [], meaning nothing outside .scratch/ changed since the review. How each finding was handled: - Finding 1 (minor, no acceptance criteria i… — 72284f36
- 2026-11-25 20:00 — 24 — start — launched by /relay-lite:run — ff88045a
- 2026-11-25 20:19 — 24 — deliver — Review round 1 (claude): APPROVED, with 3 minor findings and 1 nit. I ran a fix round on it in commit 1baf1f4d, and it changed code, so the branch needed a re-review before delivery. Nothing was delivered at that point: no deliver sync and no deliver merge ran. Fixes: 1. Finding 1, fixed in e2e/src… — 0f995608
- 2026-11-25 20:20 — 27 — start — launched by /relay-lite:run — a68e7dc2
- 2026-11-25 20:48 — 27 — deliver — Two review rounds ran before this fix round. Round 1 (.scratch/real-e2e/work/27/review.md) was CHANGES_REQUESTED. Round 2 (.scratch/real-e2e/work/27/review-2.md) was APPROVED with 2 minor findings and 1 nit. Fixes are in commit 968f1c78: 1. Minor finding 1, fixed. In e2e/src/core/guard.ts the Chrom… — 0a01bcd5
- 2026-11-25 21:25 — ledger updated (added 28; blocked by of 08)
- 2026-11-25 21:25 — 28 — start — launched by /relay-lite:run — 4513621f
- 2026-11-25 21:47 — 28 — deliver — Review rounds: round 1 CHANGES_REQUESTED (.scratch/real-e2e/work/28/review.md), then a fix round, then round 2 APPROVED (.scratch/real-e2e/work/28/review-2.md). This deliver step changed no code. I rejected round 2's finding 1 (minor: give Todoist the 1920x30 strip in the fake desk). Its fix only a… — e51e4c72
- 2026-11-25 22:34 — ledger updated (added 29; blocked by of 08)
- 2026-11-25 22:34 — 29 — start — launched by /relay-lite:run — 8150547e
- 2026-11-25 22:55 — 29 — deliver — Issue 29 is merged and pushed to main as 65ba210b. Round 1 asked for changes (review.md) and a fix round followed. Round 2 approved it with no findings (review-2.md), so this step had nothing to fix. after-review returned [], so no further re-review was needed. review-ticks ticked 6 of the 7 criter… — 65ba210b
- 2026-11-25 22:59 — ledger updated (added 30)
- 2026-11-25 22:59 — 08 — start — launched by /relay-lite:run — ffcf4f88
- 2026-11-25 23:47 — 08 — deliver — Review round 1 (claude, .scratch/real-e2e/work/08/review.md): APPROVED with 1 major and 8 minor findings. I fixed them in commit 48f76396. The fixes touch code, so delivery waits for a re-review. No deliver sync or merge ran. Fixes: 1. (major) build01.c11 would have failed on every live run. koko r… — d9487c18
- 2026-11-25 23:49 — ledger updated (added 31)
- 2026-11-25 23:49 — 31 — start — launched by /relay-lite:run — 5d63fdf3
- 2026-11-25 23:50 — 17 — start — launched by /relay-lite:run — 5d63fdf3
- 2026-11-26 00:04 — 31 — deliver — Review round 1: APPROVED (claude), with 1 minor finding and 2 nits. A fix round ran and fixed all three. Fixes, in commit d2423d73: 1. minor (fixtures.ts:567-569, the focus can move again after the re-assert): when postKey has just armed, it now waits until focusedDisplay holds for 300 ms (3 reads … — 90dec873
- 2026-11-26 00:06 — ledger updated (added 32)
- 2026-11-26 00:08 — ledger updated (added 33)
- 2026-11-26 00:12 — 17 — deliver — Issue 17 delivered. Review round 1: APPROVED (claude), with 3 minor findings, all fixed in commit a0cdae68. Review round 2: APPROVED (claude). `relay deliver ship` ticked 8 of 8 criteria, rebased on origin/main and merged. The 3 round-1 fixes: 1. A cut scenario now lists only the steps before its c… — 33da2f1a
- 2026-11-26 00:12 — 33 — start — launched by /relay-lite:run — 33da2f1a
- 2026-11-26 00:13 — 32 — start — launched by /relay-lite:run — 33da2f1a
- 2026-11-26 00:25 — 33 — deliver — Review rounds: round 1 APPROVED (.scratch/real-e2e/work/33/review.md, by claude). This fix round made code changes, so the branch needs a re-review before delivery. Nothing has been delivered yet: no deliver sync and no deliver merge ran. Fixes (commit 745bd727): - Finding 1 (minor), fixed: in e2e/… — 580fc85b
- 2026-11-26 00:27 — ledger updated (added 34)
- 2026-11-26 00:27 — 34 — start — launched by /relay-lite:run — af52f178
- 2026-11-26 00:33 — 32 — deliver — Review round 1 was APPROVED (.scratch/real-e2e/work/32/review.md, by claude). It had 3 minor findings and 1 nit, and this fix round fixed all three minors. Commit 3bcb7186 changes code (apps.ts, apps.test.ts, run.test.ts), so it needs a re-review before delivery. Nothing was delivered: no deliver s… — 9eeb7d72
- 2026-11-26 00:43 — 34 — deliver — Review rounds: round 1 CHANGES_REQUESTED (.scratch/real-e2e/work/34/review.md, 1 blocker, 1 major, 1 minor, 1 nit), resolved in a fix round. Round 2 APPROVED (.scratch/real-e2e/work/34/review-2.md). Deliver changed no code. It added a "## Resolution" section to review-2.md. Finding 1 (minor: the st… — cbcd2134
- 2026-11-26 00:45 — ledger updated (added 35)
- 2026-11-26 00:45 — 35 — start — launched by /relay-lite:run — eef40764
- 2026-11-26 01:01 — 35 — deliver — Review round 1: APPROVED (.scratch/real-e2e/work/35/review.md, by claude), with 4 minor findings and 1 nit. I fixed three of the minors in commit 73f063fa. Those fixes change code, so the branch needs a re-review before delivery. Nothing was delivered, and the worktree is still there. Fixes: - Find… — 7a21f9d4
- 2026-11-26 01:05 — ledger updated (added 36)
- 2026-11-26 01:05 — 36 — start — launched by /relay-lite:run — 1096d8d0
- 2026-11-26 01:21 — 36 — deliver — Review rounds: round 1 APPROVED (.scratch/real-e2e/work/36/review.md, by claude), with 1 minor finding and 2 nits. A fix round ran for the minor finding. It changed Swift code, so the branch needed a re-review before delivery. Round 2 APPROVED (.scratch/real-e2e/work/36/review-2.md, by claude). Fix… — 19d76b41
- 2026-11-26 01:24 — ledger updated (added 37)
- 2026-11-26 01:24 — 37 — start — launched by /relay-lite:run — f0190311
- 2026-11-26 01:50 — 37 — deliver — Review round 1: APPROVED (.scratch/real-e2e/work/37/review.md, by claude), with three minor findings and one nit. This fix round changed code, so it needs a re-review before delivery. Nothing was delivered: no deliver sync or deliver merge ran. Fixes (commit c66745ec): - Finding 2 (minor), fixed. I… — af96ecc3
- 2026-11-26 01:52 — ledger updated (added 38)
- 2026-11-26 01:52 — 38 — start — launched by /relay-lite:run — 4e650594
- 2026-11-26 02:05 — 38 — deliver — Review rounds: round 1 APPROVED (claude), with two minor findings and one nit. A fix round ran and changed code, so the branch needs a re-review before delivery. No deliver sync or deliver merge ran. Fixes (commit 785fa954): 1. Finding 1 (minor), fixed. In `e2e/src/drivers/apps.ts`, `isClosed` now … — 66b2d38e
- 2026-11-26 09:44 — 09 — deliver — delivered by hand: live run 2 on the owner's Mac (agent, unattended, owner's leave); runs 20261126-020723 and 20261126-021015 with no harness-caused FAIL; Issues 31-38 filed and merged on the way — 2b9d203b
- 2026-11-26 09:44 — 10 — start — launched by /relay-lite:run — 60039258
- 2026-11-26 09:46 — ledger updated (added 39, 40)
- 2026-11-26 09:46 — 39 — start — launched by /relay-lite:run — cec9f1ba
- 2026-11-26 09:54 — 10 — deliver — I stopped before building: some of the Issue's checks claim seat changes that koko does not make as built, and the spec heading cited by zones01.c9 says the opposite. Outside build mode no drop, zone key, `koko zone` (without --seat) or free placement changes a seat. Evidence: docs/spec/build-mode-… — 3db21962
- 2026-11-26 09:54 — 11 — start — launched by /relay-lite:run — 3db21962
- 2026-11-26 09:57 — 11 — deliver — I didn't build Issue 11 because it can't be built as written, for two reasons. 1) Several checks expect seat changes that koko as built does not make. The rule is in docs/spec/build-mode-and-templates.md, "Seats: which app goes in which zone": outside build mode, a drop, ⌃⌥⌘F1–F9, `koko zone` witho… — f5cd1c01
- 2026-11-26 09:57 — ledger updated (blocked by of 11, 12)
- 2026-11-26 09:57 — 10 — start — launched by /relay-lite:run — 57fd6fde
- 2026-11-26 10:06 — 39 — deliver — Review round 1: APPROVED (.scratch/real-e2e/work/39/review.md, by claude), with 2 minor findings and 2 nits. I fixed both minors and one nit in commit 20a80aa9. Because those fixes touch code, they need a re-review before delivery, so nothing was synced or merged yet (no deliver sync and no deliver… — 46deafa4
- 2026-11-26 10:54 — 10 — deliver — Review rounds: round 1 APPROVED (.scratch/real-e2e/work/10/review.md, by claude), with 1 major and 6 minor findings. A fix round ran and fixed all seven. The fixes change code, so the branch needs a re-review before delivery. Nothing was synced or merged: no deliver sync or deliver merge ran. Fixes… — 3658f8dd
- 2026-11-26 10:54 — 11 — start — launched by /relay-lite:run — 3658f8dd
- 2026-11-26 10:59 — 11 — deliver — The Issue can't be built as written. Two of its checkpoint groups contradict koko's current spec, and the seat decision in its Comments covers neither. (1) displays-01 steps 11, 14, 19 and 20 post ⌃⌥⌘→/← and expect a swap: c11 wants the MacBook on Dev, the AW on Ai and nothing parked; c15, c20 and … — 3658f8dd
- 2026-11-26 11:02 — 11 — start — launched by /relay-lite:run — 83646f24
- 2026-11-26 11:42 — 11 — deliver — Review rounds: round 1 CHANGES_REQUESTED (review.md). The fix round fixed day03.c9, the Chrome-C frame in displays01 step 18, the Herdr announce in c13 and the private DEV_SPLITS. Round 2 APPROVED (review-2.md) with one minor finding still open. Fixes in deliver: none to code. Finding 1 of review-2… — 5eb1896d
- 2026-11-26 11:42 — 12 — start — launched by /relay-lite:run — 5eb1896d
- 2026-11-26 12:04 — 30 — deliver — delivered by hand: owner decisions recorded 2026-11-26 (merge probe facts, Issue 39 46deafa4; lost keys still stop the run; P07 drags, Issue 40) — 46deafa4
- 2026-11-26 12:24 — 12 — deliver — Review round 1: APPROVED (.scratch/real-e2e/work/12/review.md, by claude), with 1 major and 2 minor findings. I fixed all three in commit 5647c8ce. 1. major, fixed: day04.c14 now judges Todoist against Z(MB, PRIORITY[2]) when step 10's drag was not exercised. When the drag ran, it still judges agai… — b1514a7a
- 2026-11-26 12:24 — 13 — start — launched by /relay-lite:run — b1514a7a
- 2026-11-26 13:16 — 13 — deliver — Fixed one minor finding from review round 2: Issue 13's Comments now record how presets01.c8 was rewritten. Old: "kh focus is the same as before the press". New: Chrome-B is never the focused window after the Gather or Done, and a focus change from the panel is recorded as a fact. The fix is record… — 34fa8d30
- 2026-11-26 19:47 — ledger updated (added 41, 42, 43)
- 2026-11-26 21:37 — 42 — start — Owner authorized fixing the two live-run blockers. Separate discovery/build/independent review/local delivery; one TS owner, regression-first, no push. Determine valid display preparation without silently changing owner layout. Live rerun only after AFK readiness. — 877069ec
- 2026-11-26 21:37 — 43 — start — Companion seed-oracle correction in42worktree, same implementation owner and separate criteria/records. Recognize only validated current mirror metadata; preserve strict seeded-value checks and original failed report. No push. — 877069ec
- 2026-11-26 21:49 — 42 — deliver — Local squash with43, independent review approved. Production preflight red then green: unsupported AW-main refuses before backup/reset/input; roles require independent built-in identity and distinct matching displays. Swift1771; Bun580 pass,1native skip; TS/build/lint/native typecheck passed. No push/live change. — e084c3ea
- 2026-11-26 21:49 — 43 — deliver — Code delivered locally with42 and independently approved. Canonical UUID receipt accepted; malformed values, seeded drift and unknown keys still fail. Archived settings replay green. Swift1771; Bun580 pass,1skip; TS/build/lint passed. In-review is owner live build01.c11 pending, not PR. No push. — e084c3ea
- 2026-11-26 22:04 — ledger updated (added 44)
- 2026-11-26 22:04 — 44 — start — Owner explicitly chose broader AW-main scenarios, preserving physical layout. Separate discovery/build/independent review/local delivery with one implementation owner. Main-first numbering, physical screens and Dock behavior must be checked in both layouts. No push; live validation separate. — c8bfb153
- 2026-11-26 22:27 — 44 — deliver — Local squash, independent review approved. Physical roles/main-first refs, all11scenario starts, action/checkpoint/Dock/lateral-drag controls support AW-main without layout changes. Swift1771; Bun596 pass,1native skip; TS/build/lint passed. In-review means owner live run pending, not PR. No push. — 25a0f26d
- 2026-11-26 22:47 — ledger updated (added 45)
- 2026-11-26 22:48 — 43 — deliver — Live validation: owner-authorized run 20261126-223342-f30f979, unchanged AW-main, build01.c11 PASS. Recovery complete, empty leftovers, no pending. Overall run FAIL at later VS Code focus/acquisition; only this scoped receipt criterion closes. Original failed report retained. No push. — 25a0f26d
- 2026-11-27 07:41 — 45 — start — Owner requested continuation after AW-main live run. Diagnose native focus receipt and repeated-window acquisition with bounded owned-window reproduction, strict identity/cleanup, separate build/review/local delivery. No push; live diagnostic needs current AFK readiness. — cdf71ac6
- 2026-11-27 08:04 — 45 — deliver — Partial instrumentation only, not issue completion: reviewed numeric focus evidence and guarded diagnostic collector delivered locally. Native focus/acquisition behavior unchanged. Swift1771; Bun598 pass,1native skip; TS/build/lint/native typecheck pass. Owner authorized bounded live diagnosis; cause still open. No push. — fb3a2ec3
- 2026-11-27 08:39 — 45 — deliver — Confirmed same-folder reuse fix locally delivered and independently approved; exact same-run project/registry/PID/start/CG/title proof, no fresh-window semantic change. Swift1771; Bun604 pass,1skip; TS/build/lint/native checks pass. Original focus failure not reproduced; owner live validation pending, no PR/push. — 84f8e702
- 2026-11-28 19:54 — ledger updated (wontfix 14, 15, 16, 18, 20, 40, 41, 44, 45)
