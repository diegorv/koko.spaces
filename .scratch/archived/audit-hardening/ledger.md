# Ledger: audit-hardening

This file is the source of truth for the progress of the audit-hardening Issues. Read it before working on any of them. It is written only by `/relay-lite:run`, through `relay ledger`: never edit it by hand.

## Continue

```text
/relay-lite:run audit-hardening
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
| 01 | [Defaults uncertainty never authorizes destructive recovery](issues/01-fail-closed-on-uncertain-defaults-backup.md) | none | done | issue/01-fail-closed-on-uncertain-defaults-backup (9532be6) | 2026-11-26 |
| 02 | [Stop new experimental actions after an E2E abort](issues/02-stop-experimental-actions-after-abort.md) | none | done | issue/02-03-abort-admission (ef21b56e) | 2026-11-26 |
| 03 | [Fatal probe refusals stop the remaining experiments](issues/03-propagate-fatal-probe-refusals.md) | none | done | issue/02-03-abort-admission (ef21b56e) | 2026-11-26 |
| 04 | [Verify recovery inputs before installing owner state](issues/04-verify-recovery-inputs-before-installing.md) | none | done | issue/04-verify-recovery-inputs-before-installing (f7749a6d) | 2026-11-26 |
| 05 | [Decide when recovery is complete and how it resumes](issues/05-decide-recovery-completion-and-resume.md) | none | done | issue/05-decide-recovery-completion-and-resume (f90d2b69) | 2026-11-26 |
| 06 | [Recovery failures affect the overall run result](issues/06-report-recovery-failure-in-run-result.md) | 05 | done | issue/06-report-recovery-failure-in-run-result (ca82b1e) | 2026-11-26 |
| 07 | [Resume only unfinished owner-state recovery](issues/07-resume-only-unfinished-recovery.md) | 05 | done | issue/06-report-recovery-failure-in-run-result (ca82b1e) | 2026-11-26 |
| 08 | [Smoke never claims a restored owner terminal window](issues/08-smoke-refuses-unproven-window-ownership.md) | none | wontfix | | |
| 09 | [Decide how variant mirrors reconcile after an interrupted write](issues/09-decide-variant-mirror-reconciliation.md) | none | done | issue/09-decide-variant-mirror-reconciliation (bac0dc25) | 2026-11-26 |
| 10 | [Gather lays out the completed accordion stack](issues/10-gather-uses-final-accordion-stack.md) | none | wontfix | | 2026-11-26 |
| 11 | [Invalid seat zone numbers return an error instead of crashing](issues/11-reject-invalid-seat-zone-numbers.md) | none | done | issue/10-gather-uses-final-accordion-stack (b25a154c) | 2026-11-26 |
| 12 | [Preserve arrangements when a variant mirror write fails](issues/12-preserve-arrangements-after-mirror-write-failure.md) | 09 | wontfix | | 2026-11-26 |
| 13 | [New windows follow the latest rules after workspace numbers change](issues/13-latest-rules-survive-number-changes.md) | none | wontfix | | 2026-11-26 |
| 14 | [An accepted free placement supersedes older pending moves](issues/14-free-placement-supersedes-pending-moves.md) | none | wontfix | | 2026-11-26 |
| 15 | [Revoked Accessibility refuses unavailable window actions](issues/15-revoked-trust-refuses-window-actions.md) | none | wontfix | | |
| 16 | [Relaunch restores windows after an offline resolution change](issues/16-relaunch-restores-resolution-changes.md) | none | wontfix | | 2026-11-26 |
| 17 | [Subprocess timeout also bounds output drainage](issues/17-bound-subprocess-output-drain.md) | none | done | issue/17-bound-subprocess-output-drain (98579ea) | 2026-11-26 |
| 18 | [End build mode when replug replaces its workspace](issues/18-end-build-when-returning-workspace-replaces-target.md) | none | wontfix | | 2026-11-26 |
| 19 | [Decide which foreground intents supersede pending focus](issues/19-decide-foreground-focus-supersession.md) | none | done | issue/19-decide-foreground-focus-supersession (702f4420) | 2026-11-26 |
| 20 | [New foreground intent supersedes older pending focus](issues/20-new-foreground-intent-supersedes-pending-focus.md) | 19 | wontfix | | 2026-11-26 |

## Log

- 2026-11-25 20:45 — ledger created (20 Issues)
- 2026-11-26 12:35 — ledger updated (title of 01, 02, 03, 04, 05, 06, 07, 08, 09, 10, 11, 12, 13, 14, 17, 19, 20; link of 01, 02, 03, 04, 05, 06, 07, 08, 09, 10, 11, 12, 13, 14, 17, 19, 20; blocked by of 02, 06, 07, 08, 09, 12, 13, 20)
- 2026-11-26 13:24 — 01 — start — Local relay adaptation: discovery, build, independent review, checks and commit; no push or live operations. — 2e46be4d
- 2026-11-26 14:22 — 01 — deliver — Local squash, no push. Independent review approved; red regressions reproduced. Swift 1755 passed; Bun 486 passed, 1 native selftest skipped; typecheck/build/lint passed. Unverified absence fails closed; owner sign-off unchanged. Stop after 01 as requested; 02/03 unimplemented. — 9532be66
- 2026-11-26 14:25 — 02 — start — Coordinated local batch with 03; one implementation owner, sequential discovery/build/review/delivery. No push or live operations. — a87a92d7
- 2026-11-26 14:25 — 03 — start — Companion work in 02 coordinated batch with separate records. Row stays todo while relay overlap lock is held by 02; transition at local delivery. No independent worker. — a87a92d7
- 2026-11-26 14:54 — 02 — deliver — Local coordinated squash with 03; no push. 16 red admission regressions now green; P10 ownership review finding fixed and independently re-approved. Swift 1755; Bun 515 passed, 1 native selftest skipped; TypeScript/build/lint passed. Owner live sign-off separate. — ef21b56e
- 2026-11-26 14:55 — 03 — deliver — Local coordinated squash with 02; overlap lock released and companion row completed. Six P14 fatal regressions red then green before 02 fix; independent attempt counts and both reviews approved. Swift 1755; Bun 515 passed, 1 native selftest skipped; TypeScript/build/lint passed. No push/live run. — ef21b56e
- 2026-11-26 15:13 — 04 — start — Local relay adaptation: separate discovery, single implementation owner, independent review and full checks, local squash only. Preserve 01 fail-closed defaults and 02/03 admission; no push or live operations. — b45c6ea1
- 2026-11-26 15:37 — 04 — deliver — Local squash, no push. Verified backup/staged inputs and dependent recovery gate. Initial 16 reds, 2 consistency reds and 5 review regressions now green; both absence findings fixed and independently approved. Swift 1755; Bun 541 passed, 1 native selftest skipped; TypeScript/build/lint passed. Owner live sign-off separate. — f7749a6d
- 2026-11-26 16:30 — 09 — start — User authorized 09->12 and 10,11,13,14. Prepare concrete mirror/bootstrap decision for required owner approval; independent product fixes may proceed with one implementation owner. Local-only delivery, no push/live checks. — 9ef0ef58
- 2026-11-26 16:32 — 10 — start — Single implementation owner for coordinated product fixes 10,11,13,14 while 09 approval is pending; 12 waits for approved 09. Separate records and local-only delivery; desk issues retain owner E2E sign-off. — d4ae3f1e
- 2026-11-26 16:38 — 11 — start — Companion implementation under 10 worktree with the same owner. Separate issue records; row stays todo while overlap lock is held by 10. Local fake/in-memory verification, no socket or live operations. — 6ccd013c
- 2026-11-26 16:38 — 13 — start — Companion implementation under 10 worktree with the same owner; separate issue records and no parallel source editors. Row stays todo under overlap lock; owner E2E sign-off remains separate. — 6ccd013c
- 2026-11-26 16:40 — 14 — start — Companion implementation under 10 worktree, same implementation owner and separate records. Pending moves only; already-issued native operations are outside cancellation scope. Local fake-window checks; owner E2E pending. — c5fa5b9a
- 2026-11-26 16:42 — 09 — deliver — Owner approved concrete conflict/bootstrap rule. Independent review 81285275 approved all six criteria; doc-only local squash, no runtime changes or push. Preserves offline edits, archives ambiguous originals and bounds retry/shutdown. Unblocks 12. — bac0dc25
- 2026-11-26 16:42 — 12 — start — 09 approved and delivered. Companion implementation in 10 worktree by the sole Swift owner, separate records; row stays todo under overlap lock. Preserve offline edits, durable ordering and owner E2E sign-off. No push/live operations. — e43e7e51
- 2026-11-26 17:23 — 10 — deliver — Local squash delivered; in-review here means owner AFK validation pending, not an open PR. Issue ready-for-human: presets-01. Gather final stack and source-memory reds fixed; independent review approved. Swift 1775; Bun 541 pass, 1 native skip; build/lint/TS passed. No push/live run. — b25a154c
- 2026-11-26 17:23 — 11 — deliver — Local coordinated squash. Invalid seat bounds refuse through decoding and real/dry-run Engine with no state writes or effects; isolated old-arithmetic sensitivity failed and corrected controls passed. Independent review approved. Swift 1775; Bun 541 pass, 1 native skip; build/lint/TS passed. No push/live run. — b25a154c
- 2026-11-26 17:23 — 12 — deliver — Local delivery; in-review denotes owner AFK pending, no PR. Ready-for-human: presets-01,koko-01. Approved 09 policy implemented; review and first full-suite receipt failures fixed and re-reviewed. Final Swift 1775; Bun 541 pass, 1 native skip; build/lint/TS passed. Red/green real-file evidence retained. No push/live run. — b25a154c
- 2026-11-26 17:23 — 13 — deliver — Local delivery; in-review denotes owner AFK pending, no PR. Ready-for-human: presets-03. Reorder/renumber/delete stale-rule and newcomer-routing reds fixed; independent review approved. Swift 1775; Bun 541 pass, 1 native skip; build/lint/TS passed. No push/live run. — b25a154c
- 2026-11-26 17:24 — 14 — deliver — Local delivery; in-review denotes owner AFK pending, no PR. Ready-for-human: zones-01,zones-02,displays-01. Pending free-move/resize/crossing reds fixed, in-flight and rejection controls retained; independent review approved. Swift 1775; Bun 541 pass, 1 native skip; build/lint/TS passed. No push/live run. — b25a154c
- 2026-11-26 18:18 — 05 — start — Owner requested survey and English handoff for 06/07. All three recovery-policy choices approved: essential owner environment, failure/exit precedence, and explicit per-stage manual repair or acceptance. Documentation only this session; no 06/07 implementation, push or live operations. — 8774451b
- 2026-11-26 18:25 — 05 — deliver — Owner approved all three survey choices; independent review 04e6b55 approved seven criteria. Doc-only local squash defines essential recovery, verdict/exit precedence, durable completion and stage-bound manual repair or acceptance. 06/07 remain unimplemented and are unblocked. No push/live run or new runtime test claim. — f90d2b69
- 2026-11-26 18:32 — 06 — start — Coordinated local batch with 07: separate discovery/build/independent review/delivery roles, one implementation owner. Local squash only, no push or live operations. — 6fd1ca1e
- 2026-11-26 18:32 — 07 — start — Companion work under 06 overlap lock with separate records and acceptance criteria. Row stays todo until delivery; no competing source owner. Approved Issue 05 contract governs. — 6fd1ca1e
- 2026-11-26 19:03 — 06 — deliver — Local coordinated squash with 07; no push. Seven runner reds and partial-release review regression fixed; independent re-review approved. Structured scenario/recovery verdicts and original signals preserved. Swift 1761; Bun 567 pass, 1 native skip; TypeScript/build/lint passed. — ca82b1e4
- 2026-11-26 19:03 — 07 — deliver — Companion delivered in local squash with 06; transitioned through in-progress after overlap lock release. Same-home retry reds and three review findings fixed and independently approved. Completion, manual resolution and retirement-only replay preserve edits. Swift 1761; Bun 567 pass, 1 skip; TS/build/lint pass. No push/live run. — ca82b1e4
- 2026-11-26 19:08 — 17 — start — Owner requested 17,16,18,19,20. Local relay discovery/build/independent review/delivery with regression-first checks. Start with bounded subprocess drainage; no push/live/native input or owner-app actions. Other worktrees preserved. — e78b76db
- 2026-11-26 19:11 — 16 — start — Single Swift owner for 16/18, separate from 17 TypeScript owner; disjoint worktrees. Regression-first Engine/core tests, independent review and local delivery. Owner E2E/manual sign-off retained; no push/live run. — 4bb6e273
- 2026-11-26 19:11 — 18 — start — Companion under 16 overlap lock for shared displays documentation; separate discovery/build/review records. No competing Swift editor. Row remains todo until delivery transition; owner hardware check retained. — 4bb6e273
- 2026-11-26 19:11 — 19 — start — Bounded foreground-evidence contract based on accepted behavior; preserve ambiguous notifications. No new product-policy approval required unless discovery exposes a real choice. Separate documentation worktree and independent review before unblocking 20. No push/live operations. — 41b3eaa8
- 2026-11-26 19:15 — 19 — deliver — Independent review approved all six criteria. Bounded original-notification ordering, confirmed foreground targets and native-feedback ambiguity; eight deterministic sequences unblock 20. No new owner policy decision; platform assumption check retained. Docs-only diff/review lint passed. Local squash, no push. — 702f4420
- 2026-11-26 19:17 — 20 — start — 19 contract independently approved and delivered. Same Swift owner continues 20 after committed 16/18 in their worktree; separate build/review criteria. Preserve foreground evidence age, ambiguous notifications, moves and issued native calls. Owner day-02/day-03 validation remains separate. Local-only, no push/live run. — 5eceb85c
- 2026-11-26 19:21 — 17 — deliver — Local squash, no push. Real inherited-pipe and byte-cap reds fixed; partial readiness review finding fixed at Proc boundary and independently approved. Full 1000ms release grace preserved, bounded/canceled readers, 4MiB per pipe. Swift1761; Bun577 pass,1 native skip; TS/build/lint pass. No live operations. — 98579ea6
- 2026-11-26 19:35 — 16 — deliver — Local squash with18/20, no PR/push. Free/zoned relaunch reds and adjacent-display duplicate review finding fixed; independently approved. Swift1771; Bun577 pass,1native skip; TS/build/lint pass. In-review means owner koko-01/offline-resolution validation pending. — 1e4197c1
- 2026-11-26 19:35 — 18 — deliver — Companion local squash with16/20 after overlap release. Takeback/build/prompt/mouse-held reds fixed and independently approved. Swift1771; Bun577 pass,1native skip; TS/build/lint pass. In-review means owner unplug/replug hardware validation, no PR. No push/live implementation check. — 1e4197c1
- 2026-11-26 19:35 — 20 — deliver — Local squash with16/18 applies approved19 contract. Pre-persistence queued-focus red fixed; stale/AX/feedback/native-current/move controls independently approved. Swift1771; Bun577 pass,1native skip; TS/build/lint pass. Owner day-02/day-03/Command-Tab validation pending; no PR/push. — 1e4197c1
- 2026-11-28 19:45 — ledger updated (wontfix 08, 10, 12, 13, 14, 15, 16, 18, 20)
