# 12 discovery: refuse the E2E run when the process inventory cannot be read

At `b06c2ce9` (e2e/ unchanged since the audited `8a893529`), `registry.start()` treats a failed `ps -A` as an empty process table. Protected apps then drop out of `startSnapshot`, and `desk.protected-apps-running` passes with "none listed running" even after Herdr exits. Kill and quit safety are not affected (protected apps are refused by bundle; only processes started at or after the run's start second are the suite's). See [issue 12](../../issues/12-require-process-inventory.md).

## Reproduction

`bun tmp/audit-2026-12-01/e2e-owner-inventory.ts` (copy from the main checkout's git-ignored `tmp/audit-2026-12-01/`, run `bun install` in `e2e/` first). Output at `b06c2ce9`:

```
{"inventoryFailed":false,"code":1,"status":"FAIL","actual":"Herdr (dev.herdr.app) pid 701 is not running ..."}
{"inventoryFailed":true,"code":0,"status":"PASS","actual":"none listed running"}
```

Hermetic: every spawn goes to `FakeMac.spawner` or a canned `reply` (`e2e/src/safety/fake-mac.ts:19`, `:212`); Herdr is fake pid 701; the home folder is a temp dir.

## Path (paths under `e2e/src/`)

- `drivers/registry.ts:89-104` `start()`: runs `ps -A -o pid=,lstart=,comm=` (timeout `psMs`, 5 s) and parses `r.stdout` without looking at `r.exit`, `r.signal` or `r.timedOut`. Then intersects with `kh app list` (`native/kh/Apps.swift:34`, `NSWorkspace.runningApplications`); an app with no start time is dropped silently.
- `core/proc.ts:248`: nonzero exit, timeout and signal come back as data. Only `IncompleteOutputError` throws.
- `run.ts:230`: `start()` runs only inside the `skipped-quits` preflight check (`safety/preflight.ts:103`). A throw there becomes a refusal (`preflight.ts:30-35`) before `onStarted` and `takeLock` (`safety/session.ts:199-203`).
- `run.ts:258`: `startSnapshot` filtered to protected bundles (`drivers/app-catalog.ts:193`) is the run's only protected list. `safety/session.ts:296` → `oracles/desk.ts:68-73` checks it.
- The same empty data also weakens `counts()` (`registry.ts:75`), the preflight skipped-quit facts and `probe/run-probe.ts:153`; the fix at the source covers them.

## Files that change

- `e2e/src/drivers/registry.ts`, in `start()` only:
  1. After `ps`, throw when `r.exit !== 0 || r.signal !== null || r.timedOut`, with a message that names the process inventory (for example `the process inventory (ps -A) could not be read: exit 1`).
  2. After `appList()`, for each app whose bundle is protected (import the protected bundle list from `app-catalog.ts`) and has no entry in `started`, call `lstartOf(pid)` once. Null → throw (`could not read the start time of protected app <bundle> pid <pid>`); otherwise add it to `started` before `startPids` and `startSnapshot` are built.
  3. A clean `ps` with no protected app keeps returning `[]`.
- No call-site changes: the existing `skipped-quits` catch turns the throw into a refusal with exit 2.

Prototype of exactly this was about 12 lines; `bun test` 618 pass / 0 fail, `bun run typecheck` clean; discarded afterwards.

## Plan (test first, one commit each)

1. `drivers/registry.test.ts`: `start()` rejects on `ps` exit 1, on a signal, and on `timedOut`; a protected pid listed by `kh` but missing from `ps` gets its start time from `lstartOf`, or makes `start()` reject when that read returns null; a clean `ps` with no protected app resolves to `[]`. Red, then the registry change.
2. `run.test.ts` through `setup` and production `main`: a failed inventory gives exit 2 with a refusal whose text names the process inventory, and no run folder, backup or lock. Turn the audit script's case into this test.
3. Regression control (already green): a protected app present at preflight that exits mid-run gives FAIL on `desk.protected-apps-running` and exit 1.

Checks: `cd e2e && bun test && bun run typecheck`.

## Defaults taken

- The refusal stays under the `skipped-quits` check name (minimal); its text names the process inventory. A dedicated `protected-apps` preflight check is a possible follow-up, not part of this ticket.
- Only protected bundles get the re-read; other apps missing from `ps` keep today's behaviour.
- A `ps` output with zero parsed rows but exit 0 is not treated as a failure here.

## Open questions for the owner (none block the build)

1. Should the run refuse when Herdr or T3 Code is not running at all at preflight? On your desk they always are, so an empty protected list probably means something is wrong. That would be new behaviour, not part of this fix.
2. Side finding: `GuardContext.protectedPids` and `protectedWindows` (`core/guard.ts:19-20`) are declared but never set, so the guard's second layer for `kh app activate` / `kh windows focus` does nothing (the app driver still refuses protected apps). Separate ticket, or delete as dead code?

## Not verified

Real `ps -A` failure modes on this Mac were not provoked; when it can fail (a timeout above 5 s under heavy load, an external signal) is from memory. No live run.
