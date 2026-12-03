# 02: A quit waits, for at most 1 s, until the day-file writer has written what it holds

**Status:** ready-for-agent
**Blocked by:** 01, 22

**What to build:** Quit waits, for at most 1 s, until the day-file writer has written the records it holds, before koko answers AppKit. This holds on the normal path and on the 3 s timeout path.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 02). Cut at triage on 2026-12-02 to its bounded quit flush, after the MVP review ([validate-01-02-21](../work/mvp-ranking/validate-01-02-21.md); [ranking](../work/mvp-ranking/ranking.md), section 8).

## Problem and evidence

| ID | Where | Silent today | Proposed line | Reaches the file | Volume |
|---|---|---|---|---|---|
| P1-01 | `Sources/KokoPlatform/EventLogFile/EventLogFile.swift:63-66`; `Sources/KokoSpaces/KokoSpacesApp.swift:33`; `Sources/KokoSpaces/AppDelegate.swift:18-24`; `Sources/KokoPlatform/Engine/Engine+Termination.swift:16-26, 37-43` | `finish()` has no caller outside tests, and the file is a local in `KokoSpacesApp.init`, so nothing awaits the writer at quit. Records still queued when the process ends are lost | `quit flushed <k> records in <ms> ms` | no: it follows the flush, so only the unified log can hold it | 1 per run |

How the quit path runs today:
- `AppDelegate.applicationShouldTerminate` calls `Engine.terminate(reply:)`. The reply happens in `replyToTermination` (`Engine+Termination.swift:37-43`) from two places: after `quit()` finishes (:22-25), or at `Engine.terminationTimeout` of 3 s when an app hangs (:18-21).
- Today the loss is about zero: 96 of 96 quits are in the file, because the Engine yields the `#n quit` line before the restores and the state write.
- **Issue 22 changes that.** It routes the quit's own lines into the file: the timeout line (`Engine+Termination.swift:19`) and the arrangement saved at quit (`:33`), and with them any effect failure of the quit's restores. They are written in the last milliseconds before the reply, so they are the lines most likely to be lost. Issue 22 names this as its known limit.
- A flush on both reply paths makes the worst case about 4 s (3 s timeout plus 1 s flush).

## Acceptance criteria

- [ ] **The wait:** quit awaits `EventLogFile.finish()` for at most 1 s before it replies to AppKit, on the normal path and on the 3 s timeout path. The file reaches the termination code through the composition root, in a form an Engine test can drive (for example a flush closure the Engine awaits before it calls `reply`).
- [ ] **One reply:** AppKit gets exactly one reply, from whichever ends first, the flush or its 1 s bound.
- [ ] **The lines after the flush:** `quit flushed <k> records in <ms> ms` goes to the unified log, as does `quit flush unfinished after 1 s; terminating` when the bound cuts the flush. Neither is written to the file, which is closed by then.
- [ ] **No flush wired:** an Engine built without the flush replies as it does today, so the existing quit tests pass unchanged.
- [ ] **Docs:**
  - `docs/spec/persistence-and-recovery.md:252`: "a line still queued when koko quits is lost" becomes the bounded wait, and what is still lost (a crash, a kill, a flush cut at 1 s);
  - `docs/spec/persistence-and-recovery.md:53` and `docs/spec/menu-bar-and-login.md:166`: the quit wait is up to 3 s for the restores, then up to 1 s for the day file.
- [ ] **Tests, written first and seen failing:**
  - a termination test with a temp-folder `EventLogFile`: the last line logged before the reply is in the file when the reply runs, and a flag set after `finish()` returns proves the wait, so the test cannot pass by a race;
  - a flush that never returns still lets the reply happen 1 s later;
  - with one app hung, the reply comes 1 s after the 3 s timeout, not before.

E2E: quick

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: Not included: the 31 retained files (the cutoff keeps today plus 30 earlier days), a P3 nit in the report. Nothing here depends on a display, and nothing was checked on several.
- 2026-12-02: Triaged to `ready-for-agent` on the owner's choice, to run after Issue 01.
  - **Cut,** as the reviewer proposed:
    - P1-02, the `log gap` line after a failed write: Issue 01's `seq` already shows the hole, and a useful `<code>` needs `errno` captured at the failed `open` (it is 512 today, `EventLogFile.swift:104`). No failed append was seen in 3 days of the unified log;
    - P1-03, the in-day cap: the busiest day is 330 KB against the 100 MB total. The reviewer proposes building it in Issue 06 as a parameter both tiers share.

    Their rows, and the criteria for them, are in this file at a21ede88. D3 is no longer needed here.
  - **Blocked by 01:** both change `EventLogFile`, and the count of records not yet written can sit beside 01's `seq` counter. **Blocked by 22:** it routes the termination lines and edits `KokoSpacesApp`.
  - **E2E: quick** because the quit path changes. The harness quits koko with an Apple Event (`e2e/src/safety/koko-life.ts`), which goes through `applicationShouldTerminate`. I did not check which quick scenarios quit koko.
  - **Discovery:** `work/02/discovery.md` was written before this cut. Its gap line, cap, writer seam and `maxDayBytes` are out of scope. Its plan for the Engine side (step 3, the `flushEventLog` parameter, the continuation-gate pattern of `VariantMirrorRecoveryTests.swift:301-326`) still applies.
  - Not checked: how AppKit's exit races the writer task, and whether the nightly updater quits through `applicationShouldTerminate`.
