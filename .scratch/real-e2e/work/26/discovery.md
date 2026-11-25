# 26 discovery: the owner watch aborts only on two consecutive polls of owner input

Changes Issue 02's owner watch (`work/02/`); only what differs is listed.

## Files that change

- `e2e/src/safety/owner.ts:58-68` `seen()`: keeps the input time the previous poll read and a pending first poll; aborts only when the poll before was owner input too and this one reads newer input. `:43-48` `createOwnerWatch` gains an optional `log`, called for every poll that reads owner input.
- `e2e/src/safety/owner.test.ts`: the three new tests, the log-line test; the existing single-poll aborts (`:35-54`, `:56-72`, `:74-87`, `:89-104`, `:111-126`) get a second poll.
- `e2e/src/run.ts:151-154,228` `log` stamps every record with `at` (ISO time with ms of its start: `clock.now() - ms`) before it waits in `pending` or goes to the file; `:180` passes `log` to the owner watch. The log takes any record with an `ms`.
- `e2e/src/run.test.ts`: every `harness.ndjson` line has `at`; a run whose watch reads owner input once writes the owner line and passes.

## Plan

1. owner.test.ts first: the three tests of the Issue (red), then the reason and log-line test (red). Existing tests get a second, newer owner-input poll.
2. owner.ts: per poll, fresh = owner input (`isOwnerInput`, unchanged) and newer than the previous read's input. A fresh poll after a fresh poll aborts, naming the first one's input time; any other poll (suite's, idle, or the same input read again) clears the pending first poll. The previous read's input bound is kept on every read, so a stray event read again on the next polls is never "newer".
3. run.ts `at` + owner log wiring; run.test.ts.

## Prior art

- `owner.test.ts` `setup()` (FakeClock, `idle(reads)` probe); `run.test.ts` harness-00 run reading `logs/harness.ndjson`.

## Defaults taken

- "Newer than the first did" needs no margin: the watch reads the clock before and after `kh session`, so a read's input lies in `[before - idle, after - idle]` (whole ms). Input is newer when this read's earliest bound is later than the previous read's latest one. The same event read twice never passes; a 0.5 s margin would eat most of the poll gap (500 ms + the read) and miss a hand on the mouse.
- A poll that reads the same owner input as the poll before (a stray event re-read) is a quiet poll: it resets the count.
- `assertMayPost` goes through the same `seen()`, so its reads count as polls (it is called only by a test today).
- The log line: `{ watch: "owner input", hidIdleS, now, suiteEnd, inFlight, ms }`, `now`/`suiteEnd` epoch ms, `ms` the session read's duration (so `at` is the read's start, as for proc lines). It is written for every poll that reads owner input against the suite's last input, fresh or not.
- The reason: `you used the Mac at HH:MM:SS[ during X] (hidIdleS …, now HH:MM:SS.mmm, suiteEnd HH:MM:SS.mmm, inFlight 0, read N ms; then …)`: both polls' numbers, local times.
- `at` is `Date.toISOString()` (UTC, `…Z`).

## Risks

- A hand on the Mac aborts a little later (two polls, ~1-1.5 s); a single click may not abort (accepted by the owner).
- The live `kh session` reads must sample HID idle inside the call's own span (true for a spawned `kh`); the watch has no margin beyond that.
