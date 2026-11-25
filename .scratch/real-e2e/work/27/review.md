VERDICT: CHANGES_REQUESTED

## Acceptance criteria

The Issue file has no `- [ ]` checklist, so there are no checklist lines to mark. Its seven numbered "What changes" items and its "Test first" list act as the criteria. Each is checked in the next section.

## Change items checked

1. **Preflight stops refusing a running Chrome**: met.
   - `e2e/src/safety/preflight.ts`: the `chrome` check is gone from `defaultChecks` (both branches), and so is `AppsPreflight.processes`.
   - `e2e/src/drivers/apps.ts`: `chromePreflight` is gone. `e2e/src/run.ts:206-210` no longer wires the ps and app-list read.
   - The start snapshot (`registry.start`) is generic, and Chrome, now `after-check`, takes part in `preflightInfo` like any owner app.
   - Tested by preflight.test "a running owner Chrome does not refuse the run", which also asserts there is no `chrome` check. run.test's refused case now uses a STOP file, and session.test's uses a missing koko CLI.
2. **The suite's Chrome windows open in the owner's Chrome**: met, with findings 2 and 3.
   - `app-catalog.ts:97-103` `chromeWindow` has no `--user-data-dir`, `--no-first-run`, `--no-default-browser-check` or `-n`. With Chrome not running it is `open -g -b com.google.Chrome --args --new-window <data: page>`; with Chrome running it is AppleScript `make new window` plus `set URL of active tab of w`.
   - `apps.ts:48,188,218-224`: `inOwnerApp` lets the window's holder be the owner's Chrome pid, which is never registered as the suite's.
   - `registry.ts:16-17,122` records each window with `cameWithLaunch`.
   - `restore.ts:127-129,377-393` adds the `close-windows` step right after release-input in every mode. It closes only registered Chrome windows that did not come with a launch, through `apps.closeWindow`, which checks the CG id, pid and lstart.
   - The step is wired in session.ts:228, run.ts:218 and restore-cli.ts:113-121 (with `guard.ownedWindows` from the restore file).
   - Tested by apps.test "a Chrome window opened by the suite while Chrome runs comes from Chrome itself, without a throwaway profile" and "the teardown closes only the Chrome windows the suite opened". The second covers all three plan modes, and checks that owner windows, the suite's kitty window and launch-restored windows are kept.
3. **The owner's Chrome windows take part**: met (no code needed).
   - `oracles/desk.ts:79` skips windows whose bundle is in the scenario's `mayMove`. A scenario that pulls Chrome lists `com.google.Chrome` there, so pulling a Chrome window is not a failure in itself.
   - Re-homing (`safety/rehome.ts`) has no Chrome exclusion.
4. **Chrome may be quit and reopened in reopen tests**: met, with finding 3.
   - The row is `quit: "after-check"` with no `quitVia`, so the quit is an Apple Event. Its check is clean unless a sheet or dialog is open.
   - `ensureNotRunning` registers the relaunch before the quit and never kills. The `chromeAlone` gates are gone from reopen, quit and chromeTitles.
   - The teardown's `relaunch-app` step and the "Apps not relaunched" line are generic.
   - Tested by apps.test "Chrome is quit by Apple Event in a reopen test and relaunched by the teardown when it ran at the start", which includes the sheet case giving a CHECK.
5. **The guard follows**: not met (finding 1).
   - The `open` rules (`guard.ts:275-292`) are right: they allow `open [-g] -b com.google.Chrome` and `--args --new-window data:text/html,…`, and refuse `-n`, `--user-data-dir`, other pages and extra flags.
   - The osascript rule still lets any script reach the owner's Chrome, so the guard allows more than items 2 and 4 need.
   - Herdr and T3 Code stay refused, tested by guard.test "the suite's Chrome window and Chrome's quit and reopen are allowed, and Herdr and T3 Code are still refused".
6. **The throwaway profile's leftovers go**: met.
   - `restore.ts:395-398` `runTemp` trashes the folder with no ps read.
   - Tested by restore.test "the run-temp step trashes the run's folder without waiting on a Chrome profile", which asserts that no call is made and no leftover is recorded.
7. **P11 changes**: met, with findings 4 and 5.
   - The probe is renamed to `probes/p11-chrome-new-window-in-owners-chrome.ts` and imported in probes.ts. It records the 10 s answer, the window id, the display and whether AppleScript sees the window. It closes only its own window and quits Chrome only when it started it.
   - `chromeProbed`, `PROBED_CHROME_FIELDS`, kit.ts `CatalogAnswer`, render.ts and app-catalog.probed.ts all use `newWindowWithin10s` and `appleScriptSees`.
   - The Issue 07 P11 row is updated.

Test-first list: every named test exists under its exact name: preflight.test, the three apps.test tests, guard.test and restore.test. app-catalog.test also has a variant of the first apps test.

## Checks run (this review)

- `swift build --build-tests && scripts/lint.sh`, under the runner (540 s): exit 0.
- `bun run typecheck` in e2e/, under the runner (300 s): exit 0.
- `bun test`, under the runner (300 s): 168 pass, 0 fail, exit 0. The test verdict rests on these 17 files:
  - src/safety/preflight.test.ts, src/run.test.ts, src/drivers/apps.test.ts, src/drivers/app-catalog.test.ts, src/drivers/registry.test.ts, src/core/guard.test.ts
  - src/safety/restore.test.ts, src/safety/fs.test.ts, src/safety/session.test.ts, src/restore-cli.test.ts, src/probe/probe.test.ts, src/probe/probe-bodies.test.ts
  - src/static/no-delete.test.ts, src/static/no-sleep.test.ts, src/static/no-spawn.test.ts, src/static/scenario-lint.test.ts, src/safety/rehome.test.ts
- `bun test src/safety/harness-01.test.ts`, under the runner (300 s): 2 pass, exit 0.
- A scratch script, not committed, ran `classify` from `e2e/src/core/guard.ts` with `{ backupHeld: true }`. It returned `{"allow":true}` for each of these:
  - `osascript -e 'tell application id "com.google.Chrome" to close every window'`
  - `… to close active tab of window 1`
  - `… to execute active tab of window 1 javascript "1"`
- No command was stopped at its bound. The full suite was not run: that is deliver's step.
- Not live-checked (owner-only, as the Issue says): how the owner's Chrome takes `make new window`, and a quit with many windows open.

## Findings

1. **major**: `e2e/src/core/guard.ts:111-133`. Item 5 says the guard allows what items 2 and 4 need "and nothing else for Chrome".
   - The osascript branch allows any script addressed to `application id "com.google.Chrome"` except a forbidden quit. I checked that `close every window`, `close active tab of window 1` and `execute … javascript` all pass.
   - On main this hole could not reach an owner window: preflight refused a running Chrome, and the driver's `chromeAlone` sent Apple Events only to the throwaway Chrome. On this branch the owner's Chrome runs during the run, and both of those are gone. The promise "never closes an owner window or a tab inside one" now rests on the driver alone. Herdr and T3 Code get two layers.
   - Fix: when a script names `com.google.Chrome`, allow only the three shapes the suite sends: `quit`; the `make new window` / `set URL of active tab of w to "data:text/html,…"` block; and `chromeTitles`' `set titles to title of every window`. Refuse anything else, such as `close`, `delete` or `execute`, with its own rule, and add those refusals to the guard.test case.
2. **minor**: `e2e/src/drivers/apps.ts:157-165` with `app-catalog.ts:140`. `catalog.chrome.launch` is `chromeWindow`. So `apps.launch("chrome")` while a Chrome runs sends the AppleScript `make new window`, and `newPid` then waits 10 s for a process that never comes and throws `AppStepFailed`.
   - The window that AppleScript made in the owner's Chrome is never registered, so no teardown closes it.
   - Today's probes reach `launch` only when Chrome was not running at the start (`suiteLaunchable`). A Chrome the owner starts mid-run, or a future scenario, hits this path.
   - Fix: make `launch` refuse Chrome (`AppRefused`) when `recipeArgs(...).running` is true, before any recipe runs. Add an apps.test case for it.
3. **minor**: `e2e/src/safety/restore.ts:127-129` and `apps.ts:256-262`. The close step finds suite windows only by their registered CG id.
   - Say a reopen test, or the teardown's own `relaunch-app`, quits and reopens the owner's Chrome while suite `data:` windows were open. If Chrome restores them, they come back with new CG ids. `close-windows` has already run (it runs before `relaunch-app`), and nothing lists those windows as a leftover. They stay in the owner's Chrome with no line in the report.
   - The build report names this risk but the code does nothing about it.
   - Fix (at least): after `relaunch-app` for Chrome, read Chrome's window titles. List any window that carries the suite's `koko-e2e-` title in `leftovers.other`, or close it if the owner agrees that a title match is enough. Add a restore.test case.
4. **minor**: `e2e/src/probe/probes/p11-chrome-new-window-in-owners-chrome.ts:22-31,40`. `ms` spans the whole of `apps.newWindow`, which includes the `stable` settle reads after the window appears and waits up to `windowCapMs` (15 s), not 10 s.
   - `newWindowWithin10s` can therefore be false for a window that appeared before 10 s.
   - A window that first appears after 10 s is recorded as `false`, which is right. A window that never appears within 15 s goes through the catch, which is also right.
   - Fix: time the first sight of the window, or name the settle time in the fact.
5. **minor**: `e2e/src/probe/probe-bodies.test.ts:193-221`. The P11 body test covers only the case where Chrome was already running.
   - The branch where the call starts Chrome is not covered: `launched !== undefined`, `recordLaunch`, then `quitOwned` after the close. Neither is the non-`AppStepFailed` refusal giving `noAnswer`. A regression that quits the owner's Chrome there, or never quits the one P11 started, passes.
   - Fix: add a case with `owned()` returning the window's pid. Assert `close <cg>` then `quit`, and the `launchToStateMs` record.
6. **minor**: `e2e/src/restore-cli.ts:113-121`, `e2e/src/safety/session.ts:228`. No test covers the close step's wiring in `e2e:restore` or in the session's abort replay.
   - restore-cli.test.ts and session.test.ts never reach `closeWindow` or `guard.ownedWindows`.
   - If the `guard.ownedWindows` line or the `closeWindow` dep were dropped, every Chrome window would be refused by `kh-close-unowned` or reported as "no app driver wired", and the tests would still pass.
   - Fix: add a restore-cli.test case with a restore file holding one Chrome window entry. Assert that `kh windows close <cg>` is spawned and allowed.
7. **nit**: `.scratch/real-e2e/spec.md:176` still lists "the throwaway Chrome profile's first-run sheets" among the probe questions, and `e2e/probed.md:130-133` still describes the old P11. probed.md is generated by the next probe run. The spec line could follow decision 12.
8. **nit**: `.scratch/real-e2e/issues/27-the-owners-own-chrome-is-a-test-app.md`. `relay review-lint` fails on this review with `relay: no acceptance criteria in .scratch/real-e2e/issues/27-the-owners-own-chrome-is-a-test-app.md` (exit 1). The Issue has no `- [ ]` checklist, so the review has no checklist lines to tick. Fix: none in the code. Deliver should note that the criteria are the numbered items above.

## Resolution

1. Fixed in f613c4b0: guard.ts refuses any osascript that names `com.google.Chrome` unless it is exactly one of the suite's three scripts (quit; the `make new window` / `set URL … data:text/html,<title>koko-e2e-…</title>` block; the window-titles read), with the rule `osascript-chrome-shape`. guard.test refuses `close every window`, `close active tab`, `delete tab`, `execute … javascript`, a `close window 1` line, another URL, and a quit with a close appended.
2. Fixed in 7a76a62a: `apps.launch("chrome")` throws `AppRefused` while Chrome runs, before any recipe is sent. apps.test asserts no `osascript` or `open` call and no registered window.
3. Fixed in ec483a90: after a successful `relaunch-app` for Chrome the executor reads the window titles (`chromeTitles` dep, wired in run.ts, session.ts and restore-cli.ts) and lists each `koko-e2e-` title in `leftovers.other` without closing it (a title match is not enough to close an owner-profile window without the owner's approval). An unreadable title list is a leftover too. restore.test covers the listing, the failure and a Chrome that was not relaunched.
4. Fixed in 6b125fec, by naming the settle time: the P11 summary now says the call's milliseconds include its settle reads. The bias is at most the two settle reads, 200 ms apart for Chrome, so I did not add a concurrent first-sight poll to the probe.
5. Fixed in 6b125fec: probe-bodies.test has the Chrome-start case (close, then quit of the started pid, `launchToStateMs` recorded) and the non-`AppStepFailed` case (`answered: false`, no catalog entry).
6. Fixed in 8ff7be01 for e2e:restore: a restore file with one Chrome window entry makes `kh windows close <cg>` run through the guard, and the owner's other window is left. FakeMac now answers `kh windows list` and `close`. Not done: a session.test case for the abort replay's `closeWindow` wiring (session.ts:228 only forwards `d.closeWindow`, as the executor test and this wiring test already cover the same path).
7. Fixed: spec.md's probe line follows decision 12. `e2e/probed.md` is generated by the next probe run and is left alone.
8. Not a code finding: the Issue has no `- [ ]` checklist, so `relay review-lint` cannot tick lines. Deliver should note that the criteria are the numbered change items.
