# 01: A new scan trigger no longer cancels the scan in flight

**What to build:** While a window scan is in flight, a new trigger (a mouse-up, an app activation, an AX move, resize or focus) marks one more scan as pending instead of cancelling the running one. The pending scan starts once the current one is sent, carrying any pending activation. A revocation still cancels.

**Blocked by:** None (can start immediately).

Status: needs-triage
Source: bug audit 2026-12-02 (the engine, accessibility and concurrency areas found it separately; a second reading confirmed it)

## Problem and evidence

`Sources/KokoPlatform/Engine/Engine+Observing.swift:73` calls `scanning?.cancel()` on every `requestScan`, and `:80` drops the finished read of a cancelled scan. The triggers include every mouse-up, plain clicks included (`Sources/KokoPlatform/Pointer/PointerService.swift:92`, `:193`), and AX moved, resized and focus notifications and app activations (`Sources/KokoPlatform/Observing/LiveObservationTriggers.swift:103-117`). A scan waits up to its deadline for every app (`Sources/KokoPlatform/WindowSystem/WindowScan.swift:14`, 3 s). Only the 2 s timer waits for a scan in flight (`Engine+Observing.swift:154`).

So while one app hangs, clicking or switching windows about once a second cancels each scan before it lands: new windows of healthy apps join no workspace, and closed windows linger, until the owner stops for longer than the deadline.

The 2026-12-01 audit reproduced it (`.scratch/bug-audit-2026-12-01/work/evidence/audit_engine.md`: after clicks at 1/s the window is absent, after an idle pause it is present), and `docs/spec/windows-come-and-go.md:222` lists it as an open point. No Issue covered it.

## Acceptance criteria

- [ ] A trigger while a scan is in flight does not cancel it. However many triggers arrive, exactly one more scan starts after the current one is sent.
- [ ] A pending activation travels with the next scan, latest wins, as today.
- [ ] A revocation still cancels the scan in flight, and a cancelled scan still reads no window.
- [ ] With one app that never answers and a trigger every second, an observation still reaches the core once per scan deadline (Engine test with a fake hung app).
- [ ] A window drag no longer starts a scan per AX move: the moves during one scan collapse into the one pending scan.
- [ ] `docs/spec/windows-come-and-go.md` drops the open point and states the coalescing rule.

## Comments

- 2026-12-02: Found by a static audit at `de420a07`. This audit did not reproduce it; the reproduction cited above is the 2026-12-01 one. No `E2E:` line yet: triage picks the scenarios.
