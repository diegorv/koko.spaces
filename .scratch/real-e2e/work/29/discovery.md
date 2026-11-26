# 29 discovery: P07 misses GitHub Desktop and Chrome, P01 misses a hotkey in both modes

Repeats work/28's P07 pattern (fake desk `run1dDesk` in probe-bodies.test.ts). Only what differs is listed.

## What run 1e can and cannot say
- Its harness log holds argv only; koko's events-log lines are not kept, and P07 dropped kh grab's `tried` list
  and, on a refused drag, the grab facts. So no cause can be read back for GitHub Desktop, KokoBrain, WhatsApp
  (null point, chosen as on a display) or for P01's two misses. The fix records what the next live run needs.
- VS Code against Issue 22's rule (DragPlan.swift `windowFollows`): at step 3 the cursor is at −17.2,+11.5 and the
  last step is −6.1,+4.1, so the slack is 8.1 × 6.1 pt. y followed (+11 vs +11.5); x trailed by 10.2 pt (0, 0, −7).
  kh's refusal is right under the rule; the window does move, late on x.
- Chrome's window stayed at 0,87 for steps 1–2 and was at −7,+1 at step 3: it starts to move, too late for step 3.

## Files that change
- `p07-grab-points-per-app.ts:39-55` `grabOne`:
  - no point: add `frame`, `tried` (one line per candidate: point, role, top window, kh's verdict) and `koko`
    (the window's workspace number and whether its display shows it, or "not tracked").
  - suite drag refused `window_not_following`: keep the grab facts, add `followed: false`, `lag` (per timeline
    entry: window delta vs cursor delta) and `moved` (the window, a new window of the pid = a torn-off tab, or
    nothing); put the frame back, close a torn-off window; then one more drag with `followAfter: 10` (the drag's
    last step) recorded as `late`: whether the window caught up by the end of the drag.
- `p01-carbon-hotkeys-from-flags-only-events.ts:28-35`: per press, after a miss at 2 s wait 1 s more; record
  `came` ("in time", "logged at N ms, read after 2 s", "late, logged at N ms", "never within 3 s") and the
  events-log lines from 1 s before the press to the end of its wait, as `presses`. The 3-of-3 rule is unchanged.
- `kh.ts:207-226` `arm`: the canary posts its re-assert once more before `hotkeys_not_armed`. Scenario presses
  (`press` with `expectLine`) are unchanged: a lost one still stops the run (D1 §4).
- Tests: `probe-bodies.test.ts` (P07 with run 1e's facts, P01 with a fake events log), `kh.test.ts` (canary).

## Plan (test first)
1. kh.test.ts: canary retry (first line missing, second seen → armed; both missing → refused after 2 posts) → kh.ts.
2. P01 test: run 1e's [74,101,null] / [null,52,49] as a fake log, one line read late, one never → P01.
3. P07 tests: null grab with `tried` + koko workspace; Chrome refused then followed at the last step → P07.
4. Targeted checks: typecheck, kh.test.ts, probe-bodies.test.ts, wire.test.ts (asserts mod-events).

## Defaults taken
- The P01 choice in the Issue's Comments (canary retry vs report the miss rate) is the owner's; only the canary's
  part is built. No Comments line is written by this step.
- "3 s around it": 1 s before the press to 2 s after (3 s after on a miss).
- "Pick a point that moves the window": P07 keeps kh grab's point and checks the follow at the drag's end; a new
  point (Swift, `Grab.swift` candidates) waits for the facts this run records, since kh is not in the Files list.
- P07 still never focuses or moves an owner window to grab it (touches `owner-read`).

## Risks
- Nothing here is verified live: `E2E_LIVE=1 bun run e2e:probe` is the owner's (run-probe.ts).
- The extra drag adds one drag per refused suite window; the P01 wait adds 1 s per miss.
