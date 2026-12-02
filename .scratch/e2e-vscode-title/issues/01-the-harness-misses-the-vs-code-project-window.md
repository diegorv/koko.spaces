# 01: The harness misses the new VS Code project window, so every scenario that opens one fails at its start

**What to build:** a live run whose start opens a VS Code project window (`code -n <run temp>/vscode-koko-e2e-dev`) finds that window and builds the start, with VS Code 1.148.0 as installed on the owner's Mac.

Today the window opens, titled `Welcome — vscode-koko-e2e-dev`, but `showsProject` (`e2e/src/drivers/apps.ts:73-79`) accepts only `<folder>`, `<folder> — Visual Studio Code` and `<editor> — <folder> — Visual Studio Code`. No candidate matches, so `newWindow` fails with `0 new Visual Studio Code windows titled vscode-koko-e2e-dev, not one` and leaves the VS Code it launched running. The next scenario then counts that VS Code as the owner's and refuses: `the owner's Visual Studio Code runs; a new window would open in it`. The owner's VS Code settings have no `window.title`, so the title is VS Code's own default.

Seen in two runs on 2026-12-02, both with `--issue` on preferred-display-switch Issue 01 (zones-01, displays-01), koko 0.2.709-0354a05: `20261202-050105-828d12e` and `20261202-051124-828d12e`. Both FAIL with 0 checks run, both scenarios at their start.

Both runs also failed the restore stage `koko-defaults` ("defaults import read-back differs from the verified backup") although `defaults export dev.diegorv.koko-spaces` equalled `backup/defaults.plist` key by key right after. That left koko quit, the owner's windows not re-homed and `pending/` kept until the stages were resolved by hand (`bun run e2e:restore --resolve … repair`). It may be the same read-back race in every run, or something this domain's three keys trigger; triage decides whether it is its own Issue.

**Blocked by:** None (can start immediately)

**Status:** needs-triage

- [x] A harness self-test, written first and seen failing: a VS Code window titled `Welcome — vscode-koko-e2e-dev` (no app name) counts as the project window.
- [ ] A VS Code the suite launched for a window it then could not find is the suite's to quit, so the next scenario does not take it for the owner's.
- [x] `cd e2e && bun test` and `bun run typecheck` pass.

E2E: displays-01, zones-01

## Comments

- 2026-12-02: opened from preferred-display-switch Issue 01's live sign-off. VS Code 1.148.0; the title read with agent-desktop `list-windows --app Code` while the window was left open.
- 2026-12-02: `showsProject` now accepts `[editor — ]folder` with or without the trailing ` — Visual Studio Code`; two tests in `e2e/src/drivers/apps.test.ts` (the matching table and a new-window test) failed before the change. `bun test`: 619 pass; typecheck passes. The next run (20261202-052041-828d12e) got past VS Code and stopped at `no Claude window in koko state` (see `.scratch/late-first-window/issues/01-a-running-apps-first-window-is-not-tracked.md`). The leftover-VS Code criterion is still open.
- 2026-12-02: the `koko-defaults` restore failure is now its own Issue, `.scratch/e2e-defaults-restore/issues/01-the-restore-compares-koko-s-defaults-by-their-bytes.md`: the restore compares the export's bytes, and `defaults export` does not keep the key order. This Issue keeps the leftover-VS Code criterion.
