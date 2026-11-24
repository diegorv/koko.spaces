# 02 discovery: backup, restore and preflight protect the owner's state

Builds on `work/01/` (Issue 01's `core/`, `dsl/`, `report/`). Only what differs is listed.

## Files that change

- `e2e/src/core/guard.ts:6` `GuardContext` gains optional `pendingDir` and `arrangementArgs`; `:106-110` the `defaults` rule passes koko's import/delete and the four WindowManager keys; a new `displayplacer` rule. Tests in `guard.test.ts`.
- `e2e/src/run.ts:93-122` the live path runs `safety/session.ts` (preflight before the run folder, a mutable guard context, signals, the `safety` port); `run.test.ts:76-119` gets a temp home, a fake Mac and the `harness-01` list line.
- `e2e/package.json:6` adds `e2e:restore`.
- New, one module per file, as the Issue's **Files** list: `safety/{paths,fs,lock,backup,seed,restore,koko-life,preflight,owner,signals,session}.ts` + tests, `restore-cli.ts` + test, `static/no-delete.test.ts`, `safety/harness-01.test.ts`, `scenarios/harness/harness-01-backup-fresh-koko-restore.scenario.ts`.
- `e2e/src/core/clock.ts:30` `FakeClock.advance(ms)`: tests move time without `.sleep(` (no-sleep scan).
- Two test-only helpers, `safety/fake-mac.ts` and `safety/session-harness.ts` (a session on it, `crashAt`). `fake-mac.ts` is a `Spawner` that plays koko, `defaults`, `plutil`, `ps`, `displayplacer` and `caffeinate` on a temp home, behind the real `makeProc` and guard, so every test also proves the guard passes the argv.

## Plan

1. `paths` + `fs` (+ `no-delete` scan, word-bounded so `perform(` is not `rm(`).
2. `lock`, `seed`, `koko-life`, `backup` over the fake Mac.
3. `restore`: `RestoreFile`, pure `restorePlan` returning data steps (with a printable `text`), `runPlan` + an executor that holds the ports.
4. `preflight`, `owner`, `signals`.
5. `session`, `restore-cli`, `run.ts` wiring, `harness-01`.

## Prior art

- Issue 01's `proc.test.ts` fake `Spawned`, `run.test.ts` temp folders, `FakeClock`.
- Owner suite's `writeRestore` (tmp + rename): `fs.writeAtomic`.

## Defaults taken (beyond the Issue's own)

- The plan's `koko-files` step comes from the entry, or from `pending/backup/manifest.json` when a crash fell between the backup's rename and the entry; without a manifest there is none.
- `pending/` is retired only when no `koko-files` step failed, in every mode, so a failed teardown still blocks the next preflight.
- The retire target gets `-2`, `-3`… on a clash (`moveAside` with a name), never an overwrite.
- `quit()` returns at once when koko is not running, so it never launches koko to quit it.
- A bool `macos-setting` is written back as `-bool true|false` from the `1`/`0` `defaults read` prints.
- The session replays only after the runner returned (an abort makes every later step SKIP and every post refused), so `backupHeld` is cleared after the plan in every mode, ready for Issue 06's re-home step.
- An abort (owner input or a signal) reports the scenarios the runner returned, the rest SKIP. The reason is "you used the Mac at HH:MM:SS" (no "during <step>": the runner does not expose the step) or "received SIGINT".
- STOP and a harness error tear down in `teardown` mode; owner input and signals in `abort` mode (the plans are equal until Issue 05).
- The owner watch is created by the caller with its own clock, so tests drive its polls by hand; the session does not await its background poll, which ends at its next read.

## Risks

- With no `kh session` probe (Issue 04) every live run is refused by preflight: intended, `harness-01` runs live only after Issue 04.
- The owner watch's `kh session` poll will count as spawns during `harness-00`'s steps once Issue 04 wires it.
- The abort replay waits for the step in flight to return; a step that never returns (no cap) would hold the replay. Steps wait only through `poll.ts` caps.
- After a crash between koko's quit and the backup's end, `e2e:restore` retires `pending/` but does not relaunch koko (nothing records that it ran); the owner relaunches it.
