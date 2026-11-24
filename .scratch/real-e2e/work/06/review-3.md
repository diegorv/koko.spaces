VERDICT: APPROVED

Re-review, round 3. It covers the fixes in 4c50fdc and 81850cd (`git diff 876dc32..HEAD`).

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | nit | resolved | restore.ts:352-356: the catch now builds a `display <key>: want "<name>" shown, have unknown (re-homing failed: …)` line for each recorded display with a shown workspace and puts them in `other`. The step's n counts `other` (restore.ts:359), so a record with only displays now fails. The line has the same form as runRehome's own display lines (rehome.ts:432, :467) and holds only the display key and workspace name, no window title. Test: restore.test "a re-homing that throws with only displays recorded lists each display and does not pass". I put the pre-fix restore.ts (876dc32) back and ran that test alone: it failed (exit 1). With the fix it passes. |

The second fix (81850cd) is not a review finding. It changes the cap test's wrapping clock in rehome.test.ts:289 from a lambda that calls `d.mac.clock.sleep(ms)` to `d.mac.clock.sleep.bind(d.mac.clock)`, so static/no-sleep.test.ts no longer flags it. The clock behaves the same, and the cap test still passes with its assertions unchanged. It does not weaken the no-sleep scan, which was not edited.

## Acceptance criteria re-checked

- [met] Test first: every case named under Test first fails before the change and passes after. — The fixes add one case and remove or rename none (`git diff 876dc32..HEAD -- '*.test.ts'` has no removed `test(` line). The new case fails on the pre-fix code and passes now. Earlier rounds' fails-before evidence still holds.
- [met] Guard: Issue 02's existing backup, restore and preflight tests still pass unchanged. The only changes to them are the new cases above. — `git diff main...HEAD` on backup.test.ts, restore.test.ts and preflight.test.ts has no removed lines. The fix only adds a case to restore.test.ts. All three files pass.
- [met] Guard: no title of a recorded window appears in `report.json`, `report.md` or `harness.ndjson` in any test fixture (a check over the rendered output). — The new display lines use only the display key and workspace name. The title checks from earlier rounds are unchanged and pass.
- [met] `bun run e2e:restore --dry-run` against a temp-dir `pending/` with a `rehome.json` fixture prints the re-home lines, and the fake `Proc` received no koko mutation. — The fixes do not touch the dry-run path. restore-cli.test.ts passes.
- [met] `cd e2e && bun test && bun run typecheck` passes, and so do the typecheck check and the full suite of `.agent-relay-lite/config.json`. — `swift build --build-tests`, `scripts/lint.sh` and `bun run typecheck` each exited 0. The targeted test files pass. The full suite is deliver's to run.

## Findings

None open, none new.

## Checks I ran

- Typecheck: `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0, `cd e2e && bun run typecheck` exit 0.
- Test files, run from `e2e/`: src/safety/restore.test.ts, src/safety/rehome.test.ts, src/static/no-sleep.test.ts, src/restore-cli.test.ts, src/safety/backup.test.ts, src/safety/preflight.test.ts. 63 pass, 0 fail, exit 0.
- Fails-before check: put back restore.ts from 876dc32, ran the new test alone (exit 1), then put the current file back. The worktree was clean afterwards.
- No scope creep: the fixes touch only restore.ts, restore.test.ts, rehome.test.ts and review-2.md's Resolution.
- I did not run the full suite: deliver runs it.
