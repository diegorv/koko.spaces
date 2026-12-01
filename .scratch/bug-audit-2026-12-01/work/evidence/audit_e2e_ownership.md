# E2E ownership and process-lifecycle audit

Revision `8a893529923ce3ef7d343f73a1893a4cae272249`. The review covered run admission, the session lock and abort handling, `createOwnerWatch`, the production runner, process and window registration, app closure, native session evidence and the desk checks.

## High for E2E sign-off — the suite can certify a protected process that disappeared

A failed process inventory during preflight silently excludes a running protected app from every subsequent check. Even when the independent app list identifies Herdr by bundle and PID, the run proceeds. If Herdr then exits, the report still awards `desk.protected-apps-running` a PASS and can exit 0. A process failure outside the suite suffices. This finding establishes a false certification, not evidence that the harness killed the app.

At `e2e/src/drivers/registry.ts:91`, `start()` accepts `ps -A` stdout without checking exit, timeout or signal. At lines 98–102 it intersects the parsed snapshot with `kh app list`, dropping apps with no parseable start time. `e2e/src/run.ts:230` uses that result during preflight. `run.ts:258` uses the same result as the sole list of protected apps for the entire run. `e2e/src/oracles/desk.ts:68` loops over that list and line 73 prints “none listed running” when the list is empty. The normal process wrapper returns nonzero exits as data at `e2e/src/core/proc.ts:248`. A separately thrown pipe/truncation error already causes preflight refusal, so the nonzero-exit case was tested specifically.

`bun tmp/audit-2026-12-01/e2e-owner-inventory.ts` invokes production `main` with FakeMac, a temporary home, simulated process output and the real registry, guarding, session, runner and report writer. Both controls start with a fake Herdr process that `kh app list` sees. A scenario removes that process from the fake process table. The only condition changed is whether the initial `ps` inventory succeeded. Actual output:

```
{"inventoryFailed":false,"code":1,"status":"FAIL","actual":"Herdr (dev.herdr.app) pid 701 is not running with its start time Tue Nov 24 10:00:00 2026"}
{"inventoryFailed":true,"code":0,"status":"PASS","actual":"none listed running"}
```

Acceptance: failed, timed-out, or signalled process inventory refuses admission before taking the desk. A successful inventory that omits a protected PID independently seen by the native app list must obtain a verified identity or refuse. A complete consistent snapshot with no protected app may still run. A protected process known at preflight that exits later must continue to fail the desk check and run. This concerns a distinct API, observation and failure from the window inventory and the standalone restore lock.

Existing Nov 30 #10 wired desk rows but trusted whatever preflight supplied. Nov 30 #12 covers ambiguous identification of the *harness PID* in standalone recovery, not admission of a new run or monitoring owner apps.

## Independent checks and lower-priority observations

- Native `e2e/native/kh/Windows.swift:42` turns a nil CoreGraphics inventory into an empty list. `apps.ts:218–239` relies on a prior inventory to establish that a matching CG ID is new. The wrong-owner Chrome finding independently holds when an old owner window's title matches the suite marker and it remains the only stable matching candidate. `closeWindow` checks PID/start time and registration, both shared by the falsely registered window. A healthy inventory, or two matching windows, prevents this specific sequence. This is the other agent's detective finding and should be filed only once.
- A failed `ps` ancestor read also feeds empty descendants to app quit policies at `apps.ts:395–400`. Current live catalogue calls `ensureNotRunning` for Todoist and Claude, whose policies do not consume descendants. No separate High proposed for hypothetical new scenario callers.
- Native `kh` refuses event posts off console, but `run.ts:155` discards its `onConsole` field at preflight. The effect before an event is a premature start, and exact scope depends on whether the rest of preflight passes in that session. No severe ticket on that basis.
- The prior hold-PID uncertainty issue is still present in `safety/lock.ts`, already tracked in Nov 30 #12. Repeated reads in `owner.ts` intentionally tolerate a single stray event and a transient probe failure as required by prior Issue 26.
