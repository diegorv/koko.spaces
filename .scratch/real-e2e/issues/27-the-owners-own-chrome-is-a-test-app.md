# 27: The owner's own Chrome is a test app

**What to build:** Kind: owner decision. The suite drops the throwaway Chrome profile and uses the owner's own Google Chrome and profile in the tests (spec, owner decision 12 as rewritten on 2026-11-25). The owner said: "NAO É PRA FECHAR O CHROME É PRA POR ELE COMO PARTE DOS TESTES EM WORKSPACE DO TESTE", "pode abrir e fechar" (the suite's own windows), and "VC PODE USAR O CHROME PRA ABRIR E FECHAR, MAS QUERO ELE EM OUTROS TESTES TB".

What changes:
1. **Preflight stops refusing a running Chrome.** `defaultChecks`' `chrome` check (`e2e/src/safety/preflight.ts`) and `chromePreflight` (`e2e/src/drivers/apps.ts`) no longer refuse "Google Chrome is running". A running Chrome is listed in the start snapshot like any owner app.
2. **The suite's Chrome windows open in the owner's Chrome.** `chromeWindow` (`e2e/src/drivers/app-catalog.ts`) launches and adds windows without `--user-data-dir`, `--no-first-run` or `--no-default-browser-check`. A running app ignores `open --args`. So when Chrome runs, a new window comes from Chrome itself, for example AppleScript `tell application id "com.google.Chrome" to make new window`. Check how Chrome takes it before you choose. The registry records each window the suite opened (its window id), and the teardown, including the abort replay and `e2e:restore`, closes only those. It never closes an owner window or a tab inside one.
3. **The owner's Chrome windows take part.** Scenarios may move the owner's Chrome windows into the test workspaces with `koko send/zone --window`, and Issue 06's re-homing puts them back. A gather or a seat that pulls an owner Chrome window is no longer a failure in itself.
4. **Chrome may be quit and reopened in reopen tests.** The catalog row's `quit: "suite-only"` and its check "the owner's Chrome must not run" go. Chrome is quit by Apple Event like the other owner apps that may be quit, and it is never force-killed. A Chrome that ran at the start is relaunched by the teardown (Issue 06's relaunch list), and its windows are re-homed. The owner accepts that a quit may lose an unsaved form or a session that Chrome does not restore. The report's "Apps not relaunched" line still names a Chrome that did not come back.
5. **The guard follows.** `e2e/src/core/guard.ts`'s Chrome rules (owner decision 12: a Chrome open only with the run's `--user-data-dir`, the bare `open -b` reopen only while the suite owns a Chrome pid) allow what items 2 and 4 need, and nothing else for Chrome. Herdr and T3 Code are still never quit or typed into.
6. **The throwaway profile's leftovers go.** The `chrome-profile/` handling in `e2e/src/safety/restore.ts` (the `run-temp` step that waits for no process with `--user-data-dir=<folder>/chrome-profile`) keeps moving the run's temp folder to the Trash, without the Chrome wait.
7. **P11 changes.** "The throwaway Chrome profile's first-run sheets" no longer applies. P11 records instead: whether the suite's new-window call (item 2) gives one new window in the owner's Chrome within 10 s, its window id and display, and whether AppleScript `count windows` sees it. Update the probe table in Issue 07's notes and `e2e/src/probe/probes/p11-chrome-first-run-sheets.ts` (rename it to match), and keep `chromeProbed`'s keys in step with what P11 records.

Test first (each fails before the change):
- `preflight.test.ts`: "a running owner Chrome does not refuse the run".
- `apps.test.ts` / `app-catalog.test.ts`:
  - "a Chrome window opened by the suite while Chrome runs comes from Chrome itself, without a throwaway profile";
  - "the teardown closes only the Chrome windows the suite opened";
  - "Chrome is quit by Apple Event in a reopen test and relaunched by the teardown when it ran at the start".
- `guard.test.ts`: "the suite's Chrome window and Chrome's quit and reopen are allowed, and Herdr and T3 Code are still refused".
- `restore.test.ts`: "the run-temp step trashes the run's folder without waiting on a Chrome profile".

Not verified here: how the owner's Chrome takes `make new window` and a quit with many windows open. The next live probe run (P11, P10) shows it.

**Files:** e2e/src/safety/preflight.ts, e2e/src/safety/preflight.test.ts, e2e/src/drivers/apps.ts, e2e/src/drivers/apps.test.ts, e2e/src/drivers/app-catalog.ts, e2e/src/drivers/app-catalog.test.ts, e2e/src/drivers/registry.ts, e2e/src/drivers/registry.test.ts, e2e/src/core/guard.ts, e2e/src/core/guard.test.ts, e2e/src/safety/restore.ts, e2e/src/safety/restore.test.ts, e2e/src/run.test.ts, e2e/src/safety/fs.test.ts, e2e/src/probe/probes/, e2e/src/probe/probes.ts, e2e/src/probe/probe.test.ts, e2e/src/drivers/app-catalog.probed.ts, .scratch/real-e2e/issues/07-live-run-1-the-probe-run-on-the-owners-mac.md

**Blocked by:** none

**Status:** ready-for-agent

## Comments
