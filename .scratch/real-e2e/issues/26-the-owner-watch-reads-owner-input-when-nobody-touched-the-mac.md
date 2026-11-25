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
