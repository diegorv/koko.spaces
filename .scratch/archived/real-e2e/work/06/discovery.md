# 06 discovery: re-homing the owner's windows

Builds on `work/02/` (FakeMac, restore plan/executor, session harness) and `work/05/` (registry, `apps.relaunch`, `chromePreflight`, `preflightInfo`, `makeDrivers`). Only what differs is listed.

## Files that change (all under `e2e/src/`)

- New `safety/rehome.ts`: `recordOwnerDesk`, `joinRecord`, `planRehome`, `runRehome`, `notRehomedLine`. New `safety/fake-desk.ts` (test-only, like `fake-mac.ts`): a mutable `KokoState` behind FakeMac's `koko.reply`, plus a fake `kh` frame store, shared by `rehome.test.ts` and `report.test.ts`.
- `safety/restore.ts:16-24` `RestoreEntry` gains the registry's `Entry` kinds; `RestoreFile` gains `putRegistry(entries)`; `RestoreDoc` gains `filesRestoredAt`; `PlanStep` (:62) gains `relaunch-app` and `rehome`; `restorePlan` (:75) emits them after `relaunch-koko`; `makeExecutor` (:132) runs them through `ExecDeps.relaunchApp` / `ExecDeps.rehome` and marks the phase at the start of `koko-files`.
- `safety/session.ts:150-160`: the record is read after `isRunning`, before `koko.quit()`, and passed to `backup({ extra })`. Not in the Issue's **Files**, but the backup is called from here. `createSession` also returns `putRegistry`.
- `core/guard.ts:7-22,213-221`: `GuardContext.ownerStateLive`; while set, a koko mutation passes only as `send --json <n|id:n> --window <key>`, `zone --json <n> --window <key>` or `switch --json <sel> --display <key>`.
- `safety/preflight.ts:105-110`: with an `apps` port wired, the `chrome` check is `chromePreflight` and a `skipped-quits` check puts `preflightInfo` into the facts. Without the port the old osascript check stays, so Issue 02's test passes unchanged.
- `drivers/wire.ts:37`: `persist` becomes `restore: { putRegistry }`.
- `restore-cli.ts`: builds koko, kh and apps for the executor, composes the guard phase, and `--dry-run` prints the re-home plan.
- `run.ts`: builds `makeDrivers` with the session's `putRegistry`, merges `registry.guardFacts()` and the phase into the guard context, and wires record, re-home, relaunch and the preflight apps port.

## Plan (test first, one commit each)

1. rehome.ts record / join / plan / run + notRehomedLine (rehome.test.ts, 14 cases).
2. guard phase rule (guard.test.ts).
3. restore.ts plan + executor + RestoreFile.putRegistry (restore.test.ts, 3 of 4 cases).
4. session record before quit (backup.test.ts).
5. wire.ts restore writer (wire.test.ts); preflight (preflight.test.ts).
6. restore-cli dry-run (restore.test.ts case 4); run.ts wiring; report.test.ts case.

## Defaults taken

- The plan has a `rehome` step only when the manifest's `extra` names `rehome.json` and koko was running. A manifest that names it with the file missing or unreadable gives "no re-home record". The session always records when koko runs and re-homing is wired, so a live run never skips it. This keeps Issue 02's dry-run and crash tests unchanged.
- Order inside re-homing: sends, zones on shown workspaces, hidden-workspace groups, display switches, then AX frame writes. A frame write needs its workspace shown, so frame writes run after the display switches. The "displays last" rule still holds, because a frame write switches nothing.
- Zone and display steps are checked again against a fresh `koko state` just before they run, so a seat that took the zone, or a display already showing the workspace, sends nothing.
- The phase marker (`filesRestoredAt` in `restore.json`) is written at the start of the `koko-files` step, before any file moves. That is stricter than "after the files are back".
- `relaunch-app` runs once per app, even when the restore file has several `relaunch` entries for it.
- After a stop (`not_trusted`…), there is no post-check read. Every window with a step still to run is listed as "koko stopped answering".

## Risks / not done

- Nothing runs live. `kh frame` of a free window in a shown workspace, and koko's seat taking the zone on `send`, are assumed from the Contract.
- Left for later: Herdr's and T3 Code's pids from preflight in the guard context, the owner abort's "during <scenario> step <n>", closing owned windows and quitting suite apps in the teardown, and the runner `onScenarioStart` hook. All are Issue comments, not acceptance criteria.
