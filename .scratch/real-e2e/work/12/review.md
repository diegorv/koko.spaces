VERDICT: APPROVED

## Acceptance criteria

- [met] Test first: every case named under Test first fails before the change and passes after. — Red, run by me: a scratch worktree at `main` with the branch's `fixtures.test.ts`, `scenario-list.test.ts`, `fakes.ts` and `state-after-notes.json` copied in. `fixtures.test.ts` and `scenario-list.test.ts` both fail to load (`afterNotes` is not exported). With the branch's `fixtures.ts` added but no scenario files, `scenario-list.test.ts` gives 16 pass and 7 fail, among them `--list shows day-04 … and zones-02 …` and `every unchanged check in day-04 and zones-02 has a handledBy line, and every asBuilt resolves`. Green on the branch: see the Tests section. The holds case rejects "Ai not seating Claude" where the Issue says "Ai still seating Claude". That follows the owner's seat decision in the Issue's Comments and is listed there.
- [met] `cd e2e && bun test` and `bun run typecheck` pass, the lint included. — The targeted files pass: 73 + 30 tests, 0 fail. The scenario lint runs inside `scenario-list.test.ts` (`lintScenarios(...)` returns `[]`). `bun run typecheck` exits 0. The whole `bun test` belongs to deliver.
- [met] `bun run e2e --list` shows day-04 and zones-02 with the spec catalogue titles word for word. The output is pasted in Comments. — `bun run e2e --list` exits 0. Both lines match `.scratch/real-e2e/spec.md:147-148` word for word and match the block pasted in the Issue's Comments.
- [met] Every checkpoint named in Notes exists in that order, with the given `why` per step, and every `asBuilt` resolves. — I compared day-04 c1–c15 and zones-02 c1–c13, with each step's `why` and driver, against the Issue's Notes. They match, and `scenario-list.test.ts` asserts them. The handledBy lines are day04.c8 and c10, and zones02.c4, c6, c8, c9 and c10. The asBuilt checks are day04.c4 and c11 and zones02.c8, and the lint resolves them.
- [met] `afterNotes` and the `"e2e Writing"` seed row are in `fixtures.ts`, and zones-02's last check runs `afterNotes.holds()`. — `e2e/scenarios/fixtures.ts:53` holds the row `{ name: "e2e Writing", zones: WRITING, accordions: [{ zone: 1, direction: "horizontal" }] }`. `afterNotes` is at `fixtures.ts:624`. zones02.c13 calls `afterNotes.holds(t)` at `zones-02-rearranging-by-hand.scenario.ts:654`, and the test judges it as PASS and FAIL.
- [met] No step posts Return or Esc, activates or focuses Herdr, or uses `open -a`. kitty is quit only through the registry's pid and lstart check. — The existing grep test now covers both new files and passes. kitty goes through `apps.quitOwned(ctx.kitty)` (`zones-02…:636`), and Todoist through `apps.ensureNotRunning`. Todoist reopens with `apps.reopen`, which is `open -b`.
- [met] The typecheck check and the full suite pass. — These all exit 0: `swift build --build-tests && scripts/lint.sh`, `bun run typecheck`, and every targeted test file. The full suite belongs to deliver.

## Tests and checks run in this review

- `swift build --build-tests && scripts/lint.sh` (bound 540 s): exit 0.
- `bun run typecheck` in e2e (bound 300 s): exit 0.
- `bun test src/scenarios-test/fixtures.test.ts src/scenarios-test/scenario-list.test.ts src/run.test.ts src/safety/seed.test.ts`: 73 pass, 0 fail.
- `bun test src/safety/session.test.ts src/safety/harness-01.test.ts src/fixtures/fixtures.test.ts src/probe/probe.test.ts`: 30 pass, 0 fail. These import `fixtures.ts`, the seed or the fakes.
- `bun run e2e --list`: exit 0.
- The test verdict rests on those eight test files.
- The runner stopped no command at its bound.
- Neither scenario ran live. That is Issue 18's job.

## Findings

1. **major**, `e2e/scenarios/day/day-04-notes-on-the-laptop.scenario.ts:866`: day04.c14 can report a false FAIL.
   - The check falls back to `Z(MB, WRITING[2])` when `ctx.todoist10` is undefined. That happens when step 10's drag was not exercised: no grab point on Todoist's top edge, or kh refused the drag. P07 found a point only for Todoist's `edge:right`, so this case is plausible.
   - In that case the zones are still Priority. A Todoist that its seat caught correctly sits at `Z(MB, PRIORITY[2])`, with y 488.5 and height 401.5, not 354.7 and 535.3. c14 then FAILs.
   - Fix: when `ctx.d10?.drag` is undefined, judge against Notes' live zone 3 (`Z(MB, PRIORITY[2])`), or return CHECK as c12 and c15 do.
2. **minor**, `e2e/src/scenarios-test/fixtures.test.ts:276`: one test name claims more than the test checks.
   - The test "afterNotes.build issues afterCall's calls, then …" only starts from `state-after-call`, so `afterCall.build` never runs.
   - Deleting `if (!passed(await afterCall.holds(t))) await afterCall.build(t);` (`fixtures.ts:638`) keeps the test green.
   - Fix: add a run from a desk that is not afterCall (`state-midday`, as Issue 11's afterCall test starts from fresh). Assert that afterCall's calls come before the Notes calls.
3. **minor**, `e2e/scenarios/day/day-04-notes-on-the-laptop.scenario.ts:903`: day04.c15 judges nothing when step 10's drag was skipped.
   - The check returns CHECK before reading anything. The save itself is then never judged: `koko templates` against `settings.json`, the revision standing still, the Build mode window being gone.
   - Fix: when the drag was skipped, judge the template against the zones in effect (`PRIORITY`). Mark only the zones part CHECK, and keep the other checks.

## Resolution

1. Fixed: day04.c14 judges Todoist against `Z(MB, PRIORITY[2])` when step 10's drag was not exercised, and against c10's Todoist frame otherwise. The expected text says so.
2. Fixed: the afterNotes.build test adds a run from `state-midday` and asserts afterCall's four calls come before the Notes calls, plus the two launches. With `fixtures.ts:638` removed the test fails.
3. Fixed: day04.c15 always judges the save (`koko templates`, `settings.json`, the revision, no Build mode window). With step 10's drag skipped it judges the zones against `PRIORITY` and returns CHECK when the rest passes; any other problem still FAILs.
