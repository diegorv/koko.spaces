# 26: The owner watch reads owner input when nobody touched the Mac

**What to build:** Kind: harness bug. The owner watch (`e2e/src/safety/owner.ts`, `createOwnerWatch`) aborts a run on a single HID event that is not the suite's. During a live run the Mac produces about one such stray event a minute, while nobody touches it. So every `bun run e2e:probe` of 2026-11-25 was aborted, each in a different probe, and Issue 07's last two boxes cannot close.

Evidence, 2026-11-25 (`main` installed with `scripts/install.sh`, `kh` rebuilt, arrangement A, Chrome quit, each run started after `HIDIdleTime` read 70 s or more, the owner away from the Mac and touching nothing):

| Run (`~/Library/Application Support/koko-spaces-e2e/runs/<id>/report.md`) | Aborted | Reason |
|---|---|---|
| `20261125-164154-96901c8` | after 8.8 s | "you used the Mac at 16:41:56 during probe P01" |
| `20261125-164312-96901c8` | after 105 s | "… at 16:44:46 during probe P10" |
| `20261125-165621-c2170f3` (Magic Mouse switched off) | after 8.9 s | "… at 16:56:23 during probe P01" |
| `20261125-165833-c2170f3` (Magic Mouse off, sidecar) | after 70.2 s | "… at 16:59:31 during probe P07" |

- In the last run a sidecar sampled `HIDIdleTime` and the harness's child processes every 100 ms. It saw 8 HID events. Seven match the suite's own input, which the watch rightly ignores: P01's posts, the hotkey canary, P05's ⌃⌥⌘F5, P07's drags, and the teardown's `kh release-all`. One, at 16:59:31.812, matches none. P07's last drag had ended about 1 s before, and only AX reads (`kh windows list`, `kh windows grab`) were running. That one event aborted the run.
- Ruled out on the Mac:
  - `kh session` latency: 189 calls in the runs' `logs/harness.ndjson`, 42–210 ms, none near the watch's 0.5 s margin.
  - Single actions after 6 s of idle gave no reset: `kh session`, `kh windows list --titles`, `kh windows set-frame`, `kh windows grab` (six tries, on the windows P07 grabbed), `open -g` and quit of Calculator, `caffeinate -d -i`, koko's quit and launch, and six open/close cycles of a `KokoE2EWindow`.
  - A device firing on its own: 120 s with no action gave no reset, and switching the Magic Mouse off did not stop the aborts.
  - koko posts no synthetic input: there is no `CGEventPost`, `CGWarpMouseCursorPosition` or `IOPMAssertionDeclareUserActivity` in `Sources/`.
- The source of the stray event is not found.

Owner decision (2026-11-25): the watch aborts only when it sees owner input on **two consecutive polls**, not on one. A hand on the Mac makes a stream of events, and a stray one does not. The accepted cost: a single quick touch (one click) may not abort the run.

Change (test first, fake clock and fake session in `owner.test.ts`):
1. **Two consecutive polls.** `seen()` (or the poll loop around it) aborts only when two polls in a row each find HID input newer than the suite's last input, and the second finds input newer than the first did. A poll in between that reads as the suite's or as idle resets the count. The reason names the first poll's time, as now.
   - Tests:
     - "a single HID event outside the suite's input does not abort";
     - "owner input on two consecutive polls aborts, naming the first one's time";
     - "two stray events separated by a quiet poll do not abort".
   - Issue 02's existing owner-watch tests stay green, changed only where they assumed a single poll aborts (say which in the PR).
2. **The watch's numbers in the log.** Each poll that reads owner input writes one line to `logs/harness.ndjson`: `hidIdleS`, `now`, `suiteEnd`, `inFlight` and the session read's duration. The report's abort reason carries the same numbers. Test: the line and the reason fields are written for a poll that reads owner input.
3. **A time on every log line.** Each `harness.ndjson` line gets a wall-clock `at` (ISO time with milliseconds) for its start, so a stray event can be placed against the calls around it. Test in `run.test.ts`, or where the log is written.

Out of scope: `kh`'s own in-call check (`assertMayPost`, `e2e/native/kh/Session.swift`), which refuses `owner_input` between the posts of one call. Leave it as it is. If it turns out to refuse on stray events, that is its own Issue.

Then run `E2E_LIVE=1 bun run e2e:probe` again on the owner's Mac (Issue 07, Part B).

**Files:** e2e/src/safety/owner.ts, e2e/src/safety/owner.test.ts, e2e/src/run.ts, e2e/src/run.test.ts

**Blocked by:** none

**Status:** ready-for-agent

## Comments

- 2026-11-25, branch `issue/26-the-owner-watch-reads-owner-input-when-nobody-touched-the-mac`: docs(real-e2e): Issue 26 discovery; fix(e2e): owner watch aborts only on owner input over two consecutive polls; feat(e2e): harness.ndjson lines carry their start time and the owner watch's polls; docs(real-e2e): Issue 26 review; fix(e2e): a failed session read breaks the owner watch's run of polls, proc logs before draining pipes; test(e2e): the proc drain test waits on microtasks, not a timer; docs(real-e2e): Issue 26 re-review. Deliver: Review round 1: APPROVED (.scratch/real-e2e/work/26/review.md, by claude), with 2 minor findings and 2 nits. This fix round changed code, so it needs a re-review before delivery. No deliver sync or deliver merge was run. Fixes (commits e9a7bdb6 and e3d85abb): - Finding 1 (minor), fixed. In e2e/src/safety/owner.ts, `seen()` now clears `first` when `session.read()` throws, then rethrows. Owner input, a failed read, then newer input no longer counts as two polls in a row. New test in owner.test.ts: "a failed session read between two owner-input polls breaks the run of polls". - Finding 2 (minor), fixed. In e2e/src/core/proc.ts, `run` now logs its record as soon as the child exits, before it waits for stdout and stderr. So `at = now - ms` in run.ts is the call's real start. New test in proc.test.ts: "run logs its record when the child exits, before the pipes finish draining". It waits on microtasks rather than a timer, because static/no-sleep forbids timers. - Finding 3 (nit, docs), fixed. In .scratch/real-e2e/spec.md, the abort rule and the Owner input line now state the two-consecutive-polls rule and its accepted cost: one quick click may not stop the run. - not fixed (nit): `.scratch/real-e2e/issues/26-the-owner-watch-reads-owner-input-when-nobody-touched-the-mac.md`. The Issue has no `- [ ]` acceptance checklist (its criteria are the numbered "Change" items), so this review marks no checklist lines and deliver's `review-ticks` will tick nothing. The live probe re-run line belongs under `## Manual checks`. Fix: none needed for this branch; future Issues should carry the checklist. These nits are not tracked further. after-review listed 4 changed files, all `code`, so the branch goes back for re-review. The worktree is kept. Not checked: the live `E2E_LIVE=1 bun run e2e:probe` re-run on the owner's Mac, which only the owner can do. Tests: The first full suite run (/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/real-e2e/26-deliver.log, at e9a7bdb6) failed with exit=1. Swift's 443 and 1312 tests passed. In bun, 313 passed, 1 was skipped and 1 failed: static/no-sleep.test.ts, because the new proc test used setTimeout. I fixed it and re-ran the failing files: src/core/proc.test.ts and src/static gave 16 pass, 0 fail, and typecheck and lint gave exit 0. The second full suite run (/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/real-e2e/26-deliver-2.log, at e3d85abb) passed with exit=0: Swift 443 tests in 44 suites and 1312 tests in 85 suites, bun 314 pass, 1 skip (the kh binary is not built), 0 fail, typecheck clean. Before that, the targeted checks passed: bun test of src/safety, src/core, src/run.test.ts, src/probe, src/report and src/drivers gave 247 pass, 1 skip, 0 fail, and `swift build --build-tests`, scripts/lint.sh and `bun run typecheck` gave exit 0. Both new tests failed before their fixes (owner: 3 reads instead of 4; proc: 10030 instead of 10000).. Reviews: round 1: APPROVED (.scratch/real-e2e/work/26/review.md, by claude); round 2: APPROVED (.scratch/real-e2e/work/26/review-2.md, by claude). not fixed (nit): nit, .scratch/real-e2e/issues/26-the-owner-watch-reads-owner-input-when-nobody-touched-the-mac.md: the Issue has no '- [ ]' checklist, so relay review-lint exits 1 ('relay: no acceptance criteria in ...'). Nothing to fix on this branch; future Issues should carry a checklist.. These nits are not tracked further.
