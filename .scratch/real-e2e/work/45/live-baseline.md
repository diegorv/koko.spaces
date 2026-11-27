# Bounded native diagnostic: 2026-11-27

The owner explicitly confirmed current AFK availability. The reviewed collector ran from main through the production liveRun, guard, preflight, backup, owner watch and recovery. The body used only day-01 steps 1–5 and the normal day-02 fixture rebuild, with a three-minute abort bound. No full catalogue run or arbitrary owner-window selection was used.

Command: `E2E_LIVE=1 bun .scratch/real-e2e/work/45/diagnose.ts --live`.
Harness revision: `7781ede1`, including diagnostic-only instrumentation `4c092337`. Run `20261127-080508-7781ede`; duration 70.118 seconds; exit 1; no abort. Diagnostic results: first five steps CHECK only for the known rename-prompt fallback, then fixture rebuild FAIL. This is not a full day-01/day-02 result.

Artifacts: `~/Library/Application Support/koko-spaces-e2e/runs/20261127-080508-7781ede/report.json`, sibling report.md, `logs/issue45-observations.ndjson`, `logs/issue45-focus.events.ndjson`, `logs/issue45-rebuild.events.ndjson`, and `logs/harness.ndjson`.

## Focus: successful control, original failure not reproduced

The new project window was CG 435689, PID 79328, process start `Fri Nov 27 08:05:29 2026`. Its same-run registry identity was verified immediately before focus. Native focus returned exit 0 in 68 ms. The receipt's front PID was 79328 and its AX focused-window ID was 435689. The separately timed follow-up CG sample also found 435689 as the front app's first on-screen window, with the same process start. System-wide AX focus was unreadable, but the front app's AX window was sufficient under the unchanged native success rule. The first fixture's VS Code focus and zone step passed.

This does not identify the cause of the older 2,096 ms focus failure. The native focus success predicate has not been weakened, and no timeout increase or speculative CG fallback is justified by this successful sample. Retain the improved failure receipt for the next occurrence. The diagnostic omitted the earlier full run's build-01 prelude; that is a remaining reproduction variable if the failure recurs.

## Acquisition: same-folder reuse confirmed

The process log shows two identical `code -n` argv arrays naming the same run-folder path. Before the second open, 435689 was already present. Afterward, the only visible window carrying the suite-folder token was still 435689 under PID 79328. No replacement or independent new candidate appeared during the polling interval. Thus the new-window API correctly counted zero new IDs; the fixture's requirement for a new window on every rebuild is the confirmed blocker.

A fixture may reuse only the exact prior successful same-run project binding after fresh registry, PID/start, bundle, CG and unique-role checks. Neither a matching title alone nor a running VS Code process establishes that binding. Explicit requests for a genuinely new window must retain their existing semantics and ambiguity refusals.

## Recovery

All applicable recovery stages completed, including the registered suite app cleanup, verified files/defaults, Koko readiness, owner-window re-homing and retirement. Every leftovers list is empty and no pending directory remains. The owner was told the PC was available again. No follow-up live operation was performed while implementing the justified rebuild fix.
