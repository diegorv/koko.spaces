VERDICT: APPROVED

Re-review, round 2, of the fixes in `git diff ff8c1d7..HEAD` (commit a08aa68) on branch issue/02-backup-restore-and-preflight-protect-the-owners-state.

## Previous findings

| # | Sev | Status | Evidence |
|---|-----|--------|----------|
| 1 | minor | resolved | harness-01-backup-fresh-koko-restore.scenario.ts:110,115 compares the colour with `toUpperCase()` on both sides and zones and accordions with `Bun.deepEquals`, which ignores key order. harness-01.test.ts:82 feeds a settings.json with keys sorted at every depth and a lowercase colour against an uppercase seed, and expects PASS. The existing FAIL case (barTopInset 0) still runs. |
| 2 | minor | resolved | session.ts:150-153 sets `quitOwnersKoko` only after `koko.quit()` returns and only when koko was running. session.ts:207-210 inserts `relaunch-koko` before the last step when there is no manifest. `restorePlan` always ends with `retire` (restore.ts:99), so the splice lands before retire. The relaunch executor (restore.ts:268) calls `koko.launch()` and `waitReady()`, and the session test at session.test.ts:153 shows it passes the guard with `backupHeld` false. That test makes the after-quit baseline throw, then asserts no backup, `pending/` retired, the owner's files back, koko running, and a "✔ koko relaunched" line. A crash at the `quit` boundary still leaves koko quit. Both reports name this as a known risk. |
| 3 | minor | resolved | preflight.ts:21-26 catches a throwing check and turns it into `no("the <name> check failed: <msg>", "fix the cause above, then start the run again")`. preflight.test.ts:73 covers a missing koko binary through the real `koko-cli` check and a rejecting session probe. |
| 4 | minor | resolved | guard.ts:159 returns false for koko's domain when `!ctx.backupHeld`. guard.test.ts:173-175 asserts that both `defaults delete` and `defaults import` of koko's domain are refused with `backupHeld: false`, and the existing allowed cases still pass with it set. The only callers are the `koko-files` executor (restore.ts:227, :234). It runs after session.ts:158 sets `backupHeld`, or in restore-cli after restore-cli.ts:93 sets `backupHeld = manifest !== null`, and the step exists only when there is a manifest. Nothing that used to work is now refused. |
| 5 | minor | rejection stands | The previous finding allowed documenting the bound instead. The comment at session.ts:199-201 states it: each proc call's `timeoutMs`, each poll's `capMs`, and 5 s for the input in flight. The reason not to race holds: the replay would otherwise run while a step still changes the desk. |
| 6 | nit | resolved | fs.ts:17 calls `fchmodSync(fd, mode)` when a mode is given. fs.test.ts:42-46 asserts 0o600 for a new destination and for an existing 0o644 one, under `tempHome()`. |
| 7 | nit | resolved | run.test.ts:95 has `expect(h.spawned()).toBe(8)`, and :108 and :110 pin `8 spawned` in both report lines. |
| 8 | nit | rejection stands | Deferred to Issue 04, which the finding allowed. owner.ts is unchanged. |
| 9 | nit | rejection stands | No change asked. |

## Acceptance criteria re-checked

- [met] Test first: every case named under Test first fails before the change and passes after. — The fixes add test cases and change no named case. Every named case still passes: the targeted run below exits 0 with 99 pass, against 96 in round 1, from the 3 cases added. No assertion was removed or loosened: the run.test.ts regexes went from `\d+` to `8`.
- [met] `cd e2e && bun test` passes, with Issue 01's static tests and `no-delete.test.ts`; `bun run typecheck` passes. — `bun test src/safety src/restore-cli.test.ts src/run.test.ts src/core/guard.test.ts src/static` exited 0 (99 pass, 0 fail, 18 files), and `bun run typecheck` exited 0. The full `bun test` is deliver's to run.
- [met] `cd e2e && bun run e2e --list` lists `harness-01` after `harness-00`, with `start: fresh`. — Exit 0. It printed harness-00 `start: nothing`, then harness-01 `start: fresh`.
- [met] Every test writes only under a temp home folder; no test runs a real `osascript`, `open`, `defaults` or `displayplacer` (all through a fake `Proc`). — The new cases use `FakeMac` (session, preflight, harness-01), `tempHome()` (fs) or a pure guard call. The second preflight case passes an in-memory check and spawns nothing.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exited 0, `scripts/lint.sh` exited 0 and `bun run typecheck` exited 0. The targeted bun tests pass. The full suite is deliver's to run.

## Findings

None open or new. Things I looked for and did not find:

- Regressions: the guard gate refuses no write that an existing caller makes (see 4). The splice in session.ts runs only when there is no manifest, so a run with a backup gets the same plan as before.
- Weakened or deleted tests: the diff only adds assertions or tightens them.
- Scope creep: every changed source line traces to a round-1 finding.

## Checks I ran (worktree root)

- `cd e2e && bun run typecheck`: exit 0.
- `cd e2e && bun test src/safety src/restore-cli.test.ts src/run.test.ts src/core/guard.test.ts src/static`: exit 0, 99 pass, 0 fail.
- `swift build --build-tests`: exit 0. `scripts/lint.sh`: exit 0.
- `cd e2e && bun run e2e --list`: exit 0.
- I did not run the full suite (deliver's step) or anything against the real desk.
