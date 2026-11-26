# 32: A VS Code the suite opened stays after a failed run, and the next run takes it for the owner's

**What to build:** Kind: harness bug. Found by live run 2 (Issue 09), run 1 and run 2.

- Run 1 (`~/Library/Application Support/koko-spaces-e2e/runs/20261125-234806-63c3fbe/report.md`): day-01 step 5 ran `code -n <runTmp>/vscode-koko-e2e-dev` (`logs/harness.ndjson` line 326, 02:48:34.892Z), then failed ("focus did not move to the AW after focusing window 430145"). The teardown never quit that VS Code: there is no quit, `osascript` or `kill` for it in the log. Yet the report's Leftovers section says "Other: none". The teardown then moved the run's temp folder to the Trash while that VS Code still had `vscode-koko-e2e-dev` open.
- That process (pid 94779, started 23:48:35 local time, argv `Code -n …/koko-e2e-20261125-234806-63c3fbe/vscode-koko-e2e-dev`, window "Welcome — vscode-koko-e2e-dev") was still running at 00:04, when run 2 started.
- Run 2 (`runs/20261126-000444-ffae479/report.md`) took it for the owner's VS Code. Day-01 step 5 failed: "the owner's Visual Studio Code runs; a new window would open in it" (`newWindow`, `e2e/src/drivers/apps.ts`). The agent quit it by hand after run 2.
- Side finding: that VS Code had eight untitled 1920×30 and 1470×33 windows at the top of each display (for example 430152 at -242,-1080 1920×30, and 430149 at 0,0 1470×33). This is where P10's "1920×30" frames came from (Issue 28).

Likely cause, not verified: `code` is VS Code's CLI launcher. It hands the folder to a new `Code` main process and exits, so the pid the suite registers (if any) is the launcher's, not the app's. Check how the apps driver and the registry record a `code -n` launch, and how the teardown and the abort replay quit suite-launched apps.

Change (test first, fake `Proc` and fake `kh`):
1. A `code -n` launch registers the `Code` process that owns the new window, found by its window, and the teardown quits it (Apple Event, as the catalog row says) on every path: end of run, abort replay and `e2e:restore`.
2. A suite-launched app still running after the teardown is named in Leftovers ("Other: <app> (pid) still runs"), never "none".
3. Test: "a VS Code opened with `code -n` in a step that then fails is quit by the teardown, and Leftovers names it if the quit fails".

**Files:** e2e/src/drivers/apps.ts, e2e/src/drivers/apps.test.ts, e2e/src/drivers/registry.ts, e2e/src/drivers/registry.test.ts, e2e/src/drivers/app-catalog.ts, e2e/src/safety/restore.ts, e2e/src/safety/restore.test.ts, e2e/src/report/

**Blocked by:** none

**Status:** ready-for-agent

## Comments
