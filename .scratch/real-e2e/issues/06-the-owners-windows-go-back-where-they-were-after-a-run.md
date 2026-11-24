# 06: The owner's windows go back where they were after a run

**What to build:** Re-homing, as owner decision 13 sets it. Before the backup, the suite records where each of the owner's windows was. After the restore and the relaunches, it sends each one back. The restore puts koko's files back byte for byte, but that is not enough. An app the suite quit and relaunched comes back as a new window that joins whatever workspace is shown where it opens, because fingerprint re-match is not built. A window koko still knows by its live binding gets its workspace back from the restored `state.json`, but it is not always back in its zone or at its free frame on screen.

`src/safety/rehome.ts`:

1. **Record**, before the backup, from live `koko state` (schema 6). For each owner window it keeps:
   - the workspace, by name and number (and id);
   - the placement and the zone by its number;
   - its free frame, from AX through `kh`, when its workspace is shown;
   - its display;
   - `windowID` and `pid`, the bundle id and the title.
   It also keeps which workspace each display shows. The record is written with the backup, so it exists exactly when a pending backup exists.
2. **Re-home**, after the restore, after koko is relaunched and the owner's apps are relaunched. Join each recorded window to a live one: by `windowID` (with the same pid) first, then by bundle id and title for an app the suite relaunched. Then fix only what differs:
   - `koko send <workspace> --window <key>` for the workspace;
   - `koko zone <n> --window <key>` for the zone;
   - an AX frame for a free window.
   At the end, each display shows the workspace it showed in the record.
3. **Report** what it could not match or fix, in the report's leftovers. The report names the app and the workspace, never the owner's window title.

Re-homing runs in the normal teardown, on an abort (owner input, SIGINT, SIGTERM) and in `bun run e2e:restore`. `--dry-run` prints its plan.

This Issue also connects Issue 05's drivers to Issue 02's safety code, because it is the first Issue blocked by both:
- the registry's entries go into the restore file;
- the Chrome preflight and the "quit steps that will be skipped" list go into preflight;
- the replay relaunches owner apps through `apps.relaunch`.

**Files:** e2e/src/safety/rehome.ts, e2e/src/safety/rehome.test.ts, e2e/src/safety/backup.ts, e2e/src/safety/backup.test.ts, e2e/src/safety/restore.ts, e2e/src/safety/restore.test.ts, e2e/src/restore-cli.ts, e2e/src/safety/preflight.ts, e2e/src/safety/preflight.test.ts, e2e/src/core/guard.ts, e2e/src/core/guard.test.ts, e2e/src/drivers/wire.ts, e2e/src/drivers/wire.test.ts, e2e/src/report/report.test.ts

**File notes:**
- New: `rehome.ts` and `rehome.test.ts`.
- `backup.ts`, `restore.ts`, `restore-cli.ts`, `preflight.ts` (Issue 02), `guard.ts` (Issue 01) and `wire.ts` (Issue 05) get only the hooks named in Notes.
- `report/report.test.ts` (Issue 01) gains one case. The report model and renderers need no change, since Issue 01's `RunReport` already has the leftovers and teardown lists.
- Find each by the names given, if it moved.

**Blocked by:** 02, 03, 05

**Status:** resolved

**Notes:**

- Spec: `.scratch/real-e2e/spec.md`. Read these sections:
  - Owner decisions 2, 4 and 13.
  - "Decisions the implementer takes": the abort rule, report location.
  - Safety: Backup, Restore, Baselines.
  - Scenario DSL and report: the leftovers diff.
- Design:
  - `work/design/D1-harness.md` §4: backup steps 1–5, the restore file, the replay order, `restorePlan`/`runPlan`.
  - D1 §6: report leftovers.
- Review:
  - `work/review/R3-safety-quality-slicing.md` §1 S2-5 (baselines before the quit, put-back), S1-2 (restore order, displaced files), S2-9 (guard).
  - `work/review/R2-correctness.md` §1b "Relaunch" (a relaunch resets every workspace to its first variant, clears focus, rules arrive after the launch) and C6 (always pass `--display`).
- The cli-evolution contract this uses (`.scratch/cli-evolution/spec.md`, Contract):
  - `koko send <workspace> [--window <key>]` and `koko zone <n> [--window <key>]`. Neither takes `--display`.
  - `koko switch <workspace> --display <display>`.
  - The workspace selector is `1`–`9`, `id:<n>`, or a name.
  - `zone --window` is refused for a window whose workspace is not shown, and it records the app's seat, as ⌃⌥⌘F-n does (cli-evolution Owner answers).
  - A send into a workspace that seats the app takes the zone (R2 §1b "Seats").
  - `send --window` and `zone --window` move no keyboard focus.
  - Every mutation takes `--json`.
- Read model: schema 6 from cli-evolution Issue 03.
  - Windows are listed per workspace (`workspaces[].windows[]`), with `key`, `windowID`, `pid`, `bundleId`, `title`, `display`, `placement` (`"zone"`/`"free"`/null) and `zone` (the zone's id).
  - Zones (`workspaces[].zones[]`) have `id` and `number`. The zone number is the number of the zone whose `id` equals the window's `zone`.
  - `displays[]` has `key` and `activeWorkspace`.
- Names to reuse:
  - Issue 02's backup, restore plan and replay (`restorePlan`, `runPlan`), the restore file and the `pending/` folder.
  - Issue 03's koko driver and oracles.
  - Issue 05's `apps`, `registry`, `chromePreflight`, `preflightInfo` and `makeDrivers`.
  - Read the merged code and use the names they shipped.
- The relay never runs any of it on the desk. Never run `bun run e2e` or `bun run e2e:restore` in the relay; `E2E_LIVE` is never set there. Everything is checked with a fake koko, a fake `kh`, a temp-dir root and canned `koko state` JSON built from cli-evolution Issue 03's exact-JSON test.

The record (`recordOwnerDesk(koko, kh) → RehomeRecord`):
- When: before Issue 02's backup quits koko (spec, Baselines: afterwards every window has been unparked and the record would be wrong). It needs `koko state` with `source: "live"`. A file source refuses.
- Shape (`schema: 1`):
  `{ takenAt, revision, displays: [{ key, shownWorkspace: { id, number, name } }], windows: [{ windowID, pid, bundleId, title, app, workspace: { id, number, name }, display, placement, zoneNumber, shown, freeFrame }] }`.
  - `zoneNumber` is null unless the placement is `zone`.
  - `shown` is true when the window's workspace is shown on some display.
  - `freeFrame` comes from `kh frame <windowID>` only for a free window whose workspace is shown. Otherwise it is null: a parked frame is the park point, not the owner's frame.
- Every tracked window counts as an owner window. Before the backup, the suite owns none.
- Write: Issue 02's backup writes it as `rehome.json` through `backup({ extra })` into `pending/backup.tmp/`, next to the manifest and before the rename to `pending/backup/`. It goes through the same atomic write. Default taken: the record is read before the backup and written with it, so a crash never leaves a pending backup without its record.
- `rehome.json` holds titles (the join needs them), and lives outside the repo under `~/Library/Application Support/koko-spaces-e2e/`. Titles never go into the report or `harness.ndjson` (R3 S3-10).

Where re-homing runs in the replay:
- D1 §4's fixed order gains one step, after "relaunch the owner's apps" and before "leftovers diff".
- If Issue 16's arrangement entry exists, the order is: restore the display arrangement, then the files, relaunch koko, relaunch the owner's apps, re-home. The record's display keys only mean something in arrangement A.
- It runs in the teardown, in the abort replay, and in `e2e:restore`.
- On an owner abort, the suite-launched apps are left running (spec, "Decisions the implementer takes"). Re-homing touches only owner windows from the record, so it is the same step there.
- It is input-free: CLI commands and AX frame writes only, no key, click or drag (D1 §4: "every replay step is input-free").
- Wait first: `koko ping` gives `ready` and `trusted` (cap 15 s). Each app in a `relaunch` entry must show a window in `koko state` (cap 25 s each, 30 s in all, through `poll.until`; research 09 #30, GitHub Desktop took ~20 s). An app that never shows one is listed and skipped.
- A missing or unreadable `rehome.json` gives one leftover line, "no re-home record", and no command.

The join (pure: `joinRecord(record, liveState, relaunched) → Join[]`):
1. By `windowID` with the same `pid`: the binding survived, so it is the same window.
2. For a recorded window still unjoined whose bundle id is in a `relaunch` entry: the live window of that bundle id, not yet joined, whose `title` equals the recorded title.
   - Default taken: when the app is `singleWindow` in the catalog, exactly one window of that bundle was recorded, and exactly one unjoined live window has that bundle, they join by bundle id alone. The report says "joined by app (title changed)": an Electron or chat app's title changes on its own.
3. Anything else is unmatched, with a reason: "window gone", "two candidates", or "app not relaunched".

The plan (pure: `planRehome(record, liveState, joins) → Step[]`). It compares only what can differ and emits steps in this order:
- Workspace: the live window's workspace differs from the recorded one. The step is `koko send <sel> --window <key> --json`. `<sel>` is the number if the recorded workspace has one, else `id:<id>`, but only when the live workspace under that selector has the recorded name (case-insensitive). Otherwise the window is unmatched: "workspace <name> not found".
- Zone, when the recorded placement is `zone`:
  - If after the send the live zone number equals `zoneNumber` (a seat took it), nothing more.
  - If the workspace is shown: `koko zone <zoneNumber> --window <key> --json`. That also restores the window to the zone's frame on screen, so a window whose binding survived but sits off its zone after the relaunch is fixed too.
  - If the workspace is hidden: group these windows by workspace. Run `koko switch <sel> --display <recorded display> --json`, then the `zone` steps, then switch that display back (below).
  - A recorded zone number past the live workspace's zones is unmatched: "zone <n> not in the workspace".
- Free, when the recorded placement is `free` and `freeFrame` is set:
  - after membership is right and the workspace is shown, run `kh setFrame(windowID, freeFrame)` when the AX frame differs by more than 2 pt (D1 §3 round-trip tolerance), then `stable()` on it.
  - For a free window whose workspace was hidden at record time, there is nothing more to do. Default taken: a surviving window keeps the free frame from the restored `state.json`, and a relaunched one keeps the frame it reopened at. The report shows the second as INFO, not a leftover.
- Displays: last, `koko switch <shownWorkspace sel> --display <key> --json` for each display whose live shown workspace differs from the record. Every display-scoped command passes `--display` (R2 C6).
- Nothing differs: no step. The restored `state.json` already places every window whose live binding survived, and re-homing only fixes what differs (owner decision 13).

Running the plan (`runRehome`):
- One step at a time. The koko driver branches on the reply's `error.code` (spec, Drivers).
  - A refusal (`refused`, `no_such_*`, `ambiguous`) lists the window with koko's message, and re-homing goes on with the next one.
  - `not_trusted`, `not_ready`, `shutting_down` or exit 69 stop re-homing. The rest is listed as "koko stopped answering".
- After the steps, re-read `koko state` and check each joined window against the record (workspace, zone number, and the free frame ±2). Whatever still differs is a leftover, with what differs.
- Cap: 90 s in all. The report counts what is left when the cap runs out.

Guard (`core/guard.ts`; D1 §4: "Any `koko` mutation is refused while no `pending/` backup exists"):
- Once the restore has put the owner's files back, the only koko mutations allowed are the ones `rehome.ts` builds: `send <sel> --window <key>`, `zone <n> --window <key>` and `switch <sel> --display <key>`, each with `--json`. The restore file's state (files restored, `pending/` not yet retired) marks that phase.
- Any other mutation then is refused, because the owner's real state is live again. Default taken: the guard learns the phase from the restore file, not from a flag the caller passes, so a scenario can never claim it.

Wiring (Issue 05 into Issue 02):
- `wire.ts` `makeDrivers` passes Issue 02's restore-file writer as the registry's `persist`. Every `pid`, `window`, `relaunch` and `tmpdir` entry then lands in `pending/restore.json`, atomically, before use.
- `preflight.ts` replaces Issue 02's simple Chrome check with `chromePreflight` as the refusal, and `preflightInfo` as info lines in the report header (owner decision 2: "Preflight lists the owner apps whose quit steps will be skipped…").
- The replay's "relaunch the owner's apps" step calls `apps.relaunch(entry)` for each `relaunch` entry. Keep Issue 02's step if it already does the same `open -g -b` and first-window wait. Do not add a second relaunch.

`e2e:restore --dry-run` prints the re-home plan too:
- built from `rehome.json` and the live `koko state` when koko runs;
- otherwise "re-home: after koko is relaunched, <n> recorded windows will be joined".
- It sends nothing.

Report (no report source changes). Issue 01's `RunReport` already has `leftovers.ownerWindowsNotRehomed: string[]`, `teardown: string[]` and `header.facts: string[]`. Fill them; add no new field:
- `leftovers.ownerWindowsNotRehomed`: one plain-words line per window, `"<app>: want <want>, have <have> (<reason>)"`. For example: `"Visual Studio Code: want zone 2 of Dev, have free in Web (koko refused: …)"`. There is no title. A builder `notRehomedLine({ app, want, have, reason })` makes the line, so the wording lives in one place.
- `teardown`: each re-home step and its outcome, for example `send Visual Studio Code window 41 to "Dev": done`.
- The "joined by app (title changed)" and "kept the frame it reopened at" notes go into `teardown` as `info:` lines.

Test first (each fails before the change):
- `rehome.test.ts` (fake koko replies and `koko state`, fake `kh`, fake clock):
  - `"the record lists each owner window with workspace name and number, placement, zone number, display, windowID, pid, bundle id and title, and a free frame only for a shown free window"`.
  - `"the record refuses a koko state read from the file"`.
  - `"a window whose binding survived and already sits where it was gets no command"`.
  - `"a window in another workspace is sent back with koko send <number> --window <key>, and an unnumbered workspace with id:<n> when its name still matches"`.
  - `"a zoned window on a shown workspace goes back with koko zone <n> --window <key>"`.
  - `"a zoned window of a hidden workspace is put back by switching that workspace onto its recorded display, zoning it, and switching the display back"`.
  - `"a send that a seat already puts in the recorded zone gets no zone command"`.
  - `"a free window on a shown workspace gets its recorded frame through AX when it is more than 2 pt off, and none when it is within 2 pt"`.
  - `"a relaunched app's window joins by bundle id and title when its windowID is gone, a single-window app joins by bundle id alone, and two candidates leave it unmatched"`.
  - `"a window of an app the suite did not relaunch whose windowID is gone is unmatched as window gone"`.
  - `"each display shows the workspace it showed in the record at the end, with --display on every switch"`.
  - `"a refused command lists that window with koko's message and re-homing goes on; not_trusted stops it and lists the rest"`.
  - `"windows that still differ after the steps become ownerWindowsNotRehomed lines with app, want, have and reason, and no title"`.
  - `"no record gives one leftover line and no command"`.
- `backup.test.ts`:
  - `"rehome.json is read before koko is quit and written into pending/backup.tmp before the rename to pending/backup"`.
- `restore.test.ts`:
  - `"the replay re-homes after the files are restored, koko is relaunched and the owner's apps are relaunched, and before the leftovers diff"`.
  - `"the abort replay re-homes too and leaves suite-launched apps running"`.
  - `"e2e:restore --dry-run prints the re-home plan and sends nothing"`.
  - `"relaunch entries go through apps.relaunch exactly once"`.
- `guard.test.ts`:
  - `"after the files are restored, only rehome's send --window, zone --window and switch --display are allowed, and any other koko mutation is refused"`.
- `preflight.test.ts`:
  - `"a Chrome not started by this run refuses the run with the owner-decision-12 message, and the skipped-quit list reaches the report header"`.
- `report.test.ts`:
  - `"ownerWindowsNotRehomed lines from re-homing render in the Markdown and the JSON from one model, with no window title"`.
- `wire.test.ts` (Issue 05's file):
  - `"the registry's entries are written through the restore file before the call that registered them returns"`.

- [x] Test first: every case named under Test first fails before the change and passes after.
- [x] Guard: Issue 02's existing backup, restore and preflight tests still pass unchanged. The only changes to them are the new cases above.
- [x] Guard: no title of a recorded window appears in `report.json`, `report.md` or `harness.ndjson` in any test fixture (a check over the rendered output).
- [x] `bun run e2e:restore --dry-run` against a temp-dir `pending/` with a `rehome.json` fixture prints the re-home lines, and the fake `Proc` received no koko mutation.
- [x] `cd e2e && bun test && bun run typecheck` passes, and so do the typecheck check and the full suite of `.agent-relay-lite/config.json`.

## Comments

- 2026-11-24, from Issue 05 review (finding 1, major): `core/guard.ts` now refuses `kh windows close` unless `ctx.ownedWindows` holds the CG id, `kill -TERM` unless `ctx.ownedPids` holds the pid with a matching lstart, `code -n` without `ctx.runTmp`, and Chrome's `open -b` without the run's `--user-data-dir` (or, for a bare reopen, without an owned pid). Nothing feeds these yet: `run.ts` builds only `{ backupHeld, pendingDir, arrangementArgs }`. This Issue wires `makeDrivers` into the run, so merge `registry.guardFacts()` (with `runTmp`) and Herdr's and T3 Code's pids and CG ids from preflight into run.ts's guard context, read lazily per spawn, and add a test that a wired `apps.closeWindow` passes the real guard. Without it, Issue 07's first armed press cannot close the `koko-e2e-sink` window.

- 2026-11-24, from Issue 02 review (finding 8, a nit), passed on by Issues 04 and 05: `e2e/src/safety/owner.ts` gives the owner-input reason as "you used the Mac at HH:MM:SS", without the spec's "during <scenario> step <n>", because the runner does not expose the running step. Add the scenario and step here, where `makeDrivers` meets the runner.

- 2026-11-24, from Issue 05 review round 2 (a minor finding): `e2e/src/core/guard.ts` allows the bare `open -b com.google.Chrome` reopen when any owned suite pid exists, not only a Chrome pid. Put the app in `guardFacts().ownedPids` and add a refused row for a reopen with no owned Chrome pid.

- 2026-11-24, from Issue 03 review (finding 4, a nit), not done by Issue 05 because it did not touch the runner: `e2e/src/run.ts` finds each scenario's events-log slice by counting `unmet` calls, which depends on the runner calling `unmet` exactly once per scenario, in `selected` order. If this Issue touches `dsl/runner.ts` or that part of `run.ts`, give the runner an `onScenarioStart(id)` hook (or put `events` marks into `ScenarioResult`) instead.
- 2026-11-24, branch `issue/06-the-owners-windows-go-back-where-they-were-after-a-run`: restore now re-homes the owner's recorded windows and displays from `rehome.json` (koko waits, 90 s cap, per-window and per-display leftovers, dry-run lines). Fix round 1 (review.md, CHANGES_REQUESTED): koko going down is caught and every window listed, a stop no longer skips the check, display shown workspaces are checked, free-vs-zoned differences count, the cap counts the waits. Fix round 2 (review-2.md, APPROVED, one nit): a throwing re-home lists each recorded display. Round 3 (review-3.md): APPROVED, no findings. Full suite at 81850cd: swift test passed (395 + 1129 tests), bun test 283 pass, 1 skip, 0 fail, typecheck passed; exit=0 (run 1 had failed static/no-sleep.test.ts on `.sleep(` in rehome.test.ts, fixed).
