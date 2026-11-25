# 26: The owner watch reads owner input when nobody touched the Mac

**What to build:** Kind: harness bug. The owner watch (`e2e/src/safety/owner.ts`, `createOwnerWatch`) aborted two probe runs in a row with "you used the Mac at …" while the owner was away from the Mac and touched nothing. Until this changes, `bun run e2e:probe` cannot reach its end, and Issue 07's last two boxes cannot close.

Evidence, live run 1b (2026-11-25, `main` at 96901c8 installed with `scripts/install.sh`, `kh` rebuilt, arrangement A, Chrome quit, each run started only after `HIDIdleTime` read 70 s or more):
- `~/Library/Application Support/koko-spaces-e2e/runs/20261125-164154-96901c8/report.md`: ABORTED after 8.8 s, "you used the Mac at 16:41:56 during probe P01". P01 itself finished (flags-changed 3 of 3).
- `~/Library/Application Support/koko-spaces-e2e/runs/20261125-164312-96901c8/report.md`: ABORTED after 105 s, "you used the Mac at 16:44:46 during probe P10". P01 to P10 ran.
- The owner confirms they touched nothing during either run. `pmset -g log` has no `UserIsActive` line between 16:38:19 and the end of the second run. In live run 1 on 2026-11-24, the real owner input that aborted the first probe run did show there (`service:AppleMultitouchDevice`).
- koko itself posts no synthetic input (no `CGEventPost` or `CGWarpMouseCursorPosition` in `Sources/`).

Likely cause (read from the code, not verified live): `seen()` reads `session.read()` (a `kh session` process, 47–84 ms in these runs' `logs/harness.ndjson`) and only then takes `now = clock.now()`. `isOwnerInput` compares `hidIdleS`, sampled inside `kh`, with `now - suiteEnd`, sampled after `kh` returned, against a 0.5 s margin. Any delay between the sample and `clock.now()` is read as owner input when the suite's last input was recent: a slow `kh session` spawn, or bun's event loop busy elsewhere. P10 launches, quits and reopens Electron apps (Claude, ChatGPT) and Todoist, which loads the Mac. P01 ran right after koko's fresh start and the hotkey arming.

Other paths to check in the same change: a call that posts HID events outside kh's `input()` wrapper (`inFlight`, `lastOwnInputEnd`, `e2e/src/drivers/kh.ts`), so its events look like the owner's. Known candidates: `kh release-all` runs through `read()`, and the `agent-desktop` clicks of P04, P06 and P08. Find whether any of them runs during the probes and posts through the HID tap.

Change (test first, fake clock and fake session in `owner.test.ts`):
1. Take the time that pairs with `hidIdleS` from before the read (the earliest bound), or have `kh session` return its own sample time, so the read's own latency is never counted as owner input. Test: a session read that takes 800 ms right after a suite input does not abort; owner input 2 s after the suite's last input, with the same slow read, still aborts.
2. Every call that posts through the HID tap counts as suite input (in flight while it runs, its end is the suite's last input). Test, if a path is found: that call followed by a session read that sees its events does not abort.
3. When the watch aborts, the report and `logs/harness.ndjson` carry the numbers it decided on: `hidIdleS`, `now`, `suiteEnd`, `inFlight`, and the session read's duration. Give each `harness.ndjson` line a wall-clock timestamp, so the next abort can be placed against the calls around it.

Keep the real failure the watch exists for: real owner input after the suite went quiet still aborts (Issue 02's tests stay green).

Then run `E2E_LIVE=1 bun run e2e:probe` again on the owner's Mac (Issue 07, Part B).

**Files:** e2e/src/safety/owner.ts, e2e/src/safety/owner.test.ts, e2e/src/drivers/kh.ts, e2e/src/drivers/kh.test.ts, e2e/src/core/proc.ts, e2e/src/run.ts, e2e/src/run.test.ts

**Blocked by:** none

**Status:** ready-for-agent

## Comments
