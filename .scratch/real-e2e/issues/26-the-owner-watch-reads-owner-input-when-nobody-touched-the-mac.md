# 26: The owner watch reads owner input when nobody touched the Mac

**What to build:** Kind: drift (the desk, not the code). The owner watch (`e2e/src/safety/owner.ts`, `createOwnerWatch`) aborted two probe runs in a row with "you used the Mac at …" while the owner was away from the Mac and touched nothing. Until this changes, `bun run e2e:probe` cannot reach its end, and Issue 07's last two boxes cannot close.

Evidence, live run 1b (2026-11-25, `main` at 96901c8 installed with `scripts/install.sh`, `kh` rebuilt, arrangement A, Chrome quit, each run started only after `HIDIdleTime` read 70 s or more):
- `~/Library/Application Support/koko-spaces-e2e/runs/20261125-164154-96901c8/report.md`: ABORTED after 8.8 s, "you used the Mac at 16:41:56 during probe P01". P01 itself finished (flags-changed 3 of 3).
- `~/Library/Application Support/koko-spaces-e2e/runs/20261125-164312-96901c8/report.md`: ABORTED after 105 s, "you used the Mac at 16:44:46 during probe P10". P01 to P10 ran.
- The owner confirms they touched nothing during either run.
- koko itself posts no synthetic input (no `CGEventPost` or `CGWarpMouseCursorPosition` in `Sources/`).

Cause, checked on the Mac the same day: the HID events were real, from the owner's Magic Mouse, with nobody touching it. `pmset -g log` writes a `Summary UserIsActive` line every 15 minutes naming the device that last raised user activity. The window 16:38:19–16:53:19, which holds both runs, names `service:AppleMultitouchDevice product:… Magic Mouse eventType:17` (pointer). The windows before it name the `DRV keyboard` (the owner typing before leaving the Mac).

What was ruled out, on the Mac:
- `kh session` latency: across the two runs' `logs/harness.ndjson`, 189 `kh session` calls took 42–210 ms (median 55–64 ms), none near the watch's 0.5 s margin.
- The harness's own actions: an HID-idle test (wait for 6 s of idle, act, read `HIDIdleTime` again) showed no reset from `kh session`, `kh windows list --titles`, a `kh windows set-frame`, `open -g` of Calculator or its quit; `kh release-all` resets it, as designed. Six open/close cycles of a `KokoE2EWindow` gave no reset. Two isolated resets during the tests matched no action.
- A device firing on its own all the time: 120 s with no action gave no reset.

So the watch did its job: it saw HID input that was not the suite's. It cannot tell the owner's hand from a Magic Mouse sensor that drifts on the desk.

What to decide (owner):
- Run with the Magic Mouse switched off (or turned over), and say so in Part B's steps and in preflight's "leave the Mac" text. Cheapest; no code.
- Or teach the watch to ignore pointer jitter: compare the cursor position across polls, and treat an HID reset with a cursor move of a few points and no key or button as noise. Needs a design decision, because a real owner can nudge the mouse a few points too.

**Files:** .scratch/real-e2e/issues/07-live-run-1-the-probe-run-on-the-owners-mac.md, e2e/src/safety/preflight.ts, e2e/src/safety/owner.ts, e2e/src/safety/owner.test.ts

**Blocked by:** none

**Status:** needs-triage

## Comments
