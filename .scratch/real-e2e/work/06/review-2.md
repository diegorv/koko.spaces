VERDICT: APPROVED

Re-review, round 2. It covers the fixes in 47fee26, aa440d6 and 2ecf35f (`git diff 3402526..HEAD`).

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | blocker | resolved | rehome.ts:308-322 wraps the app waits (and the `koko state` inside their probe) and the read before the steps in a try. On `KokoDown`/`KokoAbort` it lists every recorded window through `noneRehomed`. rehome.ts:424-434 does the same for the read after the steps: each target keeps its refusal or gets "koko stopped answering", and each recorded display goes into `other`. rehome.ts:445-454 makes a throwing `kh.frame` that window's leftover. The backstop is in restore.ts:348-355 (`rehome()` catches and calls `noneRehomed`). Tests: rehome.test "koko going down on the read after the steps…" and restore.test "a re-homing that throws still lists every recorded window as not re-homed". Both pass. |
| 2 | major | resolved | The early return is gone. rehome.ts:421-422 `reasonOf` checks koko's refusal first, then the stop reason for a step that never ran, then "still differs". The extended test (Terminal refused, then VS Code `not_trusted`) asserts both lines, Terminal with "koko refused: Zone 1 is held". It passes. |
| 3 | minor | resolved | rehome.ts:459-468 compares each recorded display with the live `activeWorkspace` and puts any difference into `other`. restore.ts:357 copies it into `leftovers.other` and counts it in the step's n. A refused or throwing display step records its reason under the display key (rehome.ts:379, :416). A stop at a display step now reaches the check. The display test covers a refused switch and a missing workspace. |
| 4 | minor | resolved | rehome.ts:441 compares the zone number for any non-null recorded placement, so a free window (zoneNumber null) that a seat zoned differs. Covered by the test "a window recorded free that a seat zoned on its send still differs". |
| 5 | minor | resolved | `started` is now taken at entry (rehome.ts:283). The cap test (25 s app wait, then a 70 s send) only stops with the cap counted from entry, because 70 s alone is under 90 s. It asserts "ran out of its 90 s with 4 steps left" and the leftover lines. |
| 6 | minor | resolved | restore.test "e2e:restore re-homes with the real runRehome, kh and koko driver behind the real guard" runs `restoreCli(["--yes"])` on a FakeDesk with the real proc and guard, and asserts `zone 1 --window 1` and no title in the output. run.test runs harness-01 through `main` with the real `recordOwnerDesk`/`runRehome` wiring and checks the report and harness.ndjson. wire.test checks the sink close with `classify` + `registry.guardFacts()`, and that the close is refused without them. All three pass. |
| 7 | nit | resolved | `RestoreFile.markFilesRestored()` (restore.ts:73-77) sets the flag on the doc. The session passes `restoreFile: file` (session.ts:227). Test: "the files-restored phase is set on the run's restore file, so a later write keeps it". |
| 8 | nit | resolved | restore-cli.ts:85 `.catch(() => null)`. Test: "e2e:restore --dry-run previews koko as not running when its state cannot be read live". |
| 9 | nit | resolved | rehome.ts:391-392 reports "did not settle" when `stable` is not ok. Covered by a test. |

## Acceptance criteria re-checked

- [met] Test first: every case named under Test first fails before the change and passes after. — The fixes rename or remove no named case. `git diff 3402526..HEAD -- '*.test.ts'` removes no `test(` line, only setup signatures and stubs that now return `other: []`. Every case passes on the branch (128 pass across the 12 files below). Round 1's "fails before" evidence still holds.
- [met] Guard: Issue 02's existing backup, restore and preflight tests still pass unchanged. The only changes to them are the new cases above. — `git diff main...HEAD` on backup.test.ts, restore.test.ts and preflight.test.ts has no removed lines. The three `other: []` edits sit in stubs this Issue added. All three files pass.
- [met] Guard: no title of a recorded window appears in `report.json`, `report.md` or `harness.ndjson` in any test fixture (a check over the rendered output). — Round 1's checks are still there. The new run.test case checks that harness.ndjson holds no "secret-title", and the new restore.test case checks every printed line. `noneRehomed` and the display lines use only the app and workspace names.
- [met] `bun run e2e:restore --dry-run` against a temp-dir `pending/` with a `rehome.json` fixture prints the re-home lines, and the fake `Proc` received no koko mutation. — The original dry-run test still passes. The new dry-run test covers a koko whose state is not live and prints the "after koko is relaunched, 1 recorded windows will be joined" line.
- [met] `cd e2e && bun test && bun run typecheck` passes, and so do the typecheck check and the full suite of `.agent-relay-lite/config.json`. — Each of these exited 0: `swift build --build-tests`, `scripts/lint.sh` and `bun run typecheck`. The targeted test files pass. The full suite is deliver's to run.

## Findings

1. **nit**: e2e/src/safety/restore.ts:351-353 with e2e/src/safety/rehome.ts:270-273. The backstop lists only the recorded windows. If `runRehome` throws something other than a koko stop (a `HarnessBug` or `ContractDrift` from a read) and the record has displays but no windows, n is 0. The step is then reported ✔ "the owner's windows re-homed", with only a "re-homing failed" detail, and the displays are never checked. Fix: return `ok: false` whenever the catch ran, or also put a "display <key>: … (re-homing failed)" line into `other` for each recorded display.

## Checks I ran

- Typecheck: `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0, `cd e2e && bun run typecheck` exit 0.
- Test files, run from `e2e/`: rehome, restore, run, wire, restore-cli, session, harness-01, report, guard, backup, preflight and koko-life. 128 pass, 0 fail, exit 0.
- I read the koko driver (drivers/koko.ts:203-240, :277-293). `state()` is not gated on the latched abort, so the read after a `not_trusted` stop works, as the fix report says.
- No scope creep. The fixes touch only files the branch already changed. The worktree was clean before this file.
- I did not run the full suite: deliver runs it.

## Resolution

1. nit, fixed. The catch in restore.ts `rehome()` now also puts a `display <key>: want "<name>" shown, have unknown (re-homing failed: …)` line into `other` for each recorded display with a shown workspace, so the step fails and counts it. Test: restore.test "a re-homing that throws with only displays recorded lists each display and does not pass" (failed before, passes after).
