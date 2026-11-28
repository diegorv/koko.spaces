VERDICT: APPROVED

Re-review of the fix commit 3bcb7186 (diff `633fae49..HEAD`).

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `.scratch/real-e2e/spec.md:54` now says the abort replay quits the apps the suite launched (Apple Event, or `kill -TERM` for `quitVia: term`, with no input) and names any still running in Leftovers. This matches `restorePlan`'s `quit-apps` step in abort mode. |
| 2 | minor | resolved | `e2e/src/run.test.ts:474` calls the exported `liveRun` with a body that registers a kitty pid, then asserts `kill -TERM 4321`, the process gone, the teardown line "1 quit, 0 already gone" and an empty `leftovers.other`. Without `quitApp` the session reports "no app driver wired" in Leftovers, so the test fails. The test passes. |
| 3 | minor | resolved | `e2e/src/drivers/apps.ts:330-339`: one instance gets the Apple Event as before. Several instances, each a registry `pid` entry, get `kill -TERM <pid>` for that pid. Any other mix refuses the quit. Test `apps.test.ts:557` covers both suite instances being quit (one kill, then the Apple Event to the last one) and the refusal when an instance the suite did not start is present (no kill and no Apple Event sent). The registry check holds for `e2e:restore` because `registry.adopt` adds the crashed run's entries (`registry.ts:150-152`). The test passes. |
| 4 | nit | rejection stands | The Issue lists its criteria as numbered "Change" items, not as `- [ ]` lines, so `review-ticks` finds nothing to tick. Nothing to change in the code. |

## Acceptance criteria

The Issue has no `- [ ]` checklist. The three numbered "Change" items are quoted below.

- [met] A `code -n` launch registers the `Code` process that owns the new window, found by its window, and the teardown quits it (Apple Event, as the catalog row says) on every path: end of run, abort replay and `e2e:restore`. — The fix leaves the single-instance Apple Event path (`apps.ts:330-332`) as it was. The new branch only applies when there are several instances, so the `code -n` route is unchanged. `liveRun`'s `quitApp` wiring now has a test (run.test.ts). apps, session, restore and restore-cli tests pass.
- [met] A suite-launched app still running after the teardown is named in Leftovers ("Other: <app> (pid) still runs"), never "none". — Unchanged by the fix. The refusal and the not-exited paths still throw (`apps.ts:338`, `apps.ts:341`), and `restore.ts` turns that into a Leftovers item. run.test.ts asserts that Leftovers is empty when the quit succeeds. The tests pass.
- [met] Test: "a VS Code opened with `code -n` in a step that then fails is quit by the teardown, and Leftovers names it if the quit fails". — The test is unchanged in apps.test.ts and passes (92 pass, 0 fail across the 6 files).

## Checks run

- `swift build --build-tests && scripts/lint.sh && cd e2e && bun run typecheck` (bounded runner, 540 s): exit 0.
- `bun test src/drivers/apps.test.ts src/run.test.ts src/safety/restore.test.ts src/safety/session.test.ts src/restore-cli.test.ts src/drivers/registry.test.ts` (300 s): exit 0, 92 pass, 0 fail.
- No command reached its bound. The full suite is deliver's to run.
- No test was weakened or deleted. The diff only adds tests, and the only other code change is in `quitOwned`.

## Findings

1. **nit** — `.scratch/real-e2e/work/32/review-2.md`: `relay review-lint` fails with `relay: no acceptance criteria in .scratch/real-e2e/issues/32-a-vs-code-the-suite-opened-stays-after-a-failed-run.md` (exit 1). The Issue has no `- [ ]` checklist. Fix: deliver notes it; `review-ticks` will find nothing to tick.

Not verified: whether a real VS Code exits on SIGTERM within 10 s (owner-only, hardware). If it does not, the code names it in Leftovers. The registry check matches on pid without lstart. A recycled pid belonging to an owner VS Code could therefore pass it, but `stillSame(a)` already checked lstart for the pid being killed, so only that pid is ever signalled.
